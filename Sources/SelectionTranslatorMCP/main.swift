import AppKit
import Foundation
import MCP
import NaturalLanguage
import Translation

private enum TranslationTarget: String {
    case english = "en"
    case vietnamese = "vi"
}

private enum TranslationToolError: LocalizedError {
    case emptyText
    case emptyClipboard
    case unsupportedTarget(String)
    case sourceLanguageNotDetected
    case requiresMacOS26

    var errorDescription: String? {
        switch self {
        case .emptyText:
            "The text to translate is empty."
        case .emptyClipboard:
            "The clipboard does not contain selected text. Highlight or copy text in your CLI first."
        case .unsupportedTarget(let target):
            "Unsupported target language '\(target)'. Use 'en' or 'vi'."
        case .sourceLanguageNotDetected:
            "Could not detect the source language."
        case .requiresMacOS26:
            "The CLI translator requires macOS 26 or later and installed Apple Translation language models."
        }
    }
}

private enum TranslationTool {
    static func translate(text: String, target: TranslationTarget) async throws -> String {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TranslationToolError.emptyText
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let sourceIdentifier = recognizer.dominantLanguage?.rawValue else {
            throw TranslationToolError.sourceLanguageNotDetected
        }

        let sourceCode = sourceIdentifier
            .split(separator: "-")
            .first
            .map(String.init)
        guard sourceCode != target.rawValue else {
            return text
        }

        guard #available(macOS 26.0, *) else {
            throw TranslationToolError.requiresMacOS26
        }

        return try await translate(
            text,
            from: Locale.Language(identifier: sourceIdentifier),
            to: Locale.Language(identifier: target.rawValue)
        )
    }

    @available(macOS 26.0, *)
    private static func translate(
        _ text: String,
        from source: Locale.Language,
        to target: Locale.Language
    ) async throws -> String {
        let session = TranslationSession(installedSource: source, target: target)
        return try await session.translate(text).targetText
    }
}

@MainActor
private enum ClipboardSelection {
    static func text() -> String? {
        NSPasteboard.general.string(forType: .string)
    }
}

@main
private enum SelectionTranslatorMCP {
    static func main() async throws {
        let server = Server(
            name: "selection-translator",
            version: "1.0.0",
            instructions: "Translate text into English or Vietnamese using Apple's on-device Translation framework.",
            capabilities: .init(tools: .init())
        )

        await server.withMethodHandler(ListTools.self) { _ in
            .init(tools: [
                Tool(
                    name: "translate_text",
                    description: "Translate text into English or Vietnamese. The source language is detected automatically. Target language defaults to Vietnamese.",
                    inputSchema: translationTextSchema
                ),
                Tool(
                    name: "translate_clipboard",
                    description: "Translate text currently highlighted or copied to the macOS clipboard into English or Vietnamese. Target language defaults to Vietnamese.",
                    inputSchema: translationTargetSchema
                )
            ])
        }

        await server.withMethodHandler(CallTool.self) { params in
            let arguments = params.arguments ?? [:]
            let text: String

            switch params.name {
            case "translate_text":
                guard let suppliedText = arguments["text"]?.stringValue else {
                    return toolError("Missing required 'text' argument.")
                }
                text = suppliedText
            case "translate_clipboard":
                guard let clipboardText = await ClipboardSelection.text(),
                      !clipboardText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return toolError(TranslationToolError.emptyClipboard.localizedDescription)
                }
                text = clipboardText
            default:
                return toolError("Unknown tool: \(params.name)")
            }

            return await translate(text: text, targetArgument: arguments["target_language"]?.stringValue)
        }

        let transport = StdioTransport()
        try await server.start(transport: transport)
        await server.waitUntilCompleted()
    }

    private static let translationTextSchema: Value = .object([
        "type": .string("object"),
        "properties": .object([
            "text": .object([
                "type": .string("string"),
                "description": .string("The text to translate.")
            ]),
            "target_language": targetLanguageProperty
        ]),
        "required": .array([.string("text")]),
        "additionalProperties": .bool(false)
    ])

    private static let translationTargetSchema: Value = .object([
        "type": .string("object"),
        "properties": .object([
            "target_language": targetLanguageProperty
        ]),
        "additionalProperties": .bool(false)
    ])

    private static let targetLanguageProperty: Value = .object([
        "type": .string("string"),
        "description": .string("Translation target: 'en' for English or 'vi' for Vietnamese. Defaults to 'vi'."),
        "enum": .array([.string("en"), .string("vi")])
    ])

    private static func translate(text: String, targetArgument: String?) async -> CallTool.Result {
        let rawTarget = targetArgument ?? "vi"
        guard let target = TranslationTarget(rawValue: rawTarget.lowercased()) else {
            return toolError(TranslationToolError.unsupportedTarget(rawTarget).localizedDescription)
        }

        do {
            let translatedText = try await TranslationTool.translate(text: text, target: target)
            return .init(
                content: [.text(text: translatedText, annotations: nil, _meta: nil)],
                isError: false
            )
        } catch {
            return toolError(error.localizedDescription)
        }
    }

    private static func toolError(_ message: String) -> CallTool.Result {
        .init(content: [.text(text: message, annotations: nil, _meta: nil)], isError: true)
    }
}

import AppKit
import NaturalLanguage
import SwiftUI
import Translation

private enum TranslationLanguage: String {
    case english = "en"
    case vietnamese = "vi"

    var displayName: String {
        switch self {
        case .english:
            "English"
        case .vietnamese:
            "Vietnamese"
        }
    }
}

private struct TranslationResultView: View {
    let selectedText: String
    let targetLanguage: TranslationLanguage
    let sourceLanguageIdentifier: String?

    @State private var translatedText: String?
    @State private var errorMessage: String?

    init(selectedText: String, targetLanguage: TranslationLanguage) {
        self.selectedText = selectedText
        self.targetLanguage = targetLanguage

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(selectedText)
        sourceLanguageIdentifier = recognizer.dominantLanguage?.rawValue
    }

    private var sourceLanguage: Locale.Language? {
        sourceLanguageIdentifier.map(Locale.Language.init(identifier:))
    }

    @ViewBuilder
    var body: some View {
        if let sourceLanguage {
            translationContent
                .translationTask(
                    source: sourceLanguage,
                    target: Locale.Language(identifier: targetLanguage.rawValue)
                ) { session in
                    let sourceLanguageCode = sourceLanguageIdentifier?
                        .split(separator: "-")
                        .first
                        .map(String.init)

                    if sourceLanguageCode == targetLanguage.rawValue {
                        translatedText = selectedText
                        return
                    }

                    do {
                        let response = try await session.translate(selectedText)
                        translatedText = response.targetText
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
        } else {
            translationContent
        }
    }

    private var translationContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Translate to \(targetLanguage.displayName)")
                .font(.title2)

            Group {
                if let translatedText {
                    ScrollView {
                        Text(translatedText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }

                    Button("Copy Translation") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(translatedText, forType: .string)
                    }
                    .accessibilityIdentifier("translation_copy_btn")
                } else if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                } else if sourceLanguage == nil {
                    Text("Couldn’t identify the selected text’s language.")
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView("Translating…")
                }
            }
        }
        .padding(24)
        .frame(minWidth: 380, minHeight: 220)
    }
}

@MainActor
final class SelectionServiceProvider: NSObject, NSWindowDelegate {
    private var translationWindows: [NSWindow] = []

    @objc func translateToEnglish(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        showTranslation(pasteboard, to: .english, error: error)
    }

    @objc func translateToVietnamese(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        showTranslation(pasteboard, to: .vietnamese, error: error)
    }

    private func showTranslation(
        _ pasteboard: NSPasteboard,
        to targetLanguage: TranslationLanguage,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        guard let selectedText = pasteboard.string(forType: .string),
              !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error.pointee = "No selected text was provided." as NSString
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 260),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Selection Translator"
        window.contentView = NSHostingView(
            rootView: TranslationResultView(
                selectedText: selectedText,
                targetLanguage: targetLanguage
            )
        )
        window.delegate = self
        translationWindows.append(window)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closedWindow = notification.object as? NSWindow else {
            return
        }
        translationWindows.removeAll { $0 === closedWindow }
    }
}

@MainActor
@main
enum SelectionTranslatorApp {
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)

        let serviceProvider = SelectionServiceProvider()
        application.servicesProvider = serviceProvider
        withExtendedLifetime(serviceProvider) {
            application.run()
        }
    }
}

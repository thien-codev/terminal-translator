// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SelectionTranslator",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "SelectionTranslator", targets: ["SelectionTranslator"]),
        .executable(name: "SelectionTranslatorMCP", targets: ["SelectionTranslatorMCP"])
    ],
    dependencies: [
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk.git", from: "0.12.1")
    ],
    targets: [
        .executableTarget(name: "SelectionTranslator"),
        .executableTarget(
            name: "SelectionTranslatorMCP",
            dependencies: [
                .product(name: "MCP", package: "swift-sdk")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

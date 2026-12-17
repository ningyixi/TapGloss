// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TapGloss",
    platforms: [.macOS("15.2")],
    targets: [
        .target(name: "GlossCore"),
        .executableTarget(name: "TapGloss", dependencies: ["GlossCore"]),
        // These checks also run with the standalone Command Line Tools (no XCTest).
        .executableTarget(name: "Checks", dependencies: ["GlossCore"], path: "Tests/GlossCoreTests")
    ],
    swiftLanguageModes: [.v5]
)

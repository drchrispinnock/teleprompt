// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Teleprompter",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Teleprompter",
            path: "Sources/Teleprompter"
        ),
    ],
    swiftLanguageModes: [.v5]
)

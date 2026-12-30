// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Teleprompter",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.2"),
    ],
    targets: [
        .executableTarget(
            name: "Teleprompter",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/Teleprompter",
            // Where make-app.sh puts Sparkle.framework inside the app bundle.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
    ],
    swiftLanguageModes: [.v5]
)

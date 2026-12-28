// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Converto",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure conversion logic, no UI. Future converters (video → GIF, web → PDF) live here too.
        .target(name: "ConvertoCore"),
        // The menu bar app.
        .executableTarget(name: "Converto", dependencies: ["ConvertoCore"]),
        .testTarget(name: "ConvertoCoreTests", dependencies: ["ConvertoCore"]),
    ]
)

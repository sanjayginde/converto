// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Dropshift",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure conversion logic, no UI. Future converters (video → GIF, web → PDF) live here too.
        .target(name: "DropshiftCore"),
        // The menu bar app.
        .executableTarget(name: "Dropshift", dependencies: ["DropshiftCore"]),
        .testTarget(name: "DropshiftCoreTests", dependencies: ["DropshiftCore"]),
    ]
)

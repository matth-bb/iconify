// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "iconify",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "IconKit", resources: [.copy("Resources")]),
        .executableTarget(name: "iconify", dependencies: ["IconKit"]),
        .testTarget(name: "IconKitTests", dependencies: ["IconKit"]),
    ]
)

// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "CraftBridge",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "craftbridge", targets: ["craftbridge"]),
        .library(name: "CraftBridgeCore", targets: ["CraftBridgeCore"])
    ],
    targets: [
        .target(
            name: "CraftBridgeCore"
        ),
        .executableTarget(
            name: "craftbridge",
            dependencies: ["CraftBridgeCore"]
        ),
        .testTarget(
            name: "CraftBridgeCoreTests",
            dependencies: ["CraftBridgeCore"]
        ),
    ],
    swiftLanguageModes: [.v6]
)

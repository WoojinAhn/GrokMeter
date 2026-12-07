// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GrokMeter",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "GrokMeter", targets: ["CursorMeter"]),
    ],
    targets: [
        .executableTarget(
            name: "CursorMeter",
            path: "Sources/CursorMeter"
        ),
        .testTarget(
            name: "CursorMeterTests",
            dependencies: ["CursorMeter"],
            path: "Tests/CursorMeterTests"
        ),
    ]
)

// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GrokMeter",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "GrokMeter", targets: ["GrokMeter"]),
    ],
    targets: [
        .executableTarget(
            name: "GrokMeter",
            path: "Sources/GrokMeter"
        ),
        .testTarget(
            name: "GrokMeterTests",
            dependencies: ["GrokMeter"],
            path: "Tests/GrokMeterTests"
        ),
    ]
)

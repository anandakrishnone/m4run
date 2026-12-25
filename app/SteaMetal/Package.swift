// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SteaMetal",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SteaMetalCore",
            targets: ["SteaMetalCore"]
        ),
        .executable(
            name: "SteaMetalApp",
            targets: ["SteaMetalApp"]
        ),
        .executable(
            name: "SteaMetalSnapshots",
            targets: ["SteaMetalSnapshots"]
        )
    ],
    targets: [
        .target(
            name: "SteaMetalCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "SteaMetalApp",
            dependencies: ["SteaMetalCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "SteaMetalSnapshots",
            dependencies: ["SteaMetalCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .testTarget(
            name: "SteaMetalTests",
            dependencies: ["SteaMetalCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        )
    ]
)

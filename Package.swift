// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HRVTracker",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(name: "HRVTrackerCore", targets: ["HRVTrackerCore"]),
        .library(name: "HRVTrackerHealth", targets: ["HRVTrackerHealth"]),
        .library(name: "HRVTrackerUI", targets: ["HRVTrackerUI"])
    ],
    targets: [
        .target(name: "HRVTrackerCore"),
        .target(
            name: "HRVTrackerHealth",
            dependencies: ["HRVTrackerCore"]
        ),
        .target(
            name: "HRVTrackerUI",
            dependencies: ["HRVTrackerCore"]
        ),
        .testTarget(
            name: "HRVTrackerCoreTests",
            dependencies: ["HRVTrackerCore"]
        )
    ]
)

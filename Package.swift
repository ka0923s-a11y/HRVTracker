// swift-tools-version: 6.0
import PackageDescription

var products: [Product] = [
    .library(name: "HRVTrackerCore", targets: ["HRVTrackerCore"]),
    .library(name: "HRVTrackerHealth", targets: ["HRVTrackerHealth"])
]

var targets: [Target] = [
    .target(name: "HRVTrackerCore"),
    .target(
        name: "HRVTrackerHealth",
        dependencies: ["HRVTrackerCore"]
    ),
    .testTarget(
        name: "HRVTrackerCoreTests",
        dependencies: ["HRVTrackerCore"]
    ),
    .testTarget(
        name: "HRVTrackerHealthTests",
        dependencies: ["HRVTrackerHealth"]
    )
]

#if !os(Linux)
products += [
    .library(name: "HRVTrackerUI", targets: ["HRVTrackerUI"])
]
targets += [
    .target(
        name: "HRVTrackerUI",
        dependencies: ["HRVTrackerCore"]
    )
]
#endif

let package = Package(
    name: "HRVTracker",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: products,
    targets: targets
)

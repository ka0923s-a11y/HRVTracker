// swift-tools-version: 6.0
import PackageDescription

var products: [Product] = [
    .library(name: "HRVTrackerCore", targets: ["HRVTrackerCore"])
]

var targets: [Target] = [
    .target(name: "HRVTrackerCore"),
    .testTarget(
        name: "HRVTrackerCoreTests",
        dependencies: ["HRVTrackerCore"]
    )
]

#if !os(Linux)
products += [
    .library(name: "HRVTrackerHealth", targets: ["HRVTrackerHealth"]),
    .library(name: "HRVTrackerUI", targets: ["HRVTrackerUI"])
]
targets += [
    .target(
        name: "HRVTrackerHealth",
        dependencies: ["HRVTrackerCore"]
    ),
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

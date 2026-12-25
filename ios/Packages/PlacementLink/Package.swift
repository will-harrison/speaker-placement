// swift-tools-version:5.10
import PackageDescription

// The connection between two devices. It needs Apple's Network framework, so its tests run on a Mac.
let package = Package(
    name: "PlacementLink",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PlacementLink", targets: ["PlacementLink"])],
    dependencies: [.package(path: "../PlacementCore")],
    targets: [
        .target(name: "PlacementLink", dependencies: ["PlacementCore"]),
        .testTarget(name: "PlacementLinkTests", dependencies: ["PlacementLink", "PlacementCore"]),
    ]
)

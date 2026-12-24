// swift-tools-version:5.10
import PackageDescription

// Pure-Foundation logic shared by the app. No Apple-only frameworks here,
// so the tests also run on Linux.
let package = Package(
    name: "PlacementCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PlacementCore", targets: ["PlacementCore"])],
    targets: [
        .target(name: "PlacementCore"),
        .testTarget(name: "PlacementCoreTests", dependencies: ["PlacementCore"]),
    ]
)

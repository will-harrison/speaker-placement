// swift-tools-version:5.10
import PackageDescription
let package = Package(name: "spike", platforms: [.macOS(.v14)],
  dependencies: [.package(path: "../ios/Packages/PlacementCore")],
  targets: [.executableTarget(name: "spike", dependencies: ["PlacementCore"])])

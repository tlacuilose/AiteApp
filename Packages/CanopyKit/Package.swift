// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "CanopyKit", defaultLocalization: "en", platforms: [.iOS(.v16), .macOS(.v13)],
  products: [.library(name: "CanopyKit", targets: ["CanopyKit"])],
  targets: [
    .target(name: "CanopyKit", resources: [.process("Resources")]), .testTarget(name: "CanopyKitTests", dependencies: ["CanopyKit"]),
  ])

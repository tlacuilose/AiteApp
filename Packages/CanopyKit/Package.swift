// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "CanopyKit", platforms: [.iOS(.v16), .macOS(.v13)],
  products: [.library(name: "CanopyKit", targets: ["CanopyKit"])],
  targets: [
    .target(name: "CanopyKit"), .testTarget(name: "CanopyKitTests", dependencies: ["CanopyKit"]),
  ])

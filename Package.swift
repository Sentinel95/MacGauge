// swift-tools-version: 5.9
import PackageDescription

let package = Package(name: "MacGauge", platforms: [.macOS(.v13)], targets: [
    .executableTarget(name: "MacGauge", linkerSettings: [.linkedFramework("IOKit")]),
    .testTarget(name: "MacGaugeTests", dependencies: ["MacGauge"])
])

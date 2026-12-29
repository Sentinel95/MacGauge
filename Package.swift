// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MacGauge", platforms: [.macOS(.v13)], targets: [
    .target(name: "Probe", linkerSettings: [.linkedFramework("IOKit")]),
    .executableTarget(name: "MacGauge", dependencies: ["Probe"])
])

// swift-tools-version: 5.10
import PackageDescription

var targets: [Target] = [
    .target(name: "Core", path: "Core"),
    .target(name: "Providers", dependencies: ["Core"], path: "Providers"),
    .target(name: "Services", dependencies: ["Core"], path: "Services"),
    .testTarget(name: "RunwayTests", dependencies: ["Core", "Providers", "Services"], path: "Tests")
]
#if os(macOS)
targets.append(.executableTarget(name: "Runway", dependencies: ["Core", "Providers", "Services"], path: "UI"))
#endif
let package = Package(name: "Runway", platforms: [.macOS(.v14)], targets: targets)

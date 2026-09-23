// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacMicMute",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "MacMicMute", targets: ["MacMicMute"]),
        .library(name: "MicMuteCore", targets: ["MicMuteCore"]),
    ],
    targets: [
        .target(name: "MicMuteCore"),
        .executableTarget(name: "MacMicMute", dependencies: ["MicMuteCore"]),
        .testTarget(name: "MicMuteCoreTests", dependencies: ["MicMuteCore", "MacMicMute"]),
    ]
)

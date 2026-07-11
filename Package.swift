// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "danmaku",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "DanmakuCore"),
        .executableTarget(name: "danmaku", dependencies: ["DanmakuCore"]),
        .testTarget(name: "DanmakuCoreTests", dependencies: ["DanmakuCore"]),
    ]
)

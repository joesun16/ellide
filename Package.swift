// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Ellide",
    platforms: [.macOS("15.0")],  // 实际要求 macOS 27，由 Info.plist 的 LSMinimumSystemVersion 限制
    targets: [
        .target(name: "EllideCore"),
        .executableTarget(name: "Ellide", dependencies: ["EllideCore"]),
        .testTarget(name: "EllideCoreTests", dependencies: ["EllideCore"]),
    ],
    swiftLanguageModes: [.v5]
)

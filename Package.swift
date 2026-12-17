// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Frames",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Frames", targets: ["Frames"])],
    targets: [
        .target(name: "CaptureCore"),
        .executableTarget(name: "Frames", dependencies: ["CaptureCore"]),
        .testTarget(name: "CaptureCoreTests", dependencies: ["CaptureCore"]),
    ]
)

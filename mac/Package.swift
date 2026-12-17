// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TenderMac",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "CGVirtualDisplayBridge",
            linkerSettings: [.linkedFramework("CoreGraphics")]
        ),
        .executableTarget(
            name: "VirtualDisplaySpike",
            dependencies: ["CGVirtualDisplayBridge"],
            linkerSettings: [.linkedFramework("AppKit")]
        ),
    ]
)

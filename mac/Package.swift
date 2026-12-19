// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TenderMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tender-cli", targets: ["TenderCLI"]),
    ],
    targets: [
        .target(name: "TenderDomain"),
        .target(name: "TenderProtocol"),
        .target(
            name: "TenderApplication",
            dependencies: ["TenderDomain"]
        ),
        .target(
            name: "CGVirtualDisplayBridge",
            linkerSettings: [.linkedFramework("CoreGraphics")]
        ),
        .target(
            name: "TenderAdapters",
            dependencies: ["TenderDomain", "TenderProtocol", "CGVirtualDisplayBridge"],
            linkerSettings: [
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("VideoToolbox"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("Network"),
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
            ]
        ),
        .executableTarget(
            name: "TenderCLI",
            dependencies: ["TenderApplication", "TenderAdapters"],
            linkerSettings: [.linkedFramework("AppKit")]
        ),
        .testTarget(
            name: "TenderDomainTests",
            dependencies: ["TenderDomain"]
        ),
        .testTarget(
            name: "TenderApplicationTests",
            dependencies: ["TenderApplication"]
        ),
        .testTarget(
            name: "TenderProtocolTests",
            dependencies: ["TenderProtocol"]
        ),
        .testTarget(
            name: "TenderAdaptersTests",
            dependencies: ["TenderAdapters"]
        ),
    ]
)

// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TenderMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tender-cli", targets: ["TenderCLI"]),
        .executable(name: "Tender", targets: ["TenderApp"]),
    ],
    targets: [
        .target(name: "TenderDomain"),
        .target(
            name: "TenderProtocol",
            linkerSettings: [.linkedFramework("CryptoKit")]
        ),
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
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Security"),
                .linkedFramework("SystemConfiguration"),
                .linkedFramework("CoreImage"),
            ]
        ),
        .target(
            name: "TenderComposition",
            dependencies: ["TenderApplication", "TenderAdapters"]
        ),
        .target(
            name: "TenderPresentation",
            dependencies: ["TenderApplication", "TenderDomain"]
        ),
        .executableTarget(
            name: "TenderCLI",
            dependencies: ["TenderComposition", "TenderPresentation", "TenderApplication", "TenderAdapters"],
            linkerSettings: [.linkedFramework("AppKit")]
        ),
        .executableTarget(
            name: "TenderApp",
            dependencies: ["TenderComposition", "TenderPresentation", "TenderApplication", "TenderAdapters"],
            linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("SwiftUI")]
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
            dependencies: ["TenderAdapters", "TenderProtocol"]
        ),
        .testTarget(
            name: "TenderPresentationTests",
            dependencies: ["TenderPresentation"]
        ),
    ]
)

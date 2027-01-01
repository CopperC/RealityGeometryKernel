// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RealityGeometryKernel",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .visionOS(.v2),
    ],
    products: [
        .library(
            name: "RealityGeometryCore",
            targets: ["RealityGeometryCore"]
        ),
        .library(
            name: "RealityGeometryIFC",
            targets: ["RealityGeometryIFC"]
        ),
        .library(
            name: "RealityGeometryMedia",
            targets: ["RealityGeometryMedia"]
        ),
    ],
    targets: [
        .target(
            name: "RealityGeometryCore",
            dependencies: [],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .target(
            name: "RealityGeometryIFC",
            dependencies: ["RealityGeometryCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .target(
            name: "RealityGeometryMedia",
            dependencies: ["RealityGeometryCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "RealityGeometryKernelTests",
            dependencies: [
                "RealityGeometryCore",
                "RealityGeometryIFC",
                "RealityGeometryMedia",
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)

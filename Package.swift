// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ChaingeKernel",
    platforms: [
        .macOS(.v12),
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "ChaingeKernel",
            targets: ["ChaingeKernel"]
        ),
        .executable(
            name: "Runner",
            targets: ["Runner"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/pebble8888/ed25519swift.git", from: "1.2.7"),
    ],
    targets: [
        .target(
            name: "ChaingeKernel",
            dependencies: [
                .product(name: "ed25519swift", package: "ed25519swift"),
            ]
        ),
        .executableTarget(
            name: "Runner",
            dependencies: ["ChaingeKernel"]
        ),
        .testTarget(
            name: "ChaingeKernelTests",
            dependencies: ["ChaingeKernel"],
            resources: [
                .copy("Resources/golden_vectors.json")
            ]
        ),
    ]
)

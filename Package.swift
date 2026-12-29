// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PureMac",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "PureMacCore", targets: ["PureMacCore"]),
        .executable(name: "PureMac", targets: ["PureMac"])
    ],
    targets: [
        .target(
            name: "PureMacCore",
            path: "Sources/PureMacCore"
        ),
        .executableTarget(
            name: "PureMac",
            dependencies: ["PureMacCore"],
            path: "Sources/PureMac",
            resources: [
                .copy("Resources")
            ]
        ),
        .testTarget(
            name: "PureMacCoreTests",
            dependencies: ["PureMacCore"],
            path: "Tests/PureMacCoreTests"
        )
    ]
)

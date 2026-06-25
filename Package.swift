// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "LeakKit",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "LeakKit", targets: ["LeakKit"]),
    ],
    targets: [
        .target(
            name: "LeakKit",
            linkerSettings: [.linkedFramework("AudioToolbox")]
        ),
        .testTarget(
            name: "LeakKitTests",
            dependencies: ["LeakKit"]
        ),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyMoreAppsKit",
    defaultLocalization: "zh-Hans",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "MoreAppsKit", targets: ["MoreAppsKit"])
    ],
    targets: [
        .target(
            name: "MoreAppsKit",
            path: "Sources/MoreAppsKit",
            resources: [.process("Resources")]
        )
    ]
)
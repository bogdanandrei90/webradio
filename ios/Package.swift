// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "WebRadio",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        // An xtool project contains exactly one library product: the app.
        .library(
            name: "WebRadio",
            targets: ["WebRadio"]
        ),
    ],
    targets: [
        .target(
            name: "WebRadio",
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)

// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "VibeCodeLight",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "VibeCodeLightCore", targets: ["VibeCodeLightCore"]),
        .executable(name: "VibeCode Light", targets: ["VibeCodeLightApp"])
    ],
    targets: [
        .target(
            name: "VibeCodeLightCore",
            path: "Sources/VibeCodeLightCore"
        ),
        .executableTarget(
            name: "VibeCodeLightApp",
            dependencies: ["VibeCodeLightCore"],
            path: "Sources/VibeCodeLightApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit")
            ]
        ),
        .testTarget(
            name: "VibeCodeLightCoreTests",
            dependencies: ["VibeCodeLightCore"],
            path: "Tests/VibeCodeLightCoreTests"
        )
    ]
)

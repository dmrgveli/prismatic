// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MayhemCompanion",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MayhemCompanion", targets: ["MayhemCompanion"])
    ],
    targets: [
        // Redraws champion art for the themes. Always optimised: per-pixel loops are unusable in a debug build.
        .target(
            name: "InkEngine",
            path: "Sources/InkEngine",
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .unsafeFlags(["-O"])
            ]
        ),
        .executableTarget(
            name: "MayhemCompanion",
            dependencies: ["InkEngine"],
            path: "Sources/MayhemCompanion",
            resources: [
                .copy("Resources/Skins")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "MayhemCompanionTests",
            dependencies: ["MayhemCompanion", "InkEngine"],
            path: "Tests/MayhemCompanionTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)

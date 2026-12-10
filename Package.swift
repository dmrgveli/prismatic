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
        .executableTarget(
            name: "MayhemCompanion",
            path: "Sources/MayhemCompanion",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "MayhemCompanionTests",
            dependencies: ["MayhemCompanion"],
            path: "Tests/MayhemCompanionTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)

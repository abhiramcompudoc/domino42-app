// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Domino42",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
        .library(name: "GameAI", targets: ["GameAI"]),
        .library(name: "GameUI", targets: ["GameUI"]),
        .executable(name: "Domino42App", targets: ["Domino42App"]),
    ],
    targets: [
        .target(
            name: "GameCore",
            dependencies: []
        ),
        .target(
            name: "GameAI",
            dependencies: ["GameCore"]
        ),
        .target(
            name: "GameUI",
            dependencies: ["GameCore", "GameAI"],
            resources: [
                .process("Resources"),
            ]
        ),
        .executableTarget(
            name: "Domino42App",
            dependencies: ["GameUI"],
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "GameCoreTests",
            dependencies: ["GameCore", "GameAI"]
        ),
        .testTarget(
            name: "GameUISnapshotTests",
            dependencies: ["GameUI"]
        ),
        .testTarget(
            name: "GameAITests",
            dependencies: ["GameAI", "GameCore"]
        ),
    ]
)


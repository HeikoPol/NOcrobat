// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NoCrobat",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NoCrobat",
            path: "Sources/NoCrobat",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "NoCrobatTests",
            dependencies: ["NoCrobat"]
        ),
    ]
)

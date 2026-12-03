// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ColorRewindApp",
    platforms: [.iOS(.v17), .macOS(.v13)],
    dependencies: [
        .package(path: "../../packages/ColoringCore")
    ],
    targets: [
        .executableTarget(
            name: "ColorRewindApp",
            dependencies: [.product(name: "ColoringCore", package: "ColoringCore")],
            path: "ColorRewind"
        )
    ]
)

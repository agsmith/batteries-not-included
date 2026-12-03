// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ColoringRenderer",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "ColoringRenderer", targets: ["ColoringRenderer"])],
    dependencies: [.package(path: "../ColoringCore")],
    targets: [
        .target(name: "ColoringRenderer", dependencies: ["ColoringCore"]),
        .testTarget(name: "ColoringRendererTests", dependencies: ["ColoringRenderer"])
    ]
)

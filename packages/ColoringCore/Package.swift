// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ColoringCore",
    // Keep the package manifest compatible with Swift 5.9; the app target may
    // raise its deployment target independently when the iOS workspace lands.
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "ColoringCore", targets: ["ColoringCore"])],
    targets: [
        .target(name: "ColoringCore"),
        .testTarget(name: "ColoringCoreTests", dependencies: ["ColoringCore"])
    ]
)

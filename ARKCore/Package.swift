// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "ARKCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ARKCore", targets: ["ARKCore"])
    ],
    targets: [
        .target(name: "ARKCore"),
        .testTarget(name: "ARKCoreTests", dependencies: ["ARKCore"])
    ]
)

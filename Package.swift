// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GalaticaCore",
    platforms: [.macOS(.v12)],
    products: [.library(name: "GalaticaCore", targets: ["GalaticaCore"])],
    targets: [
        .target(name: "GalaticaCore", path: "Galatica/Core"),
        .testTarget(name: "GalaticaCoreTests", dependencies: ["GalaticaCore"], path: "Tests/GalaticaCoreTests")
    ]
)

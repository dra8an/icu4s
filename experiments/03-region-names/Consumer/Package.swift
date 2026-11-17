// swift-tools-version: 6.0
import PackageDescription

// The demo app in its own package. It uses the component and the data as one shared library.
let package = Package(
    name: "Consumer",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "RegionNames", path: "..")],
    targets: [
        .executableTarget(name: "SharedDemo", dependencies: [.product(name: "ICU4SShared", package: "RegionNames")]),
    ]
)

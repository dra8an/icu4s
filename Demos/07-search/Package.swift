// swift-tools-version: 6.0
// Search as you type: collation search and normalization (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "CollationSearch", package: "icu4s"), .product(name: "Normalization", package: "icu4s")]

let package = Package(
    name: "07-search",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/07-search/Shared links it).
        .library(name: "Demo07SearchKit", type: .dynamic, targets: ["Demo07SearchKit"]),
        .library(name: "Demo07SearchData", type: .static, targets: ["Demo07SearchData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo07Search", dependencies: icu4s + ["Demo07SearchData"]),
        .target(name: "Demo07SearchData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo07SearchKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

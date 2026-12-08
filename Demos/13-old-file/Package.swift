// swift-tools-version: 6.0
// An old file: charset detection and converters (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "CharsetDetection", package: "icu4s"), .product(name: "TableConverters", package: "icu4s")]

let package = Package(
    name: "13-old-file",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/13-old-file/Shared links it).
        .library(name: "Demo13OldFileKit", type: .dynamic, targets: ["Demo13OldFileKit"]),
        .library(name: "Demo13OldFileData", type: .static, targets: ["Demo13OldFileData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo13OldFile", dependencies: icu4s + ["Demo13OldFileData"]),
        .target(name: "Demo13OldFileData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo13OldFileKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

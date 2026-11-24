// swift-tools-version: 6.0
// Segmentation and case mapping (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Segmentation", package: "icu4s"), .product(name: "CaseMapping", package: "icu4s")]

let package = Package(
    name: "11-words",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/11-words/Shared links it).
        .library(name: "Demo11WordsKit", type: .dynamic, targets: ["Demo11WordsKit"]),
        .library(name: "Demo11WordsData", type: .static, targets: ["Demo11WordsData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo11Words", dependencies: icu4s + ["Demo11WordsData"]),
        .target(name: "Demo11WordsData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo11WordsKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

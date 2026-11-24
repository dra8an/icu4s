// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation + transliteration + bidi-segmentation (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Transliteration", package: "icu4s"), .product(name: "Bidi", package: "icu4s"), .product(name: "Segmentation", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "L6-bidi-segmentation",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L6-bidi-segmentation/Shared links it).
        .library(name: "DemoL6BidiSegmentationKit", type: .dynamic, targets: ["DemoL6BidiSegmentationKit"]),
        .library(name: "DemoL6BidiSegmentationData", type: .static, targets: ["DemoL6BidiSegmentationData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL6BidiSegmentation", dependencies: icu4s + ["DemoL6BidiSegmentationData"]),
        .target(name: "DemoL6BidiSegmentationData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL6BidiSegmentationKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

// swift-tools-version: 6.0
// M3: transliteration, collation, segmentation (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Transliteration", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Segmentation", package: "icu4s")]

let package = Package(
    name: "M3-translit-collation-segmentation",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/M3-translit-collation-segmentation/Shared links it).
        .library(name: "DemoM3TranslitCollationSegmentationKit", type: .dynamic, targets: ["DemoM3TranslitCollationSegmentationKit"]),
        .library(name: "DemoM3TranslitCollationSegmentationData", type: .static, targets: ["DemoM3TranslitCollationSegmentationData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoM3TranslitCollationSegmentation", dependencies: icu4s + ["DemoM3TranslitCollationSegmentationData"]),
        .target(name: "DemoM3TranslitCollationSegmentationData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoM3TranslitCollationSegmentationKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

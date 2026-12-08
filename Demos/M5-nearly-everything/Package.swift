// swift-tools-version: 6.0
// M5: nearly every module (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "LocaleNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "CollationSearch", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "CompactNumbers", package: "icu4s"), .product(name: "Units", package: "icu4s"), .product(name: "RelativeDates", package: "icu4s"), .product(name: "Lists", package: "icu4s"), .product(name: "MessageFormats", package: "icu4s"), .product(name: "Normalization", package: "icu4s"), .product(name: "Segmentation", package: "icu4s"), .product(name: "CaseMapping", package: "icu4s"), .product(name: "Bidi", package: "icu4s"), .product(name: "Transliteration", package: "icu4s"), .product(name: "IDNA", package: "icu4s"), .product(name: "Spoof", package: "icu4s"), .product(name: "UnicodeSets", package: "icu4s"), .product(name: "CharsetDetection", package: "icu4s"), .product(name: "TableConverters", package: "icu4s"), .product(name: "AlphabeticIndexes", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "M5-nearly-everything",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/M5-nearly-everything/Shared links it).
        .library(name: "DemoM5NearlyEverythingKit", type: .dynamic, targets: ["DemoM5NearlyEverythingKit"]),
        .library(name: "DemoM5NearlyEverythingData", type: .static, targets: ["DemoM5NearlyEverythingData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoM5NearlyEverything", dependencies: icu4s + ["DemoM5NearlyEverythingData"]),
        .target(name: "DemoM5NearlyEverythingData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoM5NearlyEverythingKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

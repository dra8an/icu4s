// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation + transliteration (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Transliteration", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "L5-transliteration",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L5-transliteration/Shared links it).
        .library(name: "DemoL5TransliterationKit", type: .dynamic, targets: ["DemoL5TransliterationKit"]),
        .library(name: "DemoL5TransliterationData", type: .static, targets: ["DemoL5TransliterationData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL5Transliteration", dependencies: icu4s + ["DemoL5TransliterationData"]),
        .target(name: "DemoL5TransliterationData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL5TransliterationKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

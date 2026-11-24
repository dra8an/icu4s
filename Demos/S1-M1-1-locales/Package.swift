// swift-tools-version: 6.0
// M1 with 1 locale (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "S1-M1-1-locales",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/S1-M1-1-locales/Shared links it).
        .library(name: "DemoS1M11LocalesKit", type: .dynamic, targets: ["DemoS1M11LocalesKit"]),
        .library(name: "DemoS1M11LocalesData", type: .static, targets: ["DemoS1M11LocalesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoS1M11Locales", dependencies: icu4s + ["DemoS1M11LocalesData"]),
        .target(name: "DemoS1M11LocalesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoS1M11LocalesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

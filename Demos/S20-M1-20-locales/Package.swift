// swift-tools-version: 6.0
// M1 with 20 locales (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "S20-M1-20-locales",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/S20-M1-20-locales/Shared links it).
        .library(name: "DemoS20M120LocalesKit", type: .dynamic, targets: ["DemoS20M120LocalesKit"]),
        .library(name: "DemoS20M120LocalesData", type: .static, targets: ["DemoS20M120LocalesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoS20M120Locales", dependencies: icu4s + ["DemoS20M120LocalesData"]),
        .target(name: "DemoS20M120LocalesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoS20M120LocalesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

// swift-tools-version: 6.0
// M1 with 5 locales (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "S5-M1-5-locales",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/S5-M1-5-locales/Shared links it).
        .library(name: "DemoS5M15LocalesKit", type: .dynamic, targets: ["DemoS5M15LocalesKit"]),
        .library(name: "DemoS5M15LocalesData", type: .static, targets: ["DemoS5M15LocalesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoS5M15Locales", dependencies: icu4s + ["DemoS5M15LocalesData"]),
        .target(name: "DemoS5M15LocalesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoS5M15LocalesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

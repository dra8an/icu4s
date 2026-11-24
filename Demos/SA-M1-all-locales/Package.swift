// swift-tools-version: 6.0
// M1 with all locales (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "RuleNumbers", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "SA-M1-all-locales",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/SA-M1-all-locales/Shared links it).
        .library(name: "DemoSAM1AllLocalesKit", type: .dynamic, targets: ["DemoSAM1AllLocalesKit"]),
        .library(name: "DemoSAM1AllLocalesData", type: .static, targets: ["DemoSAM1AllLocalesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoSAM1AllLocales", dependencies: icu4s + ["DemoSAM1AllLocalesData"]),
        .target(name: "DemoSAM1AllLocalesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoSAM1AllLocalesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

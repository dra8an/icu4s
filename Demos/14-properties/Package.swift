// swift-tools-version: 6.0
// Unicode properties and sets (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "UnicodeProperties", package: "icu4s"), .product(name: "UnicodeSets", package: "icu4s")]

let package = Package(
    name: "14-properties",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/14-properties/Shared links it).
        .library(name: "Demo14PropertiesKit", type: .dynamic, targets: ["Demo14PropertiesKit"]),
        .library(name: "Demo14PropertiesData", type: .static, targets: ["Demo14PropertiesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo14Properties", dependencies: icu4s + ["Demo14PropertiesData"]),
        .target(name: "Demo14PropertiesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo14PropertiesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "L3-display-names",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L3-display-names/Shared links it).
        .library(name: "DemoL3DisplayNamesKit", type: .dynamic, targets: ["DemoL3DisplayNamesKit"]),
        .library(name: "DemoL3DisplayNamesData", type: .static, targets: ["DemoL3DisplayNamesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL3DisplayNames", dependencies: icu4s + ["DemoL3DisplayNamesData"]),
        .target(name: "DemoL3DisplayNamesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL3DisplayNamesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

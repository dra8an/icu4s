// swift-tools-version: 6.0
// Growth ladder: numbers + dates (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "L2-dates",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L2-dates/Shared links it).
        .library(name: "DemoL2DatesKit", type: .dynamic, targets: ["DemoL2DatesKit"]),
        .library(name: "DemoL2DatesData", type: .static, targets: ["DemoL2DatesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL2Dates", dependencies: icu4s + ["DemoL2DatesData"]),
        .target(name: "DemoL2DatesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL2DatesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

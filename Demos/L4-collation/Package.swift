// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "L4-collation",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L4-collation/Shared links it).
        .library(name: "DemoL4CollationKit", type: .dynamic, targets: ["DemoL4CollationKit"]),
        .library(name: "DemoL4CollationData", type: .static, targets: ["DemoL4CollationData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL4Collation", dependencies: icu4s + ["DemoL4CollationData"]),
        .target(name: "DemoL4CollationData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL4CollationKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

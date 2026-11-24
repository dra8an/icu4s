// swift-tools-version: 6.0
// Prices: currencies, compact numbers, percent (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "CompactNumbers", package: "icu4s")]

let package = Package(
    name: "02-prices",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/02-prices/Shared links it).
        .library(name: "Demo02PricesKit", type: .dynamic, targets: ["Demo02PricesKit"]),
        .library(name: "Demo02PricesData", type: .static, targets: ["Demo02PricesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo02Prices", dependencies: icu4s + ["Demo02PricesData"]),
        .target(name: "Demo02PricesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo02PricesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

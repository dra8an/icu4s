// swift-tools-version: 6.0
// M1: a date, display names, collation, numbers (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "M1-date-names-collation-numbers",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/M1-date-names-collation-numbers/Shared links it).
        .library(name: "DemoM1DateNamesCollationNumbersKit", type: .dynamic, targets: ["DemoM1DateNamesCollationNumbersKit"]),
        .library(name: "DemoM1DateNamesCollationNumbersData", type: .static, targets: ["DemoM1DateNamesCollationNumbersData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoM1DateNamesCollationNumbers", dependencies: icu4s + ["DemoM1DateNamesCollationNumbersData"]),
        .target(name: "DemoM1DateNamesCollationNumbersData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoM1DateNamesCollationNumbersKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

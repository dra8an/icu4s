// swift-tools-version: 6.0
// Growth ladder: numbers (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s")]

let package = Package(
    name: "L1-numbers",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/L1-numbers/Shared links it).
        .library(name: "DemoL1NumbersKit", type: .dynamic, targets: ["DemoL1NumbersKit"]),
        .library(name: "DemoL1NumbersData", type: .static, targets: ["DemoL1NumbersData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoL1Numbers", dependencies: icu4s + ["DemoL1NumbersData"]),
        .target(name: "DemoL1NumbersData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoL1NumbersKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

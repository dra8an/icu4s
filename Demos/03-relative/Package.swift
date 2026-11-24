// swift-tools-version: 6.0
// Relative dates and times (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "RelativeDates", package: "icu4s")]

let package = Package(
    name: "03-relative",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/03-relative/Shared links it).
        .library(name: "Demo03RelativeKit", type: .dynamic, targets: ["Demo03RelativeKit"]),
        .library(name: "Demo03RelativeData", type: .static, targets: ["Demo03RelativeData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo03Relative", dependencies: icu4s + ["Demo03RelativeData"]),
        .target(name: "Demo03RelativeData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo03RelativeKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

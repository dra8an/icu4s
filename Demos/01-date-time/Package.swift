// swift-tools-version: 6.0
// A date and a time in a locale and a time zone (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "01-date-time",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/01-date-time/Shared links it).
        .library(name: "Demo01DateTimeKit", type: .dynamic, targets: ["Demo01DateTimeKit"]),
        .library(name: "Demo01DateTimeData", type: .static, targets: ["Demo01DateTimeData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo01DateTime", dependencies: icu4s + ["Demo01DateTimeData"]),
        .target(name: "Demo01DateTimeData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo01DateTimeKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

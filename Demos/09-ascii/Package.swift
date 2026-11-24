// swift-tools-version: 6.0
// Transliteration to ASCII (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Transliteration", package: "icu4s")]

let package = Package(
    name: "09-ascii",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/09-ascii/Shared links it).
        .library(name: "Demo09AsciiKit", type: .dynamic, targets: ["Demo09AsciiKit"]),
        .library(name: "Demo09AsciiData", type: .static, targets: ["Demo09AsciiData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo09Ascii", dependencies: icu4s + ["Demo09AsciiData"]),
        .target(name: "Demo09AsciiData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo09AsciiKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

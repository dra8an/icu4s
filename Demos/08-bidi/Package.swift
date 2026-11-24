// swift-tools-version: 6.0
// Bidi: right-to-left text in display order (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Bidi", package: "icu4s")]

let package = Package(
    name: "08-bidi",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/08-bidi/Shared links it).
        .library(name: "Demo08BidiKit", type: .dynamic, targets: ["Demo08BidiKit"]),
        .library(name: "Demo08BidiData", type: .static, targets: ["Demo08BidiData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo08Bidi", dependencies: icu4s + ["Demo08BidiData"]),
        .target(name: "Demo08BidiData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo08BidiKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

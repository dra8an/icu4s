// swift-tools-version: 6.0
// M2: units, relative dates, lists (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Units", package: "icu4s"), .product(name: "RelativeDates", package: "icu4s"), .product(name: "Lists", package: "icu4s")]

let package = Package(
    name: "M2-units-relative-lists",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/M2-units-relative-lists/Shared links it).
        .library(name: "DemoM2UnitsRelativeListsKit", type: .dynamic, targets: ["DemoM2UnitsRelativeListsKit"]),
        .library(name: "DemoM2UnitsRelativeListsData", type: .static, targets: ["DemoM2UnitsRelativeListsData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoM2UnitsRelativeLists", dependencies: icu4s + ["DemoM2UnitsRelativeListsData"]),
        .target(name: "DemoM2UnitsRelativeListsData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoM2UnitsRelativeListsKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

// swift-tools-version: 6.0
// Growth ladder: numbers, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL1NumbersShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL1NumbersShared",
                          dependencies: [.product(name: "DemoL1NumbersKit", package: "L1-numbers"), .product(name: "DemoL1NumbersData", package: "L1-numbers")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

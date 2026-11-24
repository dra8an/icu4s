// swift-tools-version: 6.0
// M1 with 20 locales, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoS20M120LocalesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoS20M120LocalesShared",
                          dependencies: [.product(name: "DemoS20M120LocalesKit", package: "S20-M1-20-locales"), .product(name: "DemoS20M120LocalesData", package: "S20-M1-20-locales")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

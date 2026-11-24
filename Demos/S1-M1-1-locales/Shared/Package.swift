// swift-tools-version: 6.0
// M1 with 1 locale, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoS1M11LocalesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoS1M11LocalesShared",
                          dependencies: [.product(name: "DemoS1M11LocalesKit", package: "S1-M1-1-locales"), .product(name: "DemoS1M11LocalesData", package: "S1-M1-1-locales")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

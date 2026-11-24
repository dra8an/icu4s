// swift-tools-version: 6.0
// M1 with 5 locales, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoS5M15LocalesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoS5M15LocalesShared",
                          dependencies: [.product(name: "DemoS5M15LocalesKit", package: "S5-M1-5-locales"), .product(name: "DemoS5M15LocalesData", package: "S5-M1-5-locales")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

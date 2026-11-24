// swift-tools-version: 6.0
// M1 with all locales, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoSAM1AllLocalesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoSAM1AllLocalesShared",
                          dependencies: [.product(name: "DemoSAM1AllLocalesKit", package: "SA-M1-all-locales"), .product(name: "DemoSAM1AllLocalesData", package: "SA-M1-all-locales")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

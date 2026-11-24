// swift-tools-version: 6.0
// M5: nearly every module, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoM5NearlyEverythingShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoM5NearlyEverythingShared",
                          dependencies: [.product(name: "DemoM5NearlyEverythingKit", package: "M5-nearly-everything"), .product(name: "DemoM5NearlyEverythingData", package: "M5-nearly-everything")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

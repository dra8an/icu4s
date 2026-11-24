// swift-tools-version: 6.0
// Unicode properties and sets, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo14PropertiesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo14PropertiesShared",
                          dependencies: [.product(name: "Demo14PropertiesKit", package: "14-properties"), .product(name: "Demo14PropertiesData", package: "14-properties")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

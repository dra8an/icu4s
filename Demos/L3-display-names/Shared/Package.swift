// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL3DisplayNamesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL3DisplayNamesShared",
                          dependencies: [.product(name: "DemoL3DisplayNamesKit", package: "L3-display-names"), .product(name: "DemoL3DisplayNamesData", package: "L3-display-names")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

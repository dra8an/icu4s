// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL4CollationShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL4CollationShared",
                          dependencies: [.product(name: "DemoL4CollationKit", package: "L4-collation"), .product(name: "DemoL4CollationData", package: "L4-collation")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

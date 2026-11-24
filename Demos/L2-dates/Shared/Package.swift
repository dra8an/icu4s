// swift-tools-version: 6.0
// Growth ladder: numbers + dates, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL2DatesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL2DatesShared",
                          dependencies: [.product(name: "DemoL2DatesKit", package: "L2-dates"), .product(name: "DemoL2DatesData", package: "L2-dates")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

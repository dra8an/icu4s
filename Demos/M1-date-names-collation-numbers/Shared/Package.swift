// swift-tools-version: 6.0
// M1: a date, display names, collation, numbers, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoM1DateNamesCollationNumbersShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoM1DateNamesCollationNumbersShared",
                          dependencies: [.product(name: "DemoM1DateNamesCollationNumbersKit", package: "M1-date-names-collation-numbers"), .product(name: "DemoM1DateNamesCollationNumbersData", package: "M1-date-names-collation-numbers")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

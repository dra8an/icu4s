// swift-tools-version: 6.0
// M2: units, relative dates, lists, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoM2UnitsRelativeListsShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoM2UnitsRelativeListsShared",
                          dependencies: [.product(name: "DemoM2UnitsRelativeListsKit", package: "M2-units-relative-lists"), .product(name: "DemoM2UnitsRelativeListsData", package: "M2-units-relative-lists")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

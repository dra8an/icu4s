// swift-tools-version: 6.0
// Search as you type: collation search and normalization, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo07SearchShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo07SearchShared",
                          dependencies: [.product(name: "Demo07SearchKit", package: "07-search"), .product(name: "Demo07SearchData", package: "07-search")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

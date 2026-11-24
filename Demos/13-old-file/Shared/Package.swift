// swift-tools-version: 6.0
// An old file: charset detection and converters, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo13OldFileShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo13OldFileShared",
                          dependencies: [.product(name: "Demo13OldFileKit", package: "13-old-file"), .product(name: "Demo13OldFileData", package: "13-old-file")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

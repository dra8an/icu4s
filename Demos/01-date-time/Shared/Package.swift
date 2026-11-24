// swift-tools-version: 6.0
// A date and a time in a locale and a time zone, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo01DateTimeShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo01DateTimeShared",
                          dependencies: [.product(name: "Demo01DateTimeKit", package: "01-date-time"), .product(name: "Demo01DateTimeData", package: "01-date-time")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

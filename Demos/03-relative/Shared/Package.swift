// swift-tools-version: 6.0
// Relative dates and times, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo03RelativeShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo03RelativeShared",
                          dependencies: [.product(name: "Demo03RelativeKit", package: "03-relative"), .product(name: "Demo03RelativeData", package: "03-relative")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

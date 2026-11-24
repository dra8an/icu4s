// swift-tools-version: 6.0
// IDNA and spoof checks, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo10DomainsShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo10DomainsShared",
                          dependencies: [.product(name: "Demo10DomainsKit", package: "10-domains"), .product(name: "Demo10DomainsData", package: "10-domains")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

// swift-tools-version: 6.0
// Prices: currencies, compact numbers, percent, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo02PricesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo02PricesShared",
                          dependencies: [.product(name: "Demo02PricesKit", package: "02-prices"), .product(name: "Demo02PricesData", package: "02-prices")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

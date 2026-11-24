// swift-tools-version: 6.0
// Messages with plurals and lists, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo05MessagesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo05MessagesShared",
                          dependencies: [.product(name: "Demo05MessagesKit", package: "05-messages"), .product(name: "Demo05MessagesData", package: "05-messages")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

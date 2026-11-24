// swift-tools-version: 6.0
// Transliteration to ASCII, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo09AsciiShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo09AsciiShared",
                          dependencies: [.product(name: "Demo09AsciiKit", package: "09-ascii"), .product(name: "Demo09AsciiData", package: "09-ascii")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

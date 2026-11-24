// swift-tools-version: 6.0
// Segmentation and case mapping, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo11WordsShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo11WordsShared",
                          dependencies: [.product(name: "Demo11WordsKit", package: "11-words"), .product(name: "Demo11WordsData", package: "11-words")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

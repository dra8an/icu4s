// swift-tools-version: 6.0
// A language picker: display names, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo12LanguagesShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo12LanguagesShared",
                          dependencies: [.product(name: "Demo12LanguagesKit", package: "12-languages"), .product(name: "Demo12LanguagesData", package: "12-languages")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

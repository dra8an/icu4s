// swift-tools-version: 6.0
// Bidi: right-to-left text in display order, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo08BidiShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo08BidiShared",
                          dependencies: [.product(name: "Demo08BidiKit", package: "08-bidi"), .product(name: "Demo08BidiData", package: "08-bidi")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

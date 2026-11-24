// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation + transliteration + bidi-segmentation, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL6BidiSegmentationShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL6BidiSegmentationShared",
                          dependencies: [.product(name: "DemoL6BidiSegmentationKit", package: "L6-bidi-segmentation"), .product(name: "DemoL6BidiSegmentationData", package: "L6-bidi-segmentation")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

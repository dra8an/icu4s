// swift-tools-version: 6.0
// M3: transliteration, collation, segmentation, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoM3TranslitCollationSegmentationShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoM3TranslitCollationSegmentationShared",
                          dependencies: [.product(name: "DemoM3TranslitCollationSegmentationKit", package: "M3-translit-collation-segmentation"), .product(name: "DemoM3TranslitCollationSegmentationData", package: "M3-translit-collation-segmentation")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

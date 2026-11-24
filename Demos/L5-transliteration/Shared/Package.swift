// swift-tools-version: 6.0
// Growth ladder: numbers + dates + display-names + collation + transliteration, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoL5TransliterationShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoL5TransliterationShared",
                          dependencies: [.product(name: "DemoL5TransliterationKit", package: "L5-transliteration"), .product(name: "DemoL5TransliterationData", package: "L5-transliteration")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

// swift-tools-version: 6.0
// A language picker: display names (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "LocaleNames", package: "icu4s")]

let package = Package(
    name: "12-languages",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/12-languages/Shared links it).
        .library(name: "Demo12LanguagesKit", type: .dynamic, targets: ["Demo12LanguagesKit"]),
        .library(name: "Demo12LanguagesData", type: .static, targets: ["Demo12LanguagesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo12Languages", dependencies: icu4s + ["Demo12LanguagesData"]),
        .target(name: "Demo12LanguagesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo12LanguagesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

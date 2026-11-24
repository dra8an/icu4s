// swift-tools-version: 6.0
// A contact list: collation and the alphabetic index (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Collation", package: "icu4s"), .product(name: "AlphabeticIndexes", package: "icu4s")]

let package = Package(
    name: "06-contacts",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/06-contacts/Shared links it).
        .library(name: "Demo06ContactsKit", type: .dynamic, targets: ["Demo06ContactsKit"]),
        .library(name: "Demo06ContactsData", type: .static, targets: ["Demo06ContactsData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo06Contacts", dependencies: icu4s + ["Demo06ContactsData"]),
        .target(name: "Demo06ContactsData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo06ContactsKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

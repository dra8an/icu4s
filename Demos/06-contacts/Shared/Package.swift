// swift-tools-version: 6.0
// A contact list: collation and the alphabetic index, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo06ContactsShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo06ContactsShared",
                          dependencies: [.product(name: "Demo06ContactsKit", package: "06-contacts"), .product(name: "Demo06ContactsData", package: "06-contacts")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

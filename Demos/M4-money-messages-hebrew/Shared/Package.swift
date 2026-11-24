// swift-tools-version: 6.0
// M4: numbers, currencies, messages, a non-Gregorian calendar, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "DemoM4MoneyMessagesHebrewShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "DemoM4MoneyMessagesHebrewShared",
                          dependencies: [.product(name: "DemoM4MoneyMessagesHebrewKit", package: "M4-money-messages-hebrew"), .product(name: "DemoM4MoneyMessagesHebrewData", package: "M4-money-messages-hebrew")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

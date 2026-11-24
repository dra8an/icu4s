// swift-tools-version: 6.0
// M4: numbers, currencies, messages, a non-Gregorian calendar (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "MessageFormats", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "Calendars", package: "icu4s"), .product(name: "Dates", package: "icu4s")]

let package = Package(
    name: "M4-money-messages-hebrew",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/M4-money-messages-hebrew/Shared links it).
        .library(name: "DemoM4MoneyMessagesHebrewKit", type: .dynamic, targets: ["DemoM4MoneyMessagesHebrewKit"]),
        .library(name: "DemoM4MoneyMessagesHebrewData", type: .static, targets: ["DemoM4MoneyMessagesHebrewData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "DemoM4MoneyMessagesHebrew", dependencies: icu4s + ["DemoM4MoneyMessagesHebrewData"]),
        .target(name: "DemoM4MoneyMessagesHebrewData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "DemoM4MoneyMessagesHebrewKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

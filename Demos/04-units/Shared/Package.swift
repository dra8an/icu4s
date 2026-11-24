// swift-tools-version: 6.0
// Units: conversion and mixed units, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "Demo04UnitsShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "Demo04UnitsShared",
                          dependencies: [.product(name: "Demo04UnitsKit", package: "04-units"), .product(name: "Demo04UnitsData", package: "04-units")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)

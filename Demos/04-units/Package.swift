// swift-tools-version: 6.0
// Units: conversion and mixed units (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "Units", package: "icu4s")]

let package = Package(
    name: "04-units",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/04-units/Shared links it).
        .library(name: "Demo04UnitsKit", type: .dynamic, targets: ["Demo04UnitsKit"]),
        .library(name: "Demo04UnitsData", type: .static, targets: ["Demo04UnitsData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo04Units", dependencies: icu4s + ["Demo04UnitsData"]),
        .target(name: "Demo04UnitsData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo04UnitsKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

// swift-tools-version: 6.0
// IDNA and spoof checks (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "IDNA", package: "icu4s"), .product(name: "Spoof", package: "icu4s")]

let package = Package(
    name: "10-domains",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/10-domains/Shared links it).
        .library(name: "Demo10DomainsKit", type: .dynamic, targets: ["Demo10DomainsKit"]),
        .library(name: "Demo10DomainsData", type: .static, targets: ["Demo10DomainsData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo10Domains", dependencies: icu4s + ["Demo10DomainsData"]),
        .target(name: "Demo10DomainsData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo10DomainsKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

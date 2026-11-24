// swift-tools-version: 6.0
// Messages with plurals and lists (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [.product(name: "Core", package: "icu4s"), .product(name: "MessageFormats", package: "icu4s"), .product(name: "Lists", package: "icu4s")]

let package = Package(
    name: "05-messages",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/05-messages/Shared links it).
        .library(name: "Demo05MessagesKit", type: .dynamic, targets: ["Demo05MessagesKit"]),
        .library(name: "Demo05MessagesData", type: .static, targets: ["Demo05MessagesData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Demo05Messages", dependencies: icu4s + ["Demo05MessagesData"]),
        .target(name: "Demo05MessagesData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "Demo05MessagesKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)

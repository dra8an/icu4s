// swift-tools-version: 6.0
import PackageDescription

// An app in its own package. It uses the engine and the data as one shared library.
let package = Package(
    name: "Consumer",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "NeedSymbols", path: "..")],
    targets: [
        .executableTarget(name: "SharedGregorian", dependencies: [.product(name: "ICU4SShared", package: "NeedSymbols")]),
        .executableTarget(name: "SharedHebrew", dependencies: [.product(name: "ICU4SShared", package: "NeedSymbols")]),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DemoApp",
    defaultLocalization: "en",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(path: "../ICU4SKit"),
    ],
    targets: [
        .executableTarget(
            name: "DemoApp",
            dependencies: [.product(name: "ICU4S", package: "ICU4SKit"), "DemoAppICUData"],
            resources: [.process("Resources")]
        ),
        // The data of this app. The update command of the data tool writes its files.
        .target(name: "DemoAppICUData"),
    ]
)

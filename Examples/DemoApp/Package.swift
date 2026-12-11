// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DemoApp",
    defaultLocalization: "en",
    platforms: [.macOS("27.0"), .iOS("27.0"), .tvOS("27.0"), .watchOS("27.0"), .visionOS("27.0")],
    dependencies: [
        .package(path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "DemoApp",
            // TimeZoneNames: the names of zones ("Mitteleuropäische Normalzeit"); without it a zone is its offset.
            dependencies: [.product(name: "TimeZoneNames", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), .product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"],
            resources: [.process("Resources")]
        ),
        // The data of this app. The update command of the data tool writes its files.
        .target(name: "DemoAppICUData"),
    ]
)

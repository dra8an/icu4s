// swift-tools-version: 6.0
import PackageDescription

// The apps for the comparison with ICU4C. They take every locale and every calendar at
// run time, and icu-data.json asks for all of them: this package gets the full data.
let package = Package(
    name: "Verify",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(path: "../ICU4SKit"),
    ],
    targets: [
        .executableTarget(name: "DumpDates", dependencies: [.product(name: "ICU4S", package: "ICU4SKit"), "VerifyICUData"]),
        .executableTarget(name: "DumpRegions", dependencies: [.product(name: "ICU4S", package: "ICU4SKit"), "VerifyICUData"]),
        // The data of this package. The update command of the data tool writes its files.
        .target(name: "VerifyICUData"),
    ]
)

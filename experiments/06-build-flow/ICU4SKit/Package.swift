// swift-tools-version: 6.0
import PackageDescription

// The library as an app would depend on it. It holds the code and the declarations
// of the data symbols. It holds no data tables: each app brings its own.
let package = Package(
    name: "ICU4SKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ICU4S", targets: ["ICU4S"]),
        .plugin(name: "ICUDataCommand", targets: ["ICUDataCommand"]),
        .plugin(name: "ICUDataBuild", targets: ["ICUDataBuild"]),
    ],
    targets: [
        .target(name: "CICU4SData"),
        .target(name: "ICU4S", dependencies: ["CICU4SData"]),
        .plugin(name: "ICUDataBuild", capability: .buildTool()),
        .plugin(
            name: "ICUDataCommand",
            capability: .command(
                intent: .custom(verb: "icu-data", description: "Writes the data manifest and the data of this package"),
                permissions: [.writeToPackageDirectory(reason: "to write the data manifest and the data files")]
            )
        ),
    ]
)

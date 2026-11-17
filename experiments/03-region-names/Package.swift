// swift-tools-version: 6.0
import PackageDescription

// ICU4S_DATA selects the generated data target: Data/full (the default) or Data/cut.
let dataSet = Context.environment["ICU4S_DATA"] ?? "full"

let package = Package(
    name: "RegionNames",
    platforms: [.macOS(.v15)],
    products: [
        // The component and its data as one shared library.
        .library(name: "ICU4SShared", type: .dynamic, targets: ["ICU4S"]),
    ],
    targets: [
        .target(name: "CICU4SData", path: "Data/\(dataSet)"),
        .target(name: "ICU4S", dependencies: ["CICU4SData"]),
        .executableTarget(name: "RegionsDemo", dependencies: ["ICU4S"]),
        .executableTarget(name: "NoData", dependencies: ["ICU4S"]),
        .executableTarget(name: "NamesFr", dependencies: ["ICU4S"]),
        .executableTarget(name: "DumpAll", dependencies: ["ICU4S"]),
    ]
)

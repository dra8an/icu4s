// swift-tools-version: 6.0
import PackageDescription

// ICU4S_DATA selects the tables that the data target contains:
//   full       all tables (the default)
//   gregorian  only the Gregorian date names, and the locale anchors
let dataSet = Context.environment["ICU4S_DATA"] ?? "full"
let dataSources: [String] = dataSet == "gregorian"
    ? ["dates_names_gregorian.c", "locale_anchors.c"]
    : ["dates_names_gregorian.c", "dates_names_hebrew.c", "dates_names_japanese.c", "names_regions.c", "locale_anchors.c"]

let package = Package(
    name: "NeedSymbols",
    platforms: [.macOS(.v15)],
    products: [
        // The engine of style 3 and the data, as one shared library.
        .library(name: "ICU4SShared", type: .dynamic, targets: ["ICUValueC"]),
    ],
    targets: [
        .target(name: "CICUData", sources: dataSources),

        // Style 1: a calendar is a type (as an ICU4X marker), with its data behind a conformance.
        .target(name: "ICUGeneric", dependencies: ["CICUData"]),
        .executableTarget(name: "AppGenericHebrew", dependencies: ["ICUGeneric"]),

        // Style 2: a calendar is a value, a Swift static constant that is compiled into the caller.
        .target(name: "ICUValueSwift", dependencies: ["CICUData"]),
        .target(name: "ICUDynamicSwift", dependencies: ["ICUValueSwift"]),
        .executableTarget(name: "AppSwiftNone", dependencies: ["ICUValueSwift"]),
        .executableTarget(name: "AppSwiftGregorian", dependencies: ["ICUValueSwift"]),
        .executableTarget(name: "AppSwiftJapanese", dependencies: ["ICUValueSwift"]),
        .executableTarget(name: "AppSwiftDynamic", dependencies: ["ICUValueSwift", "ICUDynamicSwift"]),

        // Style 2 with only `@inlinable`, to see if that is enough.
        .target(name: "ICUValueInlinable", dependencies: ["CICUData"]),
        .executableTarget(name: "AppInlinableNone", dependencies: ["ICUValueInlinable"]),
        .executableTarget(name: "AppInlinableJapanese", dependencies: ["ICUValueInlinable"]),

        // Style 3: a calendar is a value, a C inline function that Swift imports as a static property.
        .target(name: "ICUValueC", dependencies: ["CICUData"]),
        .target(name: "ICUDynamicC", dependencies: ["ICUValueC"]),
        .executableTarget(name: "AppCNone", dependencies: ["ICUValueC"]),
        .executableTarget(name: "AppCGregorian", dependencies: ["ICUValueC"]),
        .executableTarget(name: "AppCDynamic", dependencies: ["ICUValueC", "ICUDynamicC"]),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

// ICU 4 Swift. The library holds the code and the declarations of the data symbols.
// It holds no data tables: each app brings its own, written by the tool `icu4s-data`.
let package = Package(
    name: "icu4s",
    platforms: [.macOS("27.0"), .iOS("27.0"), .tvOS("27.0"), .watchOS("27.0"), .visionOS("27.0")],
    products: [
        .library(name: "ICU4S", targets: ["ICU4S"]),
        .library(name: "Calendars", targets: ["Calendars"]),
        .library(name: "Numbers", targets: ["Numbers"]),
        .library(name: "CompactNumbers", targets: ["CompactNumbers"]),
        .library(name: "Currencies", targets: ["Currencies"]),
        .library(name: "NumberSkeletons", targets: ["NumberSkeletons"]),
        .library(name: "NumberRanges", targets: ["NumberRanges"]),
        .library(name: "RuleNumbers", targets: ["RuleNumbers"]),
        .library(name: "Units", targets: ["Units"]),
        .library(name: "MeasureUnits", targets: ["MeasureUnits"]),
        .library(name: "RelativeDates", targets: ["RelativeDates"]),
        .library(name: "RelativeDateStyles", targets: ["RelativeDateStyles"]),
        .library(name: "DateIntervals", targets: ["DateIntervals"]),
        .library(name: "DisplayNames", targets: ["DisplayNames"]),
        .library(name: "LocaleNames", targets: ["LocaleNames"]),
        .library(name: "Converters", targets: ["Converters"]),
        .library(name: "Dates", targets: ["Dates"]),
        .library(name: "DateTimeFormats", targets: ["DateTimeFormats"]),
        .executable(name: "icu4s-data", targets: ["icu4s-data"]),
        .plugin(name: "DataCommand", targets: ["DataCommand"]),
    ],
    targets: [
        // Only the declarations of the data symbols. The data target of an app defines them.
        .target(name: "CData"),
        // The calendar code (see Sources/CalendarEngines/README.md): the core and the Gregorian family from icu-swift, the other
        // calendars from the user's swift-foundation work (decision 104).
        .target(name: "CalendarCore", path: "Sources/CalendarEngines/CalendarCore"),
        .target(name: "CalendarSimple", dependencies: ["CalendarCore"], path: "Sources/CalendarEngines/CalendarSimple"),
        .target(name: "CalendarComplex", dependencies: ["CalendarCore", "CalendarSimple"], path: "Sources/CalendarEngines/CalendarComplex"),
        // The library. It has the calendars that are built on the Gregorian calendar.
        .target(name: "ICU4S", dependencies: ["CData"]),
        // The functions of the other calendars. An app adds this product when it names one of them.
        .target(name: "Calendars", dependencies: ["ICU4S", "CData", "CalendarCore", "CalendarComplex"]),
        // Number formatting. An app adds this product when it formats numbers; an app that formats only
        // dates does not get this code (the linker keeps all public code of a module that an app links).
        .target(name: "Numbers", dependencies: ["ICU4S", "CData"]),
        // The parts of number formatting that not every app needs (decision 117): each its own module, on the core of Numbers.
        .target(name: "CompactNumbers", dependencies: ["ICU4S", "CData", "Numbers"]),
        .target(name: "Currencies", dependencies: ["ICU4S", "CData", "Numbers"]),
        .target(name: "NumberSkeletons", dependencies: ["ICU4S", "CData", "Numbers", "CompactNumbers", "Currencies"]),
        // Numbering systems written by rules ("hant", "armn"): the engine, a product of its own (decision 91). The data of
        // an app refers to it only when the app has such a system.
        .target(name: "RuleNumbers"),
        // Ranges of numbers ("3–5 kg"): a product of its own (decision 74).
        .target(name: "NumberRanges", dependencies: ["ICU4S", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons"]),
        // Numbers with a unit of measure. A product of its own, as number formatting is.
        .target(name: "Units", dependencies: ["ICU4S", "Numbers", "CompactNumbers", "NumberSkeletons", "CData"]),
        // Units as values, with ICU4C's operations on them (product, reciprocal, prefixes): a product of its own.
        .target(name: "MeasureUnits", dependencies: ["ICU4S", "Units", "CData"]),
        .target(name: "RelativeDates", dependencies: ["ICU4S", "Numbers", "NumberSkeletons", "CData"]),
        // The relative styles of the date format ("today, 10:30"), and date intervals ("Jan 10 – 20"): products of their
        // own, so that an app that formats only dates does not carry their code.
        .target(name: "RelativeDateStyles", dependencies: ["ICU4S", "CData"]),
        .target(name: "DateIntervals", dependencies: ["ICU4S", "CData", "DateTimeFormats", "CalendarCore"]),
        // The display names of languages, scripts and regions. A product of its own.
        .target(name: "DisplayNames", dependencies: ["ICU4S", "CData"]),
        // The display name of a whole locale, and the reading of a locale identifier. A product of its own: an app
        // that shows a list of languages does not carry it.
        .target(name: "LocaleNames", dependencies: ["ICU4S", "DisplayNames", "CData"]),
        // Conversion between Unicode and other charsets. A product of its own.
        .target(name: "Converters", dependencies: ["ICU4S", "CData"]),
        // Dates as values with Temporal arithmetic (decisions 102, 103): PlainDate, added, until.
        .target(name: "Dates", dependencies: ["CalendarCore", "CalendarSimple", "CalendarComplex"]),
        .target(name: "DateTimeFormats", dependencies: ["ICU4S", "CalendarCore"]),
        // The data set format, the cut and the manifest: what the tool and the tests share.
        .target(name: "DataKit"),
        // The tool of an app developer: update, check, emit.
        .executableTarget(name: "icu4s-data", dependencies: ["DataKit"]),
        .plugin(
            name: "DataCommand",
            capability: .command(
                intent: .custom(verb: "icu-data", description: "Writes the data manifest and the data of this package"),
                permissions: [.writeToPackageDirectory(reason: "to write the data manifest and the data files")]
            ),
            dependencies: ["icu4s-data"]
        ),
        // For tests and for the comparison with ICU4C: the library on a data set that is loaded at run time.
        .target(name: "TestSupport", dependencies: ["ICU4S", "Calendars", "Dates", "DateTimeFormats", "DateIntervals", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "Units", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "DataKit"]),
        // Prints what the library gives, in the form of the ICU4C programs of Verification/oracle.
        .executableTarget(name: "icu4s-verify", dependencies: ["ICU4S", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "TestSupport"]),
        .testTarget(name: "DataKitTests", dependencies: ["DataKit"]),
        .testTarget(name: "LibraryTests", dependencies: ["ICU4S", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "DataKit", "TestSupport"]),
        .testTarget(name: "PortedTests", dependencies: ["ICU4S", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "DataKit", "TestSupport"]),
    ]
)

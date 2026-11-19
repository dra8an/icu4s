// swift-tools-version: 6.0
import PackageDescription

// ICU 4 Swift. The library holds the code and the declarations of the data symbols.
// It holds no data tables: each app brings its own, written by the tool `icu4s-data`.
let package = Package(
    name: "icu4s",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ICU4S", targets: ["ICU4S"]),
        .library(name: "ICU4SCalendars", targets: ["ICU4SCalendars"]),
        .library(name: "ICU4SNumbers", targets: ["ICU4SNumbers"]),
        .library(name: "ICU4SNumberRanges", targets: ["ICU4SNumberRanges"]),
        .library(name: "ICU4SRuleNumbers", targets: ["ICU4SRuleNumbers"]),
        .library(name: "ICU4SUnits", targets: ["ICU4SUnits"]),
        .library(name: "ICU4SMeasureUnits", targets: ["ICU4SMeasureUnits"]),
        .library(name: "ICU4SRelativeDates", targets: ["ICU4SRelativeDates"]),
        .library(name: "ICU4SRelativeDateStyles", targets: ["ICU4SRelativeDateStyles"]),
        .library(name: "ICU4SDateIntervals", targets: ["ICU4SDateIntervals"]),
        .library(name: "ICU4SDisplayNames", targets: ["ICU4SDisplayNames"]),
        .library(name: "ICU4SLocaleNames", targets: ["ICU4SLocaleNames"]),
        .library(name: "ICU4SConverters", targets: ["ICU4SConverters"]),
        .executable(name: "icu4s-data", targets: ["icu4s-data"]),
        .plugin(name: "ICUDataCommand", targets: ["ICUDataCommand"]),
    ],
    targets: [
        // Only the declarations of the data symbols. The data target of an app defines them.
        .target(name: "CICU4SData"),
        // The calendar code, a copy from the repository icu-swift (see Sources/Calendars/README.md).
        .target(name: "CalendarCore", path: "Sources/Calendars/CalendarCore"),
        .target(name: "CalendarSimple", dependencies: ["CalendarCore"], path: "Sources/Calendars/CalendarSimple"),
        .target(name: "CalendarComplex", dependencies: ["CalendarCore", "CalendarSimple"], path: "Sources/Calendars/CalendarComplex"),
        .target(name: "AstronomicalEngine", dependencies: ["CalendarCore"], path: "Sources/Calendars/AstronomicalEngine"),
        // The folder CalendarAstronomical of icu-swift is 2 targets here: the Islamic calendars need no astronomy.
        .target(name: "CalendarIslamic", dependencies: ["CalendarCore", "CalendarSimple"], path: "Sources/Calendars/CalendarAstronomical",
                sources: ["IslamicTabular.swift", "IslamicUmmAlQura.swift", "IslamicAstronomical.swift"]),
        .target(name: "CalendarAstronomical", dependencies: ["CalendarCore", "CalendarSimple", "AstronomicalEngine"], path: "Sources/Calendars/CalendarAstronomical",
                sources: ["ChineseCalendar.swift", "PackedChineseYear.swift"]),
        // The library. It has the calendars that are built on the Gregorian calendar.
        .target(name: "ICU4S", dependencies: ["CICU4SData"]),
        // The functions of the other calendars. An app adds this product when it names one of them.
        .target(name: "ICU4SCalendars", dependencies: ["ICU4S", "CICU4SData", "CalendarCore", "CalendarComplex", "CalendarIslamic"]),
        // Number formatting. An app adds this product when it formats numbers; an app that formats only
        // dates does not get this code (the linker keeps all public code of a module that an app links).
        .target(name: "ICU4SNumbers", dependencies: ["ICU4S", "CICU4SData"]),
        // Numbering systems written by rules ("hant", "armn"): the engine, a product of its own (decision 91). The data of
        // an app refers to it only when the app has such a system.
        .target(name: "ICU4SRuleNumbers"),
        // Ranges of numbers ("3–5 kg"): a product of its own (decision 74).
        .target(name: "ICU4SNumberRanges", dependencies: ["ICU4S", "ICU4SNumbers"]),
        // Numbers with a unit of measure. A product of its own, as number formatting is.
        .target(name: "ICU4SUnits", dependencies: ["ICU4S", "ICU4SNumbers", "CICU4SData"]),
        // Units as values, with ICU4C's operations on them (product, reciprocal, prefixes): a product of its own.
        .target(name: "ICU4SMeasureUnits", dependencies: ["ICU4S", "ICU4SUnits", "CICU4SData"]),
        .target(name: "ICU4SRelativeDates", dependencies: ["ICU4S", "ICU4SNumbers", "CICU4SData"]),
        // The relative styles of the date format ("today, 10:30"), and date intervals ("Jan 10 – 20"): products of their
        // own, so that an app that formats only dates does not carry their code.
        .target(name: "ICU4SRelativeDateStyles", dependencies: ["ICU4S", "CICU4SData"]),
        .target(name: "ICU4SDateIntervals", dependencies: ["ICU4S", "CICU4SData"]),
        // The display names of languages, scripts and regions. A product of its own.
        .target(name: "ICU4SDisplayNames", dependencies: ["ICU4S", "CICU4SData"]),
        // The display name of a whole locale, and the reading of a locale identifier. A product of its own: an app
        // that shows a list of languages does not carry it.
        .target(name: "ICU4SLocaleNames", dependencies: ["ICU4S", "ICU4SDisplayNames", "CICU4SData"]),
        // Conversion between Unicode and other charsets. A product of its own.
        .target(name: "ICU4SConverters", dependencies: ["ICU4S", "CICU4SData"]),
        // The data set format, the cut and the manifest: what the tool and the tests share.
        .target(name: "ICU4SDataKit"),
        // The tool of an app developer: update, check, emit.
        .executableTarget(name: "icu4s-data", dependencies: ["ICU4SDataKit"]),
        .plugin(
            name: "ICUDataCommand",
            capability: .command(
                intent: .custom(verb: "icu-data", description: "Writes the data manifest and the data of this package"),
                permissions: [.writeToPackageDirectory(reason: "to write the data manifest and the data files")]
            ),
            dependencies: ["icu4s-data"]
        ),
        // For tests and for the comparison with ICU4C: the library on a data set that is loaded at run time.
        .target(name: "ICU4STestSupport", dependencies: ["ICU4S", "ICU4SCalendars", "ICU4SNumbers", "ICU4SRuleNumbers", "ICU4SUnits", "ICU4SRelativeDates", "ICU4SRelativeDateStyles", "ICU4SDateIntervals", "ICU4SDisplayNames", "ICU4SLocaleNames", "ICU4SConverters", "ICU4SDataKit"]),
        // Prints what the library gives, in the form of the ICU4C programs of Verification/oracle.
        .executableTarget(name: "icu4s-verify", dependencies: ["ICU4S", "ICU4SNumbers", "ICU4SNumberRanges", "ICU4SUnits", "ICU4SMeasureUnits", "ICU4SRelativeDates", "ICU4SRelativeDateStyles", "ICU4SDateIntervals", "ICU4SDisplayNames", "ICU4SLocaleNames", "ICU4SConverters", "ICU4STestSupport"]),
        .testTarget(name: "ICU4SDataKitTests", dependencies: ["ICU4SDataKit"]),
        .testTarget(name: "ICU4STests", dependencies: ["ICU4S", "ICU4SNumbers", "ICU4SNumberRanges", "ICU4SRuleNumbers", "ICU4SUnits", "ICU4SMeasureUnits", "ICU4SRelativeDates", "ICU4SRelativeDateStyles", "ICU4SDateIntervals", "ICU4SDisplayNames", "ICU4SLocaleNames", "ICU4SConverters", "ICU4SDataKit", "ICU4STestSupport"]),
    ]
)

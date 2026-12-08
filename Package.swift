// swift-tools-version: 6.0
import PackageDescription

// ICU 4 Swift. The library holds the code and the declarations of the data symbols.
// It holds no data tables: each app brings its own, written by the tool `icu4s-data`.
let package = Package(
    name: "icu4s",
    platforms: [.macOS("27.0"), .iOS("27.0"), .tvOS("27.0"), .watchOS("27.0"), .visionOS("27.0")],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "DatePatterns", targets: ["DatePatterns"]),
        .library(name: "Plurals", targets: ["Plurals"]),
        .library(name: "Lists", targets: ["Lists"]),
        .library(name: "Normalization", targets: ["Normalization"]),
        .library(name: "Segmentation", targets: ["Segmentation"]),
        .library(name: "CaseMapping", targets: ["CaseMapping"]),
        .library(name: "Collation", targets: ["Collation"]),
        .library(name: "CollationSearch", targets: ["CollationSearch"]),
        .library(name: "Bidi", targets: ["Bidi"]),
        .library(name: "UnicodeProperties", targets: ["UnicodeProperties"]),
        .library(name: "UnicodePropertyNames", targets: ["UnicodePropertyNames"]),
        .library(name: "UnicodePropertySource", targets: ["UnicodePropertySource"]),
        .library(name: "UnicodeSets", targets: ["UnicodeSets"]),
        .library(name: "UnicodeNames", targets: ["UnicodeNames"]),
        .library(name: "UnicodeSetsRegex", targets: ["UnicodeSetsRegex"]),
        .library(name: "IDNA", targets: ["IDNA"]),
        .library(name: "Spoof", targets: ["Spoof"]),
        .library(name: "SpoofBidi", targets: ["SpoofBidi"]),
        .library(name: "AlphabeticIndexes", targets: ["AlphabeticIndexes"]),
        .library(name: "CharsetDetection", targets: ["CharsetDetection"]),
        .library(name: "Genders", targets: ["Genders"]),
        .library(name: "Locales", targets: ["Locales"]),
        .library(name: "LocaleTransforms", targets: ["LocaleTransforms"]),
        .library(name: "TimeZoneNames", targets: ["TimeZoneNames"]),
        .library(name: "MessageFormats", targets: ["MessageFormats"]),
        .library(name: "StringPrep", targets: ["StringPrep"]),
        .library(name: "Transliteration", targets: ["Transliteration"]),
        .library(name: "Calendars", targets: ["Calendars"]),
        .library(name: "Numbers", targets: ["Numbers"]),
        .library(name: "CompactNumbers", targets: ["CompactNumbers"]),
        .library(name: "Currencies", targets: ["Currencies"]),
        .library(name: "NumberSkeletons", targets: ["NumberSkeletons"]),
        .library(name: "NumberRanges", targets: ["NumberRanges"]),
        .library(name: "RuleNumbers", targets: ["RuleNumbers"]),
        .library(name: "SpelledOutNumbers", targets: ["SpelledOutNumbers"]),
        .library(name: "SpelledOutDecimalNumbers", targets: ["SpelledOutDecimalNumbers"]),
        .library(name: "LikelySubtags", targets: ["LikelySubtags"]),
        .library(name: "SegmentationDictionaries", targets: ["SegmentationDictionaries"]),
        .library(name: "SegmentationDictionariesCJ", targets: ["SegmentationDictionariesCJ"]),
        .library(name: "SentenceAbbreviations", targets: ["SentenceAbbreviations"]),
        .library(name: "Titlecasing", targets: ["Titlecasing"]),
        .library(name: "PersonNames", targets: ["PersonNames"]),
        .library(name: "Durations", targets: ["Durations"]),
        .library(name: "Units", targets: ["Units"]),
        .library(name: "MeasureUnits", targets: ["MeasureUnits"]),
        .library(name: "RelativeDates", targets: ["RelativeDates"]),
        .library(name: "RelativeDateStyles", targets: ["RelativeDateStyles"]),
        .library(name: "DateIntervals", targets: ["DateIntervals"]),
        .library(name: "DisplayNames", targets: ["DisplayNames"]),
        .library(name: "LocaleNames", targets: ["LocaleNames"]),
        .library(name: "Converters", targets: ["Converters"]),
        .library(name: "UnicodeConverters", targets: ["UnicodeConverters"]),
        .library(name: "TableConverters", targets: ["TableConverters"]),
        .library(name: "StatefulConverters", targets: ["StatefulConverters"]),
        .library(name: "AllConverters", targets: ["AllConverters"]),
        .library(name: "Dates", targets: ["Dates"]),
        .library(name: "DateParsing", targets: ["DateParsing"]),
        .library(name: "DatePatternParsing", targets: ["DatePatternParsing"]),
        .library(name: "DateTimeParsing", targets: ["DateTimeParsing"]),
        .library(name: "NumberParsing", targets: ["NumberParsing"]),
        .library(name: "CurrencyParsing", targets: ["CurrencyParsing"]),
        .library(name: "ZonedDateParsing", targets: ["ZonedDateParsing"]),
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
        .target(name: "Core", dependencies: ["CData"]),
        // Decision 185 (H1): the digits and numbering systems, and the region preferences, out of Core: an app that
        // formats no numbers or dates does not carry them (about 19 KB of code; Verification/benchmarks/separable-code.md).
        .target(name: "NumberingSystems", dependencies: ["Core", "CData"]),
        .target(name: "RegionalPreferences", dependencies: ["Core", "CData"]),
        // Date formatting with patterns, the pattern generator, time zones, the Gregorian-based calendars (decision 123).
        .target(name: "DatePatterns", dependencies: ["Core", "CData", "Plurals", "NumberingSystems", "RegionalPreferences"]),
        // The plural rules, above the core and below every formatter that chooses a text by the plural form (decision 123).
        .target(name: "PluralDigits", dependencies: ["Core"]),
        .target(name: "Plurals", dependencies: ["Core", "CData", "PluralDigits"]),
        // Lists: "a, b, and c" (decision 124).
        .target(name: "Lists", dependencies: ["Core", "CData"]),
        // Normalization: NFC, NFD, NFKC, NFKD (decision 125).
        .target(name: "Normalization", dependencies: ["Core", "CData"]),
        // Segmentation: grapheme clusters, words, sentences (decision 126).
        .target(name: "Segmentation", dependencies: ["Core", "CData"]),
        // Case mapping: lower, upper, title case, folding (decision 127).
        .target(name: "CaseMapping", dependencies: ["Core", "CData"]),
        // Collation, ported from the user's collation branch of swift-foundation (decision 129).
        .target(name: "Collation", dependencies: ["Core", "CData", "Normalization"]),
        // The bidirectional algorithm (decision 131); new components of 2026-11-21 are modules of their own, on Core only.
        .target(name: "Bidi", dependencies: ["Core", "CData"]),
        // The Unicode properties (decision 132): a data kind for each property.
        .target(name: "UnicodeProperties", dependencies: ["Core", "CData", "PropertyTables"]),
        // The names of properties and values, and the properties by their codes at run time (for patterns and rules): modules
        // of their own, so that an app that only reads properties carries neither (the review of 2026-12-02, item 9).
        .target(name: "UnicodePropertyNames", dependencies: ["Core", "CData", "PropertyTables"]),
        .target(name: "UnicodePropertySource", dependencies: ["Core", "CData", "UnicodeProperties", "UnicodePropertyNames", "UnicodeSets", "CharacterNameRegistry"]),
        // The registration of the character names (UnicodeNames sets them, UnicodeSets and Transliteration read them).
        .target(name: "CharacterNameRegistry", dependencies: []),
        // UnicodeSet and its patterns (decision 133).
        .target(name: "UnicodeSets", dependencies: ["Core", "CData", "CharacterNameRegistry"]),
        // The character names (decision 177): a module of its own, so that only an app that reads names carries their code.
        .target(name: "UnicodeNames", dependencies: ["Core", "CData", "PropertyTables", "CharacterNameRegistry"]),
        // A UnicodeSet as a component of Swift's Regex (decision 178).
        .target(name: "UnicodeSetsRegex", dependencies: ["Core", "UnicodeSets"]),
        // IDNA, UTS #46 (decision 134).
        .target(name: "IDNA", dependencies: ["Core", "CData", "Normalization"]),
        // Spoof checking, UTS #39 (decision 135).
        .target(name: "Spoof", dependencies: ["Core", "CData", "Normalization"]),
        // The bidi skeletons of spoof checking (decision 154): a module of its own, so that Spoof does not link Bidi.
        .target(name: "SpoofBidi", dependencies: ["Core", "CData", "Spoof", "Bidi"]),
        // The alphabetic index (decision 136).
        .target(name: "AlphabeticIndexes", dependencies: ["Core", "CData", "Collation"]),
        // Charset detection (decision 137).
        .target(name: "CharsetDetection", dependencies: ["Core", "CData"]),
        // The gender of a list of persons (decision 138).
        .target(name: "Genders", dependencies: ["Core", "CData"]),
        // A locale identifier read into its parts (question 25, decisions 214–216): no data, no other module.
        .target(name: "Locales"),
        // Likely subtags and canonical forms of a Locale (decision 215): the kind locales/transforms.
        .target(name: "LocaleTransforms", dependencies: ["Core", "CData", "Locales"]),
        // The names of time zones in date patterns (overnight T17): reached by DatePatterns through a data hook.
        .target(name: "TimeZoneNames", dependencies: ["Core", "CData", "NumberingSystems", "DatePatterns"]),
        // Message formatting (decision 139).
        .target(name: "MessageFormats", dependencies: ["Core", "CData", "Numbers", "NumberSkeletons", "Plurals", "DatePatterns", "Currencies", "CompactNumbers"]),
        // StringPrep, RFC 3454 (decision 141).
        .target(name: "StringPrep", dependencies: ["Core", "CData", "Normalization", "PropertyTables"]),
        // Transliteration (decision 142).
        .target(name: "Transliteration", dependencies: ["Core", "CData", "UnicodeProperties", "UnicodePropertyNames", "UnicodePropertySource", "CharacterNameRegistry", "UnicodeSets", "Normalization", "CaseMapping", "Segmentation"]),
        // The search with a collator (decision 129): apart, so that an app that only compares does not get it.
        .target(name: "CollationSearch", dependencies: ["Core", "Collation"]),
        // The functions of the other calendars. An app adds this product when it names one of them.
        .target(name: "Calendars", dependencies: ["Core", "DatePatterns", "CData", "CalendarCore", "CalendarComplex"]),
        // Number formatting. An app adds this product when it formats numbers; an app that formats only
        // dates does not get this code (the linker keeps all public code of a module that an app links).
        .target(name: "Numbers", dependencies: ["Core", "CData", "NumberingSystems", "PluralDigits"]),
        // The parts of number formatting that not every app needs (decision 117): each its own module, on the core of Numbers.
        .target(name: "CompactNumbers", dependencies: ["Core", "CData", "Numbers", "Plurals", "NumberingSystems"]),
        .target(name: "Currencies", dependencies: ["Core", "CData", "Numbers", "Plurals", "NumberingSystems"]),
        .target(name: "NumberSkeletons", dependencies: ["Core", "CData", "Numbers", "CompactNumbers", "Currencies", "Plurals", "NumberingSystems"]),
        // Numbering systems written by rules ("hant", "armn"): the engine, a product of its own (decision 91). The data of
        // an app refers to it only when the app has such a system.
        .target(name: "RuleNumbers"),
        // Spelled-out numbers (overnight T23, decision 220): on the engine of RuleNumbers, a product of its own.
        .target(name: "SpelledOutNumbers", dependencies: ["CData", "Core", "NumberingSystems", "Plurals", "RuleNumbers"]),
        // DecimalNumber into SpelledOutNumberFormatter (overnight T23): the glue of the two products, so that a spell-out app
        // does not carry Numbers (114 KB) and a number app does not carry the spell-out.
        .target(name: "SpelledOutDecimalNumbers", dependencies: ["CData", "Core", "Numbers", "SpelledOutNumbers"]),
        .target(name: "LikelySubtags"),
        .target(name: "SegmentationDictionaries", dependencies: ["Core", "CData"]),
        .target(name: "SegmentationDictionariesCJ", dependencies: ["Core", "CData", "Normalization"]),
        .target(name: "SentenceAbbreviations", dependencies: ["Core", "CData", "Segmentation"]),
        .target(name: "Titlecasing", dependencies: ["Core", "CaseMapping", "Segmentation"]),
        .target(name: "PropertyTables", dependencies: ["Core"]),
        .target(name: "Durations", dependencies: ["Core", "CData", "NumberSkeletons", "Units"]),
        .target(name: "PersonNames", dependencies: ["Core", "CData", "CaseMapping", "Segmentation", "PropertyTables"]),
        // Ranges of numbers ("3–5 kg"): a product of its own (decision 74).
        .target(name: "NumberRanges", dependencies: ["Core", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberingSystems"]),
        // Numbers with a unit of measure. A product of its own, as number formatting is.
        .target(name: "Units", dependencies: ["Core", "Numbers", "CompactNumbers", "NumberSkeletons", "CData", "NumberingSystems"]),
        // Units as values, with ICU4C's operations on them (product, reciprocal, prefixes): a product of its own.
        .target(name: "MeasureUnits", dependencies: ["Core", "Units", "CData"]),
        .target(name: "RelativeDates", dependencies: ["Core", "Numbers", "NumberSkeletons", "CData", "NumberingSystems"]),
        // The relative styles of the date format ("today, 10:30"), and date intervals ("Jan 10 – 20"): products of their
        // own, so that an app that formats only dates does not carry their code.
        .target(name: "RelativeDateStyles", dependencies: ["Core", "DatePatterns", "CData"]),
        .target(name: "DateIntervals", dependencies: ["Core", "DatePatterns", "CData", "DateTimeFormats", "CalendarCore", "NumberingSystems"]),
        // The display names of languages, scripts and regions. A product of its own.
        .target(name: "DisplayNames", dependencies: ["Core", "CData"]),
        // The display name of a whole locale, and the reading of a locale identifier. A product of its own: an app
        // that shows a list of languages does not carry it.
        .target(name: "LocaleNames", dependencies: ["Core", "DisplayNames", "CData"]),
        // Conversion between Unicode and other charsets. A product of its own.
        .target(name: "Converters", dependencies: ["Core", "CData"]),
        // The forms of Unicode, Latin-1 and ASCII (overnight T18): opened by name through a data hook.
        .target(name: "UnicodeConverters", dependencies: ["Core", "CData", "Converters"]),
        .target(name: "TableConverters", dependencies: ["Core", "CData", "Converters"]),
        .target(name: "StatefulConverters", dependencies: ["Core", "CData", "Converters", "TableConverters"]),
        .target(name: "AllConverters", dependencies: ["Converters", "UnicodeConverters", "TableConverters", "StatefulConverters"]),
        // Dates as values with Temporal arithmetic (decisions 102, 103): PlainDate, added, until.
        .target(name: "Dates", dependencies: ["CalendarCore", "CalendarSimple", "CalendarComplex"]),
        // The machine forms of the date values, ISO 8601 and RFC 9557 (overnight T20, decision 227): modules of their own,
        // so that apps that do not read them carry none of their code; the zoned one apart, for DateTimeFormats.
        .target(name: "DateParsing", dependencies: ["CalendarCore", "CalendarSimple"]),
        // The number parsers, ICU4C's strict parse (overnight T21, decision 228): a module of its own, so that an app that
        // only formats carries none of it.
        // The parsers' text helpers (folding, digits), shared by the number and the date parsers.
        .target(name: "ParsingCore"),
        .target(name: "NumberParsing", dependencies: ["Core", "Numbers", "ParsingCore"]),
        // The date parsers on the patterns (overnight T22): a module of their own, so that an app that only formats
        // dates carries none of it.
        .target(name: "DatePatternParsing", dependencies: ["CData", "Core", "DatePatterns", "NumberingSystems", "ParsingCore"]),
        .target(name: "DateTimeParsing", dependencies: ["CalendarCore", "CData", "DatePatternParsing", "DatePatterns", "DateTimeFormats"]),
        .target(name: "CurrencyParsing", dependencies: ["CData", "Core", "Currencies", "NumberParsing", "Numbers", "ParsingCore"]),
        .target(name: "ZonedDateParsing", dependencies: ["CalendarCore", "CData", "DatePatterns", "DateParsing", "DateTimeFormats"]),
        .target(name: "DateTimeFormats", dependencies: ["Core", "DatePatterns", "CalendarCore"]),
        // The data set format, the cut and the manifest: what the tool and the tests share.
        .target(name: "DataKit", dependencies: ["Core", "Locales", "UnicodeProperties", "UnicodeSets", "UnicodeNames", "UnicodePropertyNames", "UnicodePropertySource", "TableConverters", "UnicodeConverters", "SpelledOutNumbers"]),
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
        .target(name: "TestSupport", dependencies: ["TimeZoneNames", "AllConverters", "Core", "UnicodeNames", "Transliteration", "StringPrep", "MessageFormats", "Genders", "CharsetDetection", "AlphabeticIndexes", "Spoof", "SpoofBidi", "IDNA", "UnicodeSets", "UnicodeProperties", "Bidi", "Collation", "CaseMapping", "Segmentation", "Normalization", "Lists", "DatePatterns", "Calendars", "Dates", "DateTimeFormats", "DateIntervals", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "LikelySubtags", "SegmentationDictionaries", "SegmentationDictionariesCJ", "SentenceAbbreviations", "Units", "RelativeDates", "RelativeDateStyles", "DisplayNames", "LocaleNames", "Converters", "DataKit", "UnicodePropertyNames", "UnicodePropertySource"]),
        // Prints what the library gives, in the form of the ICU4C programs of Verification/oracle.
        .executableTarget(name: "icu4s-verify", dependencies: ["SpelledOutDecimalNumbers", "SpelledOutNumbers", "DatePatternParsing", "CurrencyParsing", "NumberParsing", "AllConverters", "Core", "SentenceAbbreviations", "Durations", "UnicodeSetsRegex", "UnicodeNames", "CollationSearch", "Transliteration", "StringPrep", "MessageFormats", "Genders", "CharsetDetection", "AlphabeticIndexes", "Spoof", "SpoofBidi", "IDNA", "UnicodeSets", "UnicodeProperties", "Bidi", "Collation", "CaseMapping", "Segmentation", "Normalization", "Lists", "DatePatterns", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "TestSupport", "Plurals", "NumberingSystems", "UnicodePropertyNames", "UnicodePropertySource"]),
        .testTarget(name: "DataKitTests", dependencies: ["DataKit", "UnicodePropertyNames", "UnicodePropertySource"]),
        .testTarget(name: "LibraryTests", dependencies: ["SpelledOutDecimalNumbers", "SpelledOutNumbers", "DateTimeParsing", "DatePatternParsing", "CurrencyParsing", "NumberParsing", "DateParsing", "ZonedDateParsing", "TimeZoneNames", "Locales", "LocaleTransforms", "SegmentationDictionariesCJ", "AllConverters", "Core", "NumberingSystems", "PluralDigits", "Collation", "CaseMapping", "Segmentation", "Normalization", "Lists", "DatePatterns", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "DataKit", "TestSupport", "Plurals", "UnicodePropertyNames", "UnicodePropertySource"]),
        .testTarget(name: "PortedTests", dependencies: ["SpelledOutDecimalNumbers", "SpelledOutNumbers", "DateTimeParsing", "DatePatternParsing", "CurrencyParsing", "NumberParsing", "TimeZoneNames", "Locales", "LocaleTransforms", "AllConverters", "NumberingSystems", "SentenceAbbreviations", "PersonNames", "Durations", "Core", "UnicodeSetsRegex", "UnicodeNames", "Transliteration", "StringPrep", "MessageFormats", "Genders", "CharsetDetection", "AlphabeticIndexes", "Spoof", "SpoofBidi", "IDNA", "UnicodeSets", "UnicodeProperties", "Bidi", "CollationSearch", "Collation", "CaseMapping", "Segmentation", "Normalization", "Lists", "DatePatterns", "Dates", "DateTimeFormats", "Numbers", "CompactNumbers", "Currencies", "NumberSkeletons", "NumberRanges", "RuleNumbers", "Units", "MeasureUnits", "RelativeDates", "RelativeDateStyles", "DateIntervals", "DisplayNames", "LocaleNames", "Converters", "DataKit", "TestSupport", "UnicodePropertyNames", "UnicodePropertySource"]),
    ]
)

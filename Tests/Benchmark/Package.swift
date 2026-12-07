// swift-tools-version: 6.0
// The benchmarks of icu4s against ICU4C (overnight S1; Tests/Benchmark/method.md). A package of its own: built in release,
// icu4s by path, its data written by the data tool into BenchmarkData as an app gets it. Run with Tests/Benchmark/run.sh.
import PackageDescription

let products = ["SpelledOutNumbers", "TimeZoneNames", "NumberParsing", "CurrencyParsing", "DatePatternParsing", "DateTimeParsing", "SpoofBidi", "NumberSkeletons", "Core", "Collation", "Normalization", "Segmentation", "CaseMapping", "Numbers", "Currencies", "CompactNumbers",
                "Plurals", "RuleNumbers", "MeasureUnits", "DatePatterns", "Bidi", "UnicodeProperties", "UnicodeNames", "IDNA", "Spoof", "StringPrep", "Transliteration",
                "AllConverters", "SegmentationDictionaries", "SegmentationDictionariesCJ", "CharsetDetection", "Units", "Lists", "LocaleNames", "AlphabeticIndexes", "Genders", "MessageFormats",
                "Dates", "DateTimeFormats", "DateIntervals", "RelativeDates", "Calendars", "NumberRanges", "UnicodeSets", "DisplayNames",
                "CollationSearch", "RelativeDateStyles"]
let package = Package(
    name: "Benchmark",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "Benchmark", dependencies: products.map { .product(name: $0, package: "icu4s") } + ["BenchmarkData"]),
        .target(name: "BenchmarkData"),
    ]
)

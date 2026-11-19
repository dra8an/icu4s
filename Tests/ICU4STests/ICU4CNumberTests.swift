// The number format tests of ICU4C. Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
import ICU4SNumberRanges
import ICU4SUnits
import ICU4STestSupport

/// Ranges of numbers against ICU4C (Tests/Golden/ranges-icu4c.txt: the skeletons and pairs of Verification/range-skeletons.txt
/// and range-pairs.txt, each collapse and identity fallback, in en, de, ar). The comparison of all identifiers is in
/// Scripts/verify-icu4c.sh numbers.
@Suite struct NumberRangeTests {
    @Test func againstICU4C() throws {
        let collapses: [String: ICURangeCollapse] = ["auto": .auto, "none": .none, "unit": .unit, "all": .all]
        let fallbacks: [String: ICURangeIdentityFallback] = ["single": .singleValue, "approxOrSingle": .approximatelyOrSingleValue,
                                                             "approx": .approximately, "range": .range]
        var formatters: [String: ICUNumberFormatter] = [:]
        var count = 0, wrong: [String] = []
        for line in golden("ranges-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + " " + f[1]
            if formatters[key] == nil { formatters[key] = try #require(numberFormatter(skeleton: f[1], locale: f[0]), "\(key)") }
            let ends = f[4].split(separator: " ").map { Double($0)! }
            let text = formatters[key]!.formatRange(ends[0], ends[1], collapse: collapses[f[2]]!, identityFallback: fallbacks[f[3]]!)
            if text != f[5] { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[3]) \(f[4]): \(text) | ICU4C \(f[5])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 5760)
    }
}

/// numbertest_range.cpp of ICU4C: the calls of assertFormatRange (Tests/Golden/numbertest-range-cases.tsv, taken out by
/// Verification/numbertest_range_cases.py; the settings of each range formatter as a number skeleton).
@Suite struct ICU4CNumberRangeTests {
    func run(_ test: String, count: Int) throws {
        let collapses: [String: ICURangeCollapse] = ["auto": .auto, "none": .none, "unit": .unit, "all": .all]
        let fallbacks: [String: ICURangeIdentityFallback] = ["single": .singleValue, "approxOrSingle": .approximatelyOrSingleValue,
                                                             "approx": .approximately, "range": .range]
        var done = 0, wrong: [String] = []
        for line in golden("numbertest-range-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f[0] == test else { continue }
            let formatter = try #require(numberFormatter(skeleton: f[3], locale: f[2]), "\(f[2]) \(f[3])")
            let text = formatter.formatRange(Double(f[6])!, Double(f[7])!, collapse: collapses[f[4]]!, identityFallback: fallbacks[f[5]]!)
            if text != f[8] { wrong.append("\(f[1]) \(f[2]) \(f[3]) \(f[6])–\(f[7]): \(text) | ICU4C \(f[8])") }
            done += 1
        }
        #expect(wrong.isEmpty, "\(wrong.count) wrong: \(wrong.prefix(6))")
        #expect(done == count)
    }

    @Test func testBasic() throws { try run("testBasic", count: 80) }
    @Test func testCollapse() throws { try run("testCollapse", count: 200) }
    @Test func testIdentity() throws { try run("testIdentity", count: 50) }
    @Test func test21358_SignPosition() throws { try run("test21358_SignPosition", count: 20) }
    @Test func test23110_PercentApproximately() throws { try run("test23110_PercentApproximately", count: 10) }

    @Test func testNaNInfinity() throws {
        let formatter = try #require(numberFormatter(skeleton: "", locale: "en"))
        #expect(formatter.formatRange(-.infinity, 0) == "-\u{221E} \u{2013} 0")
        #expect(formatter.formatRange(0, .infinity) == "0\u{2013}\u{221E}")
        #expect(formatter.formatRange(-.infinity, .infinity) == "-\u{221E} \u{2013} \u{221E}")
        #expect(formatter.formatRange(.nan, 0) == "NaN\u{2013}0")
        #expect(formatter.formatRange(0, .nan) == "0\u{2013}NaN")
        #expect(formatter.formatRange(.nan, .nan) == "~NaN")
        #expect(formatter.formatRange(decimal: "1000", decimal: "Infinity") == "1,000\u{2013}\u{221E}")
        #expect(formatter.formatRange(decimal: "-Infinity", decimal: "NaN") == "-\u{221E} \u{2013} NaN")
    }

    /// The numbering system of the skeleton gives the digits and the range pattern of that system (Thai has "-").
    /// Not the 2 cases with 2 formatters: the library has one formatter for both numbers.
    @Test func testCreateLNRFFromNumberingSystemInSkeleton() throws {
        let cases = [("en", ".### rounding-mode-half-up", "1\u{2013}234"), ("th", ".### rounding-mode-half-up numbering-system/thai", "\u{E51}-\u{E52}\u{E53}\u{E54}"),
                     ("en", ".### rounding-mode-half-up numbering-system/arab", "\u{661}\u{2013}\u{662}\u{663}\u{664}")]
        for (locale, skeleton, expected) in cases {
            #expect(try #require(numberFormatter(skeleton: skeleton, locale: locale)).formatRange(1, 234) == expected, "\(locale) \(skeleton)")
        }
    }

    /// The text of the 2 ranges (not the field positions).
    @Test func test21683_StateLeak() throws {
        let formatter = try #require(numberFormatter(skeleton: "", locale: "en"))
        #expect(formatter.formatRange(1, 2) == "1\u{2013}2")
        #expect(formatter.formatRange(1, 1) == "~1")
    }

    /// The plural form of a range: Slovenian, a pound in its full name, each pair of the forms one, two, few, other.
    @Test func testPlurals() throws {
        let formatter = try #require(numberFormatter(skeleton: "currency/GBP unit-width-full-name precision-integer", locale: "sl"))
        #expect(formatter.format(1) == "1 britanski funt" && formatter.format(2) == "2 britanska funta")
        #expect(formatter.format(3) == "3 britanski funti" && formatter.format(5) == "5 britanskih funtov")
        let names = [1: "britanski funti", 2: "britanska funta", 3: "britanski funti", 5: "britanskih funtov"]
        let expected: [(Double, Double, Int)] = [(1, 1, 3), (1, 2, 2), (1, 3, 3), (1, 5, 5), (2, 1, 3), (2, 2, 2), (2, 3, 3), (2, 5, 5),
                                                 (3, 1, 3), (3, 2, 2), (3, 3, 3), (3, 5, 5), (5, 1, 3), (5, 2, 2), (5, 3, 3), (5, 5, 5)]
        for (first, second, form) in expected {
            #expect(formatter.formatRange(first, second, identityFallback: .range) == "\(Int(first))\u{2013}\(Int(second)) \(names[form]!)", "\(first) \(second)")
        }
    }
}

/// compactdecimalformattest.cpp of ICU4C: the tables of CheckLocale and CheckLocaleWithCurrency
/// (Tests/Golden/compactdecimalformattest-cases.tsv, taken out by Verification/compactdecimalformattest_cases.py): a
/// CompactDecimalFormat with at most 2 significant digits is the skeleton "compact-short @#".
@Suite struct ICU4CCompactDecimalFormatTests {
    func run(_ test: String, count: Int) throws {
        var done = 0, wrong: [String] = []
        for line in golden("compactdecimalformattest-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f[0] == test else { continue }
            let formatter = try #require(numberFormatter(skeleton: f[2], locale: f[1]), "\(f[1]) \(f[2])")
            let text = formatter.format(Double(f[3])!)
            if text != f[4] { wrong.append("\(f[1]) \(f[2]) \(f[3]): \(text) | ICU4C \(f[4])") }
            done += 1
        }
        #expect(wrong.isEmpty, "\(wrong.count) wrong: \(wrong.prefix(6))")
        #expect(done == count)
    }

    @Test func TestEnglishShort() throws { try run("TestEnglishShort", count: 16) }
    @Test func TestSerbianShort() throws { try run("TestSerbianShort", count: 14) }
    @Test func TestSerbianLong() throws { try run("TestSerbianLong", count: 17) }
    @Test func TestSerbianLongNegative() throws { try run("TestSerbianLongNegative", count: 17) }
    @Test func TestJapaneseShort() throws { try run("TestJapaneseShort", count: 17) }
    @Test func TestSwahiliShort() throws { try run("TestSwahiliShort", count: 12) }
    @Test func TestEnglishCurrency() throws { try run("TestEnglishCurrency", count: 15) }
    @Test func TestGermanCurrency() throws { try run("TestGermanCurrency", count: 15) }
    @Test func TestChineseCurrency() throws { try run("TestChineseCurrency", count: 15) }
    @Test func TestCsShort() throws { try run("TestCsShort", count: 14) }
    @Test func TestSkLong() throws { try run("TestSkLong", count: 3) }
    @Test func TestSwahiliShortNegative() throws { try run("TestSwahiliShortNegative", count: 12) }
    @Test func TestArabicLong() throws { try run("TestArabicLong", count: 1) }

    /// The default precision of compact notation: a whole number, but 2 significant digits for a small one.
    @Test func TestDefaultSignificantDigits() throws {
        let formatter = try #require(numberFormatter(skeleton: "compact-short", locale: "en"))
        #expect(formatter.format(123456) == "123K" && formatter.format(12345) == "12K" && formatter.format(1234) == "1.2K" && formatter.format(123) == "123")
    }

    /// The text of each variant (Double, Int32, Int64); not the field positions.
    @Test func TestAPIVariants() throws {
        let formatter = try #require(numberFormatter(skeleton: "compact-short", locale: "en"))
        #expect(formatter.format(123456.0) == "123K" && formatter.format(123456) == "123K" && formatter.format(Int(Int64(123456))) == "123K")
    }
}

@Suite struct ICU4CNumberPermutationTests {
    /// numbertest_permutation.cpp with testdata/numberpermutationtest.txt: each skeleton is 3 settings; for each, 3 locales
    /// and the numbers 0, 91827.3645 and -0.22222. Tests/Golden/numberpermutationtest.txt is the file of ICU4C.
    @Test func testPermutations() throws {
        let numbers = [0, 91827.3645, -0.22222]
        var skeleton = "", locale = "", index = 0
        var done = 0, notDone: Set<String> = [], wrong: [String] = []
        for line in golden("numberpermutationtest.txt") where !line.hasPrefix("#") {
            if line.hasPrefix("    ") {
                defer { index += 1 }
                guard let formatter = numberFormatter(skeleton: skeleton, locale: locale) else { notDone.insert(skeleton); continue }
                let text = formatter.format(numbers[index])
                if text != line.dropFirst(4) { wrong.append("\(skeleton) | \(locale) | \(numbers[index]): \(text), expected \(line.dropFirst(4))") }
                done += 1
            } else if line.hasPrefix("  ") {
                locale = String(line.dropFirst(2))
                index = 0
            } else {
                skeleton = String(line)
            }
        }
        #expect(wrong == [], "\(wrong.count) wrong")
        // All 650 skeletons, each with 9 texts.
        #expect(done == 5850 && notDone.isEmpty, "\(done) texts compared, \(notDone.count) skeletons not done")
    }
}

/// numbertest_api.cpp: the cases of its tests that give a number skeleton, a locale, numbers and the expected texts
/// (Tests/Golden/numbertest-api.tsv, which Verification/numbertest_api_cases.py takes from the C++ file).
/// Each case is formatted with the skeleton and with the short form of the skeleton, as ICU4C does.
@Suite struct ICU4CNumberFormatterApiTests {
    struct Result { var done = 0, notDone = 0, wrong: [String] = [] }

    static let results: [String: Result] = {
        var results: [String: Result] = [:]
        for line in golden("numbertest-api.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let (test, message, skeleton, concise, locale, number, expected) = (fields[0], fields[1], fields[2], fields[3], fields[4], fields[5], fields[6])
            guard let formatter = numberFormatter(skeleton: skeleton, locale: locale), let short = numberFormatter(skeleton: concise, locale: locale) else {
                results[test, default: Result()].notDone += 1
                continue
            }
            let value = ["NaN": Double.nan, "Infinity": .infinity, "-Infinity": -.infinity][number] ?? Double(number)!
            for (path, text) in [("skeleton", formatter.format(value)), ("short skeleton", short.format(value))] where text != expected {
                results[test, default: Result()].wrong.append("\(message) [\(path) \(path == "skeleton" ? skeleton : concise)] \(locale) \(number): \(text), expected \(expected)")
            }
            results[test, default: Result()].done += 1
        }
        return results
    }()

    func check(_ test: String, done: Int, notDone: Int = 0) {
        let result = ICU4CNumberFormatterApiTests.results[test] ?? Result()
        #expect(result.wrong == [], "\(test): \(result.wrong.count) wrong")
        #expect(result.done == done && result.notDone == notDone, "\(test): \(result.done) done, \(result.notDone) not done")
    }

    @Test func notationSimple() { check("notationSimple", done: 19) }
    @Test func notationScientific() { check("notationScientific", done: 37) }
    @Test func notationCompact() { check("notationCompact", done: 83) }
    @Test func unitCurrency() { check("unitCurrency", done: 54) }
    @Test func unitPercent() { check("unitPercent", done: 48) }
    @Test func roundingFraction() { check("roundingFraction", done: 49) }
    @Test func roundingFigures() { check("roundingFigures", done: 9) }
    @Test func roundingFractionFigures() { check("roundingFractionFigures", done: 60) }
    @Test func roundingOther() { check("roundingOther", done: 157) }
    @Test func grouping() { check("grouping", done: 99) }
    @Test func integerWidth() { check("integerWidth", done: 92) }
    @Test func symbols() { check("symbols", done: 21) }
    @Test func sign() { check("sign", done: 32) }
    @Test func decimal() { check("decimal", done: 18) }
    @Test func scale() { check("scale", done: 58) }
    /// The formatting part of the tests of field positions.
    @Test func fieldPositionCases() { check("fieldPositionCoverage", done: 7); check("fieldPositionLogic", done: 1) }
    @Test func locale() { check("locale", done: 2) }
    // The tests of units of measure.
    @Test func unitMeasure() { check("unitMeasure", done: 57) }
    @Test func unitCompoundMeasure() { check("unitCompoundMeasure", done: 66) }
    @Test func unitArbitraryMeasureUnits() { check("unitArbitraryMeasureUnits", done: 15) }
    @Test func unitUsage() {
        check("unitUsage", done: 76)
        // Not done: 4 cases with a usage in compact notation.
        check("unitUsageSkeletons", done: 5, notDone: 4)
    }
}

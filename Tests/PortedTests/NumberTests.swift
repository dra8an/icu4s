// The number format tests of ICU4C. Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
import DataKit
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
@testable import NumberRanges
import Units
import TestSupport
@testable import NumberingSystems

/// Ranges of numbers against ICU4C (Tests/Golden/ranges-icu4c.txt: the skeletons and pairs of Verification/range-skeletons.txt
/// and range-pairs.txt, each collapse and identity fallback, in en, de, ar). The comparison of all identifiers is in
/// Scripts/verify-icu4c.sh numbers.
@Suite struct NumberRangeGoldenTests {
    @Test func againstICU4C() throws {
        let collapses: [String: RangeCollapse] = ["auto": .auto, "none": .none, "unit": .unit, "all": .all]
        let fallbacks: [String: RangeIdentityFallback] = ["single": .singleValue, "approxOrSingle": .approximatelyOrSingleValue,
                                                             "approx": .approximately, "range": .range]
        var formatters: [String: NumberOptionsFormatter] = [:]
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
@Suite struct NumberRangeTests {
    func run(_ test: String, count: Int) throws {
        let collapses: [String: RangeCollapse] = ["auto": .auto, "none": .none, "unit": .unit, "all": .all]
        let fallbacks: [String: RangeIdentityFallback] = ["single": .singleValue, "approxOrSingle": .approximatelyOrSingleValue,
                                                             "approx": .approximately, "range": .range]
        var done = 0, wrong: [String] = []
        for line in golden("numbertest-range-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f[0] == test else { continue }
            let formatter = try #require(numberFormatter(skeleton: f[3], locale: LocaleForm.bcp47(f[2])), "\(f[2]) \(f[3])")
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
@Suite struct CompactDecimalFormatTests {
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

@Suite struct NumberPermutationTests {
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
@Suite struct NumberFormatterApiTests {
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
        let result = NumberFormatterApiTests.results[test] ?? Result()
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

/// The tests of numbertest_api.cpp that are not calls of its helpers (those are in NumberFormatterApiTests).
@Suite struct NumberFormatterApiOtherTests {
    func text(_ skeleton: String, _ value: Double, _ locale: String = "en-US") throws -> String {
        try #require(numberFormatter(skeleton: skeleton, locale: locale), "\(skeleton)").format(value)
    }

    @Test func signNearZero() throws {
        let inputs = [1.1, 0.9, 0.1, -0.1, -0.9, -1.1]
        let cases: [(String, [String])] = [
            ("sign-auto", ["1", "1", "0", "-0", "-1", "-1"]), ("sign-always", ["+1", "+1", "+0", "-0", "-1", "-1"]),
            ("sign-except-zero", ["+1", "+1", "0", "0", "-1", "-1"]), ("sign-negative", ["1", "1", "0", "0", "-1", "-1"]),
        ]
        for (sign, expected) in cases {
            for (input, text) in zip(inputs, expected) { #expect(try self.text(sign + " precision-integer", input) == text, "\(sign) \(input)") }
        }
    }

    @Test func signCoverage() throws {
        let inputs = [-Double.infinity, -1, -0.0, 0, 1, .infinity, .nan, -Double.nan]
        let cases: [(String, [String])] = [
            ("sign-auto", ["-∞", "-1", "-0", "0", "1", "∞", "NaN", "-NaN"]), ("sign-always", ["-∞", "-1", "-0", "+0", "+1", "+∞", "+NaN", "-NaN"]),
            ("sign-never", ["∞", "1", "0", "0", "1", "∞", "NaN", "NaN"]), ("sign-except-zero", ["-∞", "-1", "0", "0", "+1", "+∞", "NaN", "NaN"]),
        ]
        for (sign, expected) in cases {
            for (input, text) in zip(inputs, expected) { #expect(try self.text(sign, input) == text, "\(sign) \(input) sign \(input.sign)") }
        }
    }

    /// The units percent and permille give the same text as the percent and permille of NoUnit, in every locale.
    @Test func percentParity() throws {
        var wrong: [String] = []
        for locale in full.data.locales.locales {
            for (plain, measure) in [("percent", "measure-unit/concentr-percent"), ("permille", "measure-unit/concentr-permille")] {
                let a = try text(plain, 50, locale), b = try text(measure, 50, locale)
                if a != b { wrong.append("\(locale) \(plain): \(a) \(b)") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }

    /// The case that formats (ICU-21668). The rest writes skeletons, which the library does not do.
    @Test func roundingIncrementRegressionTest() throws {
        #expect(try text("precision-increment/5000 rounding-mode-up", 5.625, "en") == "5,000")
    }

    @Test func roundingPriorityCoverageTest() throws {
        let cases: [(Double, [String])] = [
            (0.9999, ["1", "1", "1.00", "1.0"]), (9.9999, ["10", "10", "10.0", "10.0"]), (99.999, ["100", "100", "100.0", "100"]),
            (999.99, ["1000", "1000", "1000.0", "1000"]), (0, ["0", "0", "0.00", "0.0"]), (9.876, ["9.88", "9.9", "9.88", "9.9"]),
            (9.001, ["9", "9", "9.00", "9.0"]),
        ]
        let skeletons = [".#/@##r", ".#/@##s", ".0/@@@r", ".0/@@@s"]
        for (input, expected) in cases {
            for (skeleton, text) in zip(skeletons, expected) { #expect(try self.text(skeleton + " group-off", input, "en") == text, "\(skeleton) \(input)") }
        }
    }

    @Test func skeletonUserGuideExamples() throws {
        let cases: [(String, String, Double, String)] = [
            ("percent", "%", 25, "25%"), (".00", ".00", 25, "25.00"), ("percent .00", "% .00", 25, "25.00%"),
            ("scale/100", "scale/100", 0.3, "30"), ("percent scale/100", "%x100", 0.3, "30%"),
            ("measure-unit/length-meter", "unit/meter", 5, "5 m"),
            ("measure-unit/length-meter unit-width-full-name", "unit/meter unit-width-full-name", 5, "5 meters"),
            ("currency/CAD", "currency/CAD", 10, "CA$10.00"), ("currency/CAD unit-width-narrow", "currency/CAD unit-width-narrow", 10, "$10.00"),
            ("compact-short", "K", 5000, "5K"), ("compact-long", "KK", 5000, "5 thousand"),
            ("compact-short currency/CAD", "K currency/CAD", 5000, "CA$5K"), ("", "", 5000, "5,000"),
            ("group-min2", ",?", 5000, "5000"), ("group-min2", ",?", 15000, "15,000"), ("sign-always", "+!", 60, "+60"),
            ("sign-always", "+!", 0, "+0"), ("sign-except-zero", "+?", 60, "+60"), ("sign-except-zero", "+?", 0, "0"),
            ("sign-accounting currency/CAD", "() currency/CAD", -40, "(CA$40.00)"),
        ]
        for (skeleton, concise, input, expected) in cases {
            #expect(try text(skeleton, input) == expected, "\(skeleton)")
            #expect(try text(concise, input) == expected, "\(concise)")
        }
    }

    @Test func formatTypes() throws {
        let formatter = try #require(numberFormatter(skeleton: "", locale: "en"))
        #expect(formatter.format(514.23) == "514.23")
        #expect(formatter.format(51423) == "51,423")
        #expect(formatter.format(decimal: "98765432123456789E1") == "987,654,321,234,567,890")
        let digits = "0.009876543210987654321098765432109876543211"
        #expect(try #require(numberFormatter(skeleton: "precision-unlimited", locale: "en")).format(decimal: digits) == digits)
    }

    /// The texts; the library has no toDecimalNumber.
    @Test func toDecimalNumber() throws {
        #expect(try text("scale/100 @####", 9.87654321e12, "bn-BD") == "৯৮,৭৬,৫০,০০,০০,০০,০০০")
        #expect(try text("", 0, "bn-BD") == "০")
    }

    /// Padding is set by a pattern ("*x#,##0") in the library, so the test sets it on the settings. Positions: 0 before
    /// the prefix, 1 after it, 2 before the suffix, 3 after it.
    @Test func padding() throws {
        func formatter(_ skeleton: String, _ width: Int, _ text: String, _ position: Int) throws -> NumberOptionsFormatter {
            var options = try #require(NumberOptions(skeleton: skeleton))
            options.padding = (width, text, position)
            return try #require(numberFormatter(options: options, locale: "en"))
        }
        let descending = [87650, 8765, 876.5, 87.65, 8.765, 0.8765, 0.08765, 0.008765, 0]
        let cases: [(String, Int, String, [String])] = [
            ("", 8, "*", ["**87,650", "***8,765", "***876.5", "***87.65", "***8.765", "**0.8765", "*0.08765", "0.008765", "*******0"]),
            ("", 8, "𐇤", ["𐇤𐇤87,650", "𐇤𐇤𐇤8,765", "𐇤𐇤𐇤876.5", "𐇤𐇤𐇤87.65", "𐇤𐇤𐇤8.765", "𐇤𐇤0.8765", "𐇤0.08765", "0.008765", "𐇤𐇤𐇤𐇤𐇤𐇤𐇤0"]),
            ("numbering-system/mathsanb", 8, "*", ["**𝟴𝟳,𝟲𝟱𝟬", "***𝟴,𝟳𝟲𝟱", "***𝟴𝟳𝟲.𝟱", "***𝟴𝟳.𝟲𝟱", "***𝟴.𝟳𝟲𝟱", "**𝟬.𝟴𝟳𝟲𝟱", "*𝟬.𝟬𝟴𝟳𝟲𝟱", "𝟬.𝟬𝟬𝟴𝟳𝟲𝟱", "*******𝟬"]),
            ("currency/GBP unit-width-iso-code", 10, "*", ["GBP\u{A0}87,650.00", "GBP\u{A0}8,765.00", "GBP*876.50", "GBP**87.65", "GBP***8.76", "GBP***0.88", "GBP***0.09", "GBP***0.01", "GBP***0.00"]),
        ]
        for (skeleton, width, text, expected) in cases {
            let padded = try formatter(skeleton, width, text, 1)
            for (value, result) in zip(descending, expected) { #expect(padded.format(value) == result, "\(skeleton) \(text) \(value)") }
        }
        #expect(try formatter("", 8, "*", 0).format(-88.88) == "**-88.88")
        #expect(try formatter("", 8, "*", 1).format(-88.88) == "-**88.88")
        #expect(try formatter("percent", 8, "*", 2).format(88.88) == "88.88**%")
        #expect(try formatter("percent", 8, "*", 3).format(88.88) == "88.88%**")
        // ICU4C says that this is wrong (13 characters, not 12); the library does the same.
        #expect(try formatter("currency/GBP unit-width-iso-code", 12, "0", 1).format(514.23) == "GBP\u{A0}000514.23")
    }

    /// The errors that a skeleton can express: a text that is not a number, and more than 999 digits.
    @Test func errors() throws {
        #expect(try #require(numberFormatter(skeleton: "", locale: "en")).format(decimal: "1x2") == nil)
    }

    /// The limits of each setting: 999 fraction, significant and integer digits, at least 1 significant digit.
    /// (ICU4C's other limits are of negative arguments, which a skeleton cannot have.) The same as ICU4C for
    /// these skeletons (compared with its oracle, 98 skeletons).
    @Test func validRanges() throws {
        for n in [1, 2, 998, 999, 1000, 1001] {
            let valid = n <= 999
            func check(_ skeleton: String, lowest: Int = 0) {
                #expect((NumberOptions(skeleton: skeleton) != nil) == (valid && n >= lowest), "\(skeleton.prefix(20)) \(n)")
            }
            check("." + String(repeating: "0", count: n))
            check("." + String(repeating: "0", count: n) + "+")
            check("." + String(repeating: "#", count: n), lowest: 1)
            check(String(repeating: "@", count: n), lowest: 1)
            check(String(repeating: "@", count: n) + "+", lowest: 1)
            check("@" + String(repeating: "#", count: max(0, n - 1)), lowest: 1)
            check("integer-width/+" + String(repeating: "0", count: n))
        }
    }
}

/// numbertest_skeletons.cpp measurementSystemOverride: the keyword ms of the locale with a usage.
@Suite struct MeasurementSystemTests {
    @Test func measurementSystemOverride() throws {
        let cases = [
            ("nn-NO", "wind", "0,34 m/s"), ("nn-NO-u-ms-metric", "wind", "0,34 m/s"), ("nn-NO-u-ms-ussystem", "wind", "0,76 mile/t"),
            ("fr-FR", "wind", "1,2\u{202F}km/h"), ("fr-FR-u-ms-metric", "wind", "1,2\u{202F}km/h"), ("fr-FR-u-ms-ussystem", "wind", "0,76\u{202F}mi/h"),
            ("en-US", "wind", "0.76 mph"), ("en-US-u-ms-metric", "wind", "1.2 km/h"), ("en-US-u-ms-ussystem", "wind", "0.76 mph"),
            ("nn-NO", "default", "1,2 km/t"), ("nn-NO-u-ms-metric", "default", "1,2 km/t"), ("nn-NO-u-ms-ussystem", "default", "0,76 mile/t"),
            ("fr-FR", "default", "1,2\u{202F}km/h"), ("fr-FR-u-ms-metric", "default", "1,2\u{202F}km/h"), ("fr-FR-u-ms-ussystem", "default", "0,76\u{202F}mi/h"),
            ("en-US", "default", "0.76 mph"), ("en-US-u-ms-metric", "default", "1.2 km/h"), ("en-US-u-ms-ussystem", "default", "0.76 mph"),
        ]
        for (locale, usage, expected) in cases {
            let text = numberFormatter(skeleton: "unit/kilometer-per-hour usage/\(usage)", locale: locale)?.format(1.23)
            #expect(text == expected, "\(locale) \(usage)")
        }
    }
}

/// The numbering systems written by rules (RuleNumbers) against ICU4C: Tests/Golden/rule-numbers-icu4c.txt, the
/// systems of Verification/rule-systems.txt and the numbers of rule-numbers.txt in en and de. The comparison of all
/// locales is in Scripts/verify-icu4c.sh numbers.
@Suite struct RuleNumbersTests {
    @Test func againstICU4C() throws {
        let format = full.numberFormat
        let table = NumbersTable(table: TableReader(table: format.numbers, locales: format.locales, kind: 3, name: "numbers"))
        var same = 0, wrong: [String] = []
        for line in golden("rule-numbers-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let start = LocaleStart(table: table.table, kind: "numbers", identifier: fields[0]).start
            let text = try #require(table.formatByRules(Double(fields[2])!, system: fields[1], from: start), "\(fields[1])")
            if text == fields[3] { same += 1 } else { wrong.append("\(fields[0]) \(fields[1]) \(fields[2]): \(text), ICU4C \(fields[3])") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(same == 1_764)
    }

    /// CLDR 49's test data of the numbering systems written by rules (common/testData/rbnf, the lines "number" of
    /// root's rule sets armenian-upper, roman-lower, hebrew, tamil, ...: Tests/Golden/cldr-rbnf-numbering-systems.tsv,
    /// the rule set as its numbering system). Not: georgian-upper, hebrew-item, zz-default, which no system uses.
    @Test func cldrTestData() throws {
        let format = full.numberFormat
        let table = NumbersTable(table: TableReader(table: format.numbers, locales: format.locales, kind: 3, name: "numbers"))
        let start = LocaleStart(table: table.table, kind: "numbers", identifier: "und").start
        var same = 0, wrong: [String] = []
        var setAside = 0
        for line in golden("cldr-rbnf-numbering-systems.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            // The systems written by hand cover what dates need (known-differences.md): no negative numbers, fractions,
            // exact thousands in words (hebr "אלף") or numbers from a million.
            let value = Double(fields[1])!
            if ["roman", "romanlow", "hebr"].contains(fields[0]),
               value < 0 || value != value.rounded() || (fields[0] == "hebr" && value >= 1000 && value.truncatingRemainder(dividingBy: 1000) == 0)
                || value >= 1_000_000 {
                setAside += 1
                continue
            }
            // The systems written by hand (roman, romanlow, hebr; known-differences.md) through the number style.
            let text = ["roman", "romanlow", "hebr"].contains(fields[0])
                ? format.formatter(style: .decimal, inLocaleIdentifier: "und-u-nu-" + fields[0]).format(Double(fields[1])!)
                : table.formatByRules(Double(fields[1])!, system: fields[0], from: start)
            if text == fields[2] { same += 1 } else { wrong.append("\(fields[0]) \(fields[1]): \(text ?? "nil"), CLDR \(fields[2])") }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong)")
        #expect(same + wrong.count + setAside == 1_232 && setAside == 23, "\(setAside) set aside")
    }

    /// The decimal style of a locale with the keyword nu of such a system gives the same texts, as ICU4C's
    /// NumberFormat::createInstance (the golden file is of NumberFormat with "@numbers=").
    @Test func styleWithKeyword() throws {
        var wrong: [String] = []
        for line in golden("rule-numbers-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let formatter = full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: fields[0] + "-u-nu-" + fields[1])
            let text = formatter.format(Double(fields[2])!)
            if text != fields[3] { wrong.append("\(fields[0]) \(fields[1]) \(fields[2]): \(text), ICU4C \(fields[3])") }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(5))")
    }
}

/// cpluralrulestest.c, the C API of plural rules. A number formatted with "#0.00" ("1.00") has the form of its text.
@Suite struct PluralRulesCTests {
    @Test func TestPluralRules() throws {
        let cases: [(String, Double, String, String)] = [
            ("en", 0, "other", "other"), ("en", 0.5, "other", "other"), ("en", 1, "one", "other"), ("en", 1.5, "other", "other"), ("en", 2, "other", "other"),
            ("fr", 0, "one", "one"), ("fr", 0.5, "one", "one"), ("fr", 1, "one", "one"), ("fr", 1.5, "one", "one"), ("fr", 2, "other", "other"),
            ("ru", 0, "many", "other"), ("ru", 0.5, "other", "other"), ("ru", 1, "one", "other"), ("ru", 1.5, "other", "other"), ("ru", 2, "few", "other"),
            ("ru", 5, "many", "other"), ("ru", 10, "many", "other"), ("ru", 11, "many", "other"),
        ]
        for (locale, value, plain, twoDecimals) in cases {
            let rules = full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(rules.category(for: value).rawValue == plain, "\(locale) \(value)")
            let text = try #require(numberFormatter(skeleton: ".00 group-off", locale: "en")).format(value)
            #expect(rules.category(forDecimal: text)?.rawValue == twoDecimals, "\(locale) \(text)")
        }
    }

    @Test func TestOrdinalRules() throws {
        #expect(full.pluralRules.rules(.ordinal, inLocaleIdentifier: "en").category(for: 2) == .two)
    }

    @Test func TestGetKeywords() throws {
        let cases: [(String, Set<String>)] = [
            ("zh", ["other"]), ("en", ["one", "other"]), ("fr", ["one", "many", "other"]), ("lv", ["zero", "one", "other"]),
            ("hr", ["one", "few", "other"]), ("sl", ["one", "two", "few", "other"]), ("he", ["one", "two", "other"]),
            ("cs", ["one", "few", "many", "other"]), ("ar", ["zero", "one", "two", "few", "many", "other"]),
        ]
        for (locale, expected) in cases {
            #expect(Set(full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47(locale)).categories.map(\.rawValue)) == expected, "\(locale)")
        }
    }

    /// 100.2 formatted with ".00" is "100,20" in hr: "other".
    @Test func TestFormatted() throws {
        let text = try #require(numberFormatter(skeleton: ".00 group-off", locale: "en")).format(100.2)
        #expect(full.pluralRules.rules(inLocaleIdentifier: "hr").category(forDecimal: text) == .other)
    }

    /// 102–201 in sl: "two" and "one" give "few" (the plural ranges of the language).
    @Test func TestSelectRange() throws {
        let rules = full.pluralRules.rules(inLocaleIdentifier: "sl")
        var options = NumberOptions()
        options.selectsPluralForms = true
        let formatter = full.compactNumberFormat.resolve(options, "sl")
        let index = { (c: PluralCategory) in PluralCategory.allCases.firstIndex(of: c)! }
        let range = formatter.pluralRange(index(rules.category(for: 102)), index(rules.category(for: 201)))
        #expect(PluralCategory.allCases[range] == .few)
    }
}

/// unumberformattertst.c, the C API of the number formatter: the formats. The simple number formatter is a skeleton
/// here (its operations on a number in place are not).
@Suite struct NumberFormatterCTests {
    @Test func TestSkeletonFormatToString() throws {
        let formatter = try #require(numberFormatter(skeleton: "precision-integer currency/USD sign-accounting", locale: "en"))
        #expect(formatter.format(-444444) == "($444,444)")
        #expect(formatter.format(-5142.3) == "($5,142)")
        #expect(formatter.format(decimal: "9.876E2") == "$988")
    }

    @Test func TestExampleCode() throws {
        #expect(try #require(numberFormatter(skeleton: "precision-integer", locale: "en")).format(5142.3) == "5,142")
    }

    @Test func TestSimpleNumberFormatter() throws {
        #expect(try #require(numberFormatter(skeleton: "", locale: "bn")).format(1000007) == "১০,০০,০০৭")
        #expect(try #require(numberFormatter(skeleton: "group-on-aligned", locale: "de-CH")).format(4321) == "4'321")
    }

    /// Every pair of these units as a unit per unit formats in ar (ICU4C leaves out the volumes: ICU-23104).
    @Test func TestPerUnitInArabic() throws {
        let units = ["area-acre","digital-bit","digital-byte","temperature-celsius","length-centimeter","duration-day","angle-degree","temperature-fahrenheit","volume-fluid-ounce","length-foot","volume-gallon","digital-gigabit","digital-gigabyte","mass-gram","area-hectare","duration-hour","length-inch","digital-kilobit","digital-kilobyte","mass-kilogram","length-kilometer","volume-liter","digital-megabit","digital-megabyte","length-meter","length-mile","length-mile-scandinavian","volume-milliliter","length-millimeter","duration-millisecond","duration-minute","duration-month","mass-ounce","concentr-percent","digital-petabyte","mass-pound","duration-second","mass-stone","digital-terabit","digital-terabyte","duration-week","length-yard","duration-year"].filter { !$0.hasPrefix("volume-") }
        var failed: [String] = []
        for a in units {
            for b in units {
                let skeleton = "measure-unit/\(a) per-measure-unit/\(b)"
                if numberFormatter(skeleton: skeleton, locale: "ar")?.format(1.5).isEmpty ?? true { failed.append(skeleton) }
            }
        }
        #expect(failed.isEmpty, "\(failed.prefix(5))")
    }

    @Test func TestNegativeDegrees() throws {
        let cases: [(String, Double, String)] = [
            ("measure-unit/temperature-celsius unit-width-short", 0, "0°C"), ("measure-unit/temperature-celsius unit-width-short usage/default", 0, "32°F"),
            ("measure-unit/temperature-celsius unit-width-short usage/weather", 0, "32°F"), ("measure-unit/temperature-celsius unit-width-short", -1, "-1°C"),
            ("measure-unit/temperature-celsius unit-width-short usage/default", -1, "30°F"), ("measure-unit/temperature-celsius unit-width-short usage/weather", -1, "30°F"),
        ]
        for (skeleton, value, expected) in cases {
            #expect(try #require(numberFormatter(skeleton: skeleton, locale: "en-US")).format(value) == expected, "\(skeleton) \(value)")
        }
    }
}

/// unumberrangeformattertst.c and currtest.c, the formats.
@Suite struct NumberRangeAndCurrencyCTests {
    /// TestExampleCode and TestFormattedValue (the text; not the field positions).
    @Test func TestExampleCode() throws {
        let money = try #require(numberFormatter(skeleton: "currency/USD precision-integer", locale: "en-US"))
        #expect(money.formatRange(3, 5, collapse: .auto, identityFallback: .approximately) == "$3 – $5")
        let compact = try #require(numberFormatter(skeleton: "K", locale: "en-US"))
        #expect(compact.formatRange(decimal: "5.5e4", decimal: "1.5e5", collapse: .auto, identityFallback: .approximately) == "55K – 150K")
    }

    /// currtest.c TestFractionDigitOverride: the forint has no fraction digits; UNUM_FRACTION_DIGITS sets the fewest and the most.
    @Test func TestFractionDigitOverride() throws {
        var model = DecimalFormatModel(style: 3, "hu-HU")
        #expect(model.format(123.456) == "123\u{A0}Ft")
        for (digits, expected) in [(2, "123,46\u{A0}Ft"), (3, "123,456\u{A0}Ft")] {
            model.properties.minimumFractionDigits = digits
            model.properties.maximumFractionDigits = digits
            #expect(model.format(123.456) == expected, "\(digits)")
        }
    }
}

/// tufmtts.cpp, TimeUnitFormat: a time as a unit of measure, the full and the abbreviated style (unit-width-full-name
/// and unit-width-short).
@Suite struct TimeUnitFormatTests {
    /// el-GR and el: 1 and 7 seconds, minutes, hours, days, months, years, in both styles (the short day is the full one).
    @Test func testGreekWithFallback() throws {
        let cases: [(Double, String, String)] = [
            (1, "measure-unit/duration-second unit-width-full-name", "1 δευτερόλεπτο"),
            (1, "measure-unit/duration-minute unit-width-full-name", "1 λεπτό"),
            (1, "measure-unit/duration-hour unit-width-full-name", "1 ώρα"),
            (1, "measure-unit/duration-day unit-width-full-name", "1 ημέρα"),
            (1, "measure-unit/duration-month unit-width-full-name", "1 μήνας"),
            (1, "measure-unit/duration-year unit-width-full-name", "1 έτος"),
            (1, "measure-unit/duration-second unit-width-short", "1 δευτ."),
            (1, "measure-unit/duration-minute unit-width-short", "1 λ."),
            (1, "measure-unit/duration-hour unit-width-short", "1 ώ."),
            (1, "measure-unit/duration-day unit-width-short", "1 ημέρα"),
            (1, "measure-unit/duration-month unit-width-short", "1 μήν."),
            (1, "measure-unit/duration-year unit-width-short", "1 έτ."),
            (7, "measure-unit/duration-second unit-width-full-name", "7 δευτερόλεπτα"),
            (7, "measure-unit/duration-minute unit-width-full-name", "7 λεπτά"),
            (7, "measure-unit/duration-hour unit-width-full-name", "7 ώρες"),
            (7, "measure-unit/duration-day unit-width-full-name", "7 ημέρες"),
            (7, "measure-unit/duration-month unit-width-full-name", "7 μήνες"),
            (7, "measure-unit/duration-year unit-width-full-name", "7 έτη"),
            (7, "measure-unit/duration-second unit-width-short", "7 δευτ."),
            (7, "measure-unit/duration-minute unit-width-short", "7 λ."),
            (7, "measure-unit/duration-hour unit-width-short", "7 ώ."),
            (7, "measure-unit/duration-day unit-width-short", "7 ημέρες"),
            (7, "measure-unit/duration-month unit-width-short", "7 μήν."),
            (7, "measure-unit/duration-year unit-width-short", "7 έτ."),
        ]
        for locale in ["el-GR", "el"] {
            for (value, skeleton, expected) in cases {
                #expect(try #require(numberFormatter(skeleton: skeleton, locale: locale)).format(value) == expected, "\(locale) \(skeleton) \(value)")
            }
        }
    }

    /// The plural form of the number as it is written: 0, 1 and 2 fraction digits, rounded down.
    @Test func test10219Plurals() throws {
        let precisions = ["precision-integer", ".0", ".00"]
        for (value, expected) in [(1.588, ["1 minute", "1.5 minutes", "1.58 minutes"]), (1.011, ["1 minute", "1.0 minutes", "1.01 minutes"])] {
            for (precision, text) in zip(precisions, expected) {
                let skeleton = "measure-unit/duration-minute unit-width-full-name \(precision) rounding-mode-down"
                #expect(try #require(numberFormatter(skeleton: skeleton, locale: "en-US")).format(value) == text, "\(value) \(precision)")
            }
        }
    }

    /// en-GB has no short pattern for an hour of its own: the one of en ("1 hr").
    @Test func TestBritishShortHourFallback() throws {
        #expect(try #require(numberFormatter(skeleton: "measure-unit/duration-hour unit-width-short", locale: "en-GB")).format(1) == "1 hr")
    }
}

/// plurults.cpp: the tests that select with the rules of a locale. The rules that the tests make from a text of their
/// own (`PluralRules::createRules` with keywords such as "a" or "s", and "within", "mod", "is") have no counterpart in
/// the library, which reads only the rules of its data.
@Suite struct PluralRulesTests {
    @Test func testOrdinal() {
        #expect(full.pluralRules.rules(.ordinal, inLocaleIdentifier: "en").category(for: 2.0) == .two)
    }

    /// The plural form of a double, and of the same number formatted with 2 fraction digits (the zeros count).
    @Test func testSelectTrailingZeros() {
        let cases: [(String, PluralCategory, PluralCategory, Double)] = [
            ("bs", .few, .other, 5.2), ("si", .one, .one, 0.0), ("si", .one, .one, 1.0), ("si", .one, .other, 0.1),
            ("si", .one, .one, 0.01), ("hsb", .few, .few, 1.03), ("hsb", .few, .other, 1.3),
        ]
        for (locale, plain, formatted, value) in cases {
            #expect(full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47(locale)).category(for: value) == plain, "\(locale) \(value)")
            // PluralRules::select(FormattedNumber): the rules of the locale on the number as the formatter rounds it.
            var options = NumberOptions()
            options.precision = .fraction(min: 2, max: 2)
            var quantity = DecimalQuantity(value)
            full.numberFormat.resolve(options, locale).round(&quantity)
            #expect(full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47(locale)).rules.category(quantity.pluralOperands()) == formatted, "\(locale) \(value)")
        }
    }

    /// Keywords and a region in the identifier do not change the rules of the language.
    @Test func testLocaleExtension() {
        #expect(full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47("pt@calendar=gregorian")).category(for: 1) == .one)
        for identifiers in [["ar", "ar_SA", "ar_SA@calendar=gregorian"], ["ru", "ru_UA", "ru-u-cu-RUB"], ["fr", "fr_CH", "fr@ms=uksystem"]] {
            for value in 0...12 {
                let found = identifiers.map { full.pluralRules.rules(inLocaleIdentifier: LocaleForm.bcp47($0)).category(for: value) }
                #expect(Set(found).count == 1, "\(identifiers) \(value)")
            }
        }
    }
}

/// numbertest_api.cpp: the unit tests that are not calls of its helpers (audit of 2026-11-19). The formatter of each
/// case is made from a skeleton with the same settings.
@Suite struct NumberFormatterApiUnitTests {
    func format(_ skeleton: String, _ value: Double, _ locale: String) -> String? {
        numberFormatter(skeleton: skeleton, locale: LocaleForm.bcp47(locale))?.format(value)
    }

    @Test func formatUnitsAliases() {
        let cases: [(String, String)] = [
            ("permillion", "2 parts per million"), ("part-per-million", "2 parts per million"),
            ("portion-per-million", "2 parts per million"), ("portion-per-1e6", "2 parts per million"),
            ("part-per-1e6", "2 parts per million"), ("portion-per-1e9", "2 parts per billion"),
            ("part-per-1e9", "2 parts per billion"), ("pound-foot", "2 pound-force-feet"),
            ("pound-force-foot", "2 pound-force-feet"), ("pound-force", "2 pounds of force"),
            ("pound-per-square-inch", "2 pounds-force per square inch"),
            ("pound-force-per-square-inch", "2 pounds-force per square inch"),
            ("millimeter-of-mercury", "2 millimeters of mercury"), ("millimeter-ofhg", "2 millimeters of mercury"),
            ("inch-hg", "2 inches of mercury"), ("inch-ofhg", "2 inches of mercury"),
            ("liter-per-100kilometers", "2 liters per 100 kilometers"), ("liter-per-100-kilometer", "2 liters per 100 kilometers"),
            ("meter-per-second-squared", "2 meters per second squared"), ("meter-per-square-second", "2 meters per second squared"),
            ("metric-ton", "2 metric tons"), ("tonne", "2 metric tons"),
            ("milligram-per-deciliter", "2 milligrams per deciliter"),
            ("milligram-ofglucose-per-deciliter", "2 milligrams per deciliter"),
            ("meter-permillion", "2 meter-parts per 1000000"), ("permillion-meter", "2 parts per 1000000-meter"),
            ("tonne-per-second", "2 metric tons per second"),
        ]
        for (unit, expected) in cases {
            #expect(format("unit/\(unit) unit-width-full-name", 2, "en") == expected, "\(unit)")
        }
        // Identifiers that are not units.
        for unit in ["part-per-1e6-per-100", "permillion-per-100"] {
            #expect(numberFormatter(skeleton: "unit/\(unit)", locale: "en") == nil, "\(unit)")
        }
    }

    @Test func formatArbitraryConstant() {
        let cases: [(String, Double, String, String, String)] = [
            ("meter-per-kelvin-second", 2, "unit-width-full-name", "en", "2 meters per second-kelvin"),
            ("meter-per-100-kelvin-second", 3, "unit-width-full-name", "en", "3 meters per 100-second-kelvin"),
            ("meter-per-1000", 1, "unit-width-full-name", "en", "1 meter per 1000"),
            ("meter-per-1000-second", 1, "unit-width-full-name", "en", "1 meter per 1000-second"),
            ("meter-per-1000-second-kelvin", 1, "unit-width-full-name", "en", "1 meter per 1000-second-kelvin"),
            ("meter-per-1-second-kelvin-per-kilogram", 1, "unit-width-full-name", "en", "1 meter per 1-kilogram-second-kelvin"),
            ("meter-second-per-kilogram-kelvin", 1, "unit-width-full-name", "en", "1 meter-second per kilogram-kelvin"),
            ("meter-second-per-1000-kilogram-kelvin", 1, "unit-width-full-name", "en", "1 meter-second per 1000-kilogram-kelvin"),
            ("meter-second-per-1000-kilogram-kelvin", 1, "unit-width-short", "en", "1 m\u{22C5}sec/1000\u{22C5}kg\u{22C5}K"),
            ("meter-second-per-1000-kilogram-kelvin", 1, "unit-width-full-name", "de", "1 Meter\u{22C5}Sekunde pro 1000\u{22C5}Kilogramm\u{22C5}Kelvin"),
            ("meter-second-per-1000-kilogram-kelvin", 1, "unit-width-short", "de", "1 m\u{22C5}Sek./1000\u{22C5}kg\u{22C5}K"),
        ]
        for (unit, value, width, locale, expected) in cases {
            #expect(format("unit/\(unit) \(width)", value, locale) == expected, "\(unit) \(width) \(locale)")
        }
    }

    @Test func TestPortionFormat() {
        let cases: [(String, String, Double, String)] = [
            ("part-per-1e9", "en-US", 1, "1 part per billion"), ("part-per-1e9", "en-US", 2, "2 parts per billion"),
            ("part-per-1e9", "en-US", 1_000_000, "1,000,000 parts per billion"),
            ("part-per-1e9", "de-DE", 1_000_000, "1.000.000 Milliardstel"),
            ("part-per-1e1", "en-US", 1, "1 part per 10"), ("part-per-1e2", "en-US", 1, "1 part per 100"),
            ("part-per-1e3", "en-US", 1, "1 part per 1000"), ("part-per-1e4", "en-US", 1, "1 part per 10000"),
            ("part-per-1e5", "en-US", 1, "1 part per 100000"), ("part-per-1e6", "en-US", 1, "1 part per million"),
            ("part-per-1e7", "en-US", 1, "1 part per 10000000"), ("part-per-1e8", "en-US", 1, "1 part per 100000000"),
        ]
        for (unit, locale, value, expected) in cases {
            #expect(format("unit/\(unit) unit-width-full-name", value, locale) == expected, "\(unit) \(locale) \(value)")
        }
    }

    @Test func unitLocaleTags() {
        let cases: [(String, String, Double, String?, String)] = [
            ("en-US", "celsius", 0, nil, "0 degrees Celsius"),
            ("en-US", "celsius", 0, "default", "32 degrees Fahrenheit"),
            ("en-US-u-mu-celsius", "fahrenheit", 0, nil, "0 degrees Fahrenheit"),
            ("en-US-u-mu-celsius", "fahrenheit", 0, "default", "-18 degrees Celsius"),
            ("en-US-u-mu-calsius", "fahrenheit", 0, "default", "0 degrees Fahrenheit"),
            ("en-US-u-mu-meter", "foot", 0, "default", "0 inches"),
            ("en-US-u-ms-metric", "fahrenheit", 0, nil, "0 degrees Fahrenheit"),
            ("en-US-u-ms-metric", "fahrenheit", 0, "default", "-18 degrees Celsius"),
            ("en-US-u-ms-Matric", "fahrenheit", 0, "default", "0 degrees Fahrenheit"),
            ("en-US-u-rg-gbzzzz", "fahrenheit", 0, nil, "0 degrees Fahrenheit"),
            ("en-US-u-rg-gbzzzz", "fahrenheit", 0, "default", "-18 degrees Celsius"),
            ("en-US-u-mu-fahrenheit", "celsius", 0, nil, "0 degrees Celsius"),
            ("en-US-u-mu-fahrenheit", "celsius", 0, "default", "32 degrees Fahrenheit"),
            ("en-US-u-rg-gboxf", "fahrenheit", 0, "default", "-18 degrees Celsius"),
            ("en-US-u-mu-celsius-ms-ussystem-rg-uszzzz", "celsius", 0, "default", "0 degrees Celsius"),
            ("en-US-u-ms-metric-rg-uszzzz", "foot", 1, "default", "30 centimeters"),
            ("en", "celsius", 1, "default", "34 degrees Fahrenheit"),
            ("de", "celsius", 1, "default", "1 Grad Celsius"),
            ("ar", "celsius", 1, "default", "1 \u{062F}\u{0631}\u{062C}\u{0629} \u{0645}\u{0626}\u{0648}\u{064A}\u{0629}"),
        ]
        for (locale, unit, value, usage, expected) in cases {
            let skeleton = "unit/\(unit) unit-width-full-name" + (usage.map { " usage/\($0)" } ?? "")
            #expect(format(skeleton, value, locale) == expected, "\(locale) \(unit) \(usage ?? "")")
        }
    }

    @Test func testIssue22378() {
        let cases: [(String, String)] = [
            ("en-US", "73\u{00B0}F"), ("en-US-u-mu-fahrenhe", "73\u{00B0}F"), ("en-US-u-mu-celsius", "23\u{00B0}C"),
            ("en-US-u-mu-badvalue", "73\u{00B0}F"), ("en_US@mu=fahrenhe", "73\u{00B0}F"), ("en_US@mu=fahrenheit", "73\u{00B0}F"),
            ("en_US@mu=celsius", "23\u{00B0}C"), ("en_US@mu=badvalue", "73\u{00B0}F"),
            ("fr-FR", "23\u{202F}\u{00B0}C"), ("fr-FR-u-mu-fahrenhe", "73\u{202F}\u{00B0}F"),
            ("fr-FR-u-mu-celsius", "23\u{202F}\u{00B0}C"), ("fr-FR-u-mu-badvalue", "23\u{202F}\u{00B0}C"),
            ("fr_FR@mu=fahrenhe", "73\u{202F}\u{00B0}F"), ("fr_FR@mu=fahrenheit", "73\u{202F}\u{00B0}F"),
            ("fr_FR@mu=celsius", "23\u{202F}\u{00B0}C"), ("fr_FR@mu=badvalue", "23\u{202F}\u{00B0}C"),
        ]
        for (locale, expected) in cases {
            #expect(format("unit/celsius usage/weather", 23, locale) == expected, "\(locale)")
        }
    }

    @Test func unitNotConvertible() {
        // Mixed units of different kinds: an error; of the same kind: a text.
        #expect(numberFormatter(skeleton: "unit/meter-and-liter", locale: "en-US") == nil)
        #expect(numberFormatter(skeleton: "unit/month-and-week", locale: "en-US") == nil)
        #expect(format("unit/week-and-day", 1234, "en-US") != nil)
    }

    @Test func unitUsageErrorCodes() {
        // ICU4C: a syntax error of the skeleton. icu4s reads the skeleton without the units of the data, so the
        // error comes when the formatter is made: there is no unit of that name.
        #expect(numberFormatter(skeleton: "unit/foobar", locale: "en-GB") == nil)
        // A usage that does not exist: no error until a number is formatted, then an error with no unit;
        // with a unit the usage "default" applies.
        #expect(NumberOptions(skeleton: "usage/foobar") != nil)
        #expect(numberFormatter(skeleton: "usage/foobar", locale: "en-GB") == nil)
        #expect(format("usage/foobar unit/meter", 1, "en-GB") != nil)
    }
}

/// numbertest_range.cpp and numbertest_skeletons.cpp: numbers too large to write (audit of 2026-11-19). ICU4C gives
/// U_ILLEGAL_ARGUMENT_ERROR for a number with more than 999,999 digits before or after the decimal separator; the
/// library gives no text.
@Suite struct NumberTooLargeTests {
    @Test func test23539_LargeRangeError() throws {
        let formatter = try #require(numberFormatter(skeleton: "currency/EUR unit-width-iso-code precision-integer", locale: "bn-u-nu-mathsanb"))
        #expect(formatter.formatRange(decimal: "-1", decimal: "1e220000000") == nil)
        #expect(formatter.formatRange(decimal: "-1e220000000", decimal: "1") == nil)
        #expect(formatter.formatRange(decimal: "-1e220000000", decimal: "1e220000000") == nil)
        #expect(formatter.formatRange(decimal: "1e220000000", decimal: "1e220000000") == nil)
        #expect(formatter.formatRange(decimal: "-1", decimal: "1") != nil)
    }

    @Test func testIssue23144() throws {
        // The skeleton is valid; the number cannot be written.
        let formatter = try #require(numberFormatter(skeleton: "scale/1e200000000", locale: "en"))
        #expect(formatter.format(1.0) == "")
    }
}

// The number format tests of ICU4C. Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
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

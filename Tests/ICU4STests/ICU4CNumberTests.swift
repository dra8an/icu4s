// The number format tests of ICU4C. Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
import ICU4STestSupport

/// The formatter of the library for a number skeleton of ICU. nil: the library does not take the skeleton,
/// or its formatter says that it cannot do a part of it (a unit of measure, a percentage as a unit).
func numberFormatter(skeleton: String, locale: String) -> ICUNumberFormatter? {
    guard let options = ICUNumberOptions(skeleton: skeleton) else { return nil }
    var isCompact = false
    if case .compact = options.notation { isCompact = true }
    let formatter: ICUNumberFormatter
    if case .currency = options.unit {
        formatter = isCompact ? full.compactCurrencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
            : full.currencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
    } else {
        formatter = isCompact ? full.compactNumberFormat.formatter(options, inLocaleIdentifier: locale) : full.numberFormat.formatter(options, inLocaleIdentifier: locale)
    }
    return formatter.missing.isEmpty ? formatter : nil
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
        // The skeletons that the library does not do yet: with a unit of measure, or a percentage that ICU4C writes
        // as a unit (with compact notation, or with the full name).
        #expect(notDone.allSatisfy { $0.contains("measure-unit") || ($0.contains("percent") && ($0.contains("compact") || $0.contains("full-name"))) }, "\(notDone.sorted().prefix(5))")
        // 528 of the 650 skeletons, each with 9 texts.
        #expect(done == 4752 && notDone.count == 122, "\(done) texts compared, \(notDone.count) skeletons not done")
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
    /// Not done: 28 cases with a percentage in compact notation or with a unit of measure.
    @Test func unitPercent() { check("unitPercent", done: 20, notDone: 28) }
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
    /// The formatting part of the tests of field positions. Not done: 4 cases with a unit of measure.
    @Test func fieldPositionCases() { check("fieldPositionCoverage", done: 3, notDone: 4); check("fieldPositionLogic", done: 1) }
    /// The tests of units of measure, and the 2 cases of "locale" (they have a unit): not done yet.
    @Test func unitTests() {
        var done = 0, notDone = 0
        for test in ["unitMeasure", "unitCompoundMeasure", "unitArbitraryMeasureUnits", "unitUsage", "unitUsageSkeletons", "locale"] {
            let result = ICU4CNumberFormatterApiTests.results[test] ?? Result()
            #expect(result.wrong == [], "\(test)")
            done += result.done
            notDone += result.notDone
        }
        // One of their cases has no unit.
        #expect(done == 1 && notDone == 224)
    }
}

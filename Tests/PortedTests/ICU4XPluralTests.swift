// ICU4X's plural fixtures (components/plurals/tests/fixtures: operands.json, rules.json and categories.json, ICU4X at
// d39c574): the operands of numbers in decimal notation, rules on operands, and the categories of locales. The cases are in Tests/Golden/icu4x-plurals.tsv
// (Verification/icu4x_plural_cases.py).

import Testing
@testable import Core
@testable import Plurals
import TestSupport

/// Where icu4s's operands are not ICU4X's: the number, and i v w f t e as icu4s has them, with the reason.
private let operandDifferences: [String: [String]] = [
    // "e" in a decimal text is the exponent of scientific notation here, as DecimalNumber and ICU4C's formatDecimal read
    // it (2e3 is 2000); ICU4X reads it as the compact exponent of CLDR's samples (i = 2, c = 3).
    "2e3": ["2000", "0", "0", "0", "0", "0"],
    "2.0e12": ["2000000000000", "0", "0", "0", "0", "0"],
    // The integer digits beyond 18: the last 18 count, as ICU4C's DecimalQuantity::toLong(true); ICU4X keeps 19.
    "98765430100000000000": ["765430100000000000", "0", "0", "0", "0", ""],
    // Twenty digits after the decimal point: all count, as in ICU4C (checked: v = 20 and t = 987654301 hold there, f =
    // 98765430 does not); ICU4X keeps 18.
    "0.00000000009876543010": ["0", "20", "19", "9876543010", "987654301", ""],
]

@Suite struct ICU4XPluralTests {
    private var cases: [[String]] { golden("icu4x-plurals.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) } }

    @Test func operands() throws {
        var wrong: [String] = []
        for f in cases where f[0] == "operands" {
            let operands = try #require(PluralOperands(decimal: f[1]), "\(f[1])")
            let made = [String(operands.i), String(operands.v), String(operands.w), String(operands.f), String(operands.t), f[7].isEmpty ? "" : String(operands.e)]
            let expected = operandDifferences[f[1]] ?? Array(f[2...7])
            if made != expected { wrong.append("\(f[1]): \(made.joined(separator: " ")) | expected \(expected.joined(separator: " "))") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }

    @Test func rules() throws {
        var wrong: [String] = []
        for f in cases where f[0] == "rule" {
            // The rule as the rule of "one": it applies when the category is "one". A rule that the reader cannot read
            // never applies (ICU4X names the parse error).
            // Not run: a rule of samples alone (" @integer 1, 2, …"), which holds for every number in ICU4X and ICU4C.
            // The library reads rules only from CLDR's data, which has none such but "other"; reading them would cost
            // 800 bytes in every app with plural rules (measured 2026-11-25, numbers-5d8dd91-changed.txt).
            if f[1].trimmingPrefix(" ").hasPrefix("@") { continue }
            let rules = CompiledPluralRules("one:" + f[1])
            var operands: PluralOperands
            if f[2].contains("=") || f[2].isEmpty {
                operands = PluralOperands(0)
                var values: [String: UInt64] = [:]
                for pair in f[2].split(separator: ",") {
                    let kv = pair.split(separator: "=")
                    values[String(kv[0])] = UInt64(kv[1])!
                }
                operands.i = values["i"] ?? 0
                operands.v = Int(values["v"] ?? 0)
                operands.w = Int(values["w"] ?? 0)
                operands.f = values["f"] ?? 0
                operands.t = values["t"] ?? 0
                operands.n = Double(operands.i)
            } else {
                operands = try #require(PluralOperands(decimal: f[2]))
            }
            let applies = rules.category(operands) == .one
            let expected = f[3] == "true"
            if applies != expected { wrong.append("\(f[1]) with \(f[2]): \(applies) | ICU4X \(f[3])") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }

    /// The categories of a locale's cardinal and ordinal rules, in CLDR's order with "other" last.
    @Test func categories() {
        var count = 0
        for f in cases where f[0] == "categories" {
            let rules = full.pluralRules.rules(f[2] == "ordinal" ? .ordinal : .cardinal, inLocaleIdentifier: f[1])
            #expect(rules.categories.map(\.rawValue).joined(separator: " ") == f[3], "\(f[1]) \(f[2])")
            count += 1
        }
        #expect(count == 8)
    }
}

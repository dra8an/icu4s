// The rule-based number engine (RuleNumbers) on rules written for the test. The comparison with ICU4C is in
// RuleNumbersTests (NumberTests.swift) and Scripts/verify-icu4c.sh numbers.

import Testing
@testable import RuleNumbers

@Suite struct RuleNumbersEngineTests {
    /// A rule set with a radix ("10000/1000"), the rule before (">>>"), a fraction digit by digit with spaces (ethi).
    @Test func features() throws {
        let rules = try #require(RuleNumbers("%t:-x: −>>;x.x: <<,>>;0: z;1: a;2: b;10: x[>>];20: <<x[>>];100: c[>>>];200: <<c[>>];10000/1000: <<k[>>];"))
        #expect(rules.format(Int64(0)) == "z" && rules.format(Int64(12)) == "xb" && rules.format(Int64(21)) == "bxa")
        // A negative number; a fraction (digit by digit, a space between digits); the radix 1000 of "10000/1000".
        #expect(rules.format(Int64(-1)) == "−a" && rules.format(1.2) == "a,b" && rules.format(2.12) == "b,a b")
        #expect(rules.format(Int64(100)) == "c" && rules.format(Int64(10000)) == "xk" && rules.format(Int64(10001)) == "xka")
    }

    /// The digits of a whole Double for a decimal fallback: above 2^53 the shortest digits that give it back, as ICU4C's
    /// DecimalFormat (found 2026-11-25 by the rule number monkey: armn's fallback beyond its range).
    @Test func wholeDigitsOfLargeDoubles() {
        #expect(scaled(147_453_316_292_712_823, fraction: 0) == "147453316292712830")
        #expect(scaled(9_007_199_254_740_991, fraction: 0) == "9007199254740991")
        #expect(scaled(1e20, fraction: 0) == "100000000000000000000")
    }

    /// Rounding to the pattern's fraction digits, half to even on the decimal digits, as ICU4C (the rule number monkey,
    /// another seed, 2026-11-25).
    @Test func roundingOnDecimalDigits() {
        #expect(scaled(65538.275, fraction: 2) == "6553828")
        #expect(scaled(39.005, fraction: 2) == "3900")
        #expect(scaled(0.5, fraction: 0) == "0" && scaled(1.5, fraction: 0) == "2")
        #expect(scaled(9.995, fraction: 2) == "1000" && scaled(0.004, fraction: 2) == "0")
        #expect(scaled(-2.25, fraction: 1) == "22" && scaled(1e-7, fraction: 2) == "0")
    }
}

/// The digits of `RuleNumbers.scaledDigits` as a text.
private func scaled(_ number: Double, fraction: Int) -> String {
    String(decoding: RuleNumbers.scaledDigits(number, fraction: fraction), as: UTF8.self)
}

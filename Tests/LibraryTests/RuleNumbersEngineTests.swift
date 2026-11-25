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
        #expect(RuleNumbers.wholeDigits(147_453_316_292_712_823) == "147453316292712830")
        #expect(RuleNumbers.wholeDigits(9_007_199_254_740_991) == "9007199254740991")
        #expect(RuleNumbers.wholeDigits(1e20) == "100000000000000000000")
    }
}

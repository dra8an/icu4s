// The rule-based number engine (ICU4SRuleNumbers) on rules written for the test. The comparison with ICU4C is in
// RuleNumbersTests (ICU4CNumberTests.swift) and Scripts/verify-icu4c.sh numbers.

import Testing
@testable import ICU4SRuleNumbers

@Suite struct RuleNumbersEngineTests {
    /// A rule set with a radix ("10000/1000"), the rule before (">>>"), a fraction digit by digit with spaces (ethi).
    @Test func features() throws {
        let rules = try #require(RuleNumbers("%t:-x: −>>;x.x: <<,>>;0: z;1: a;2: b;10: x[>>];20: <<x[>>];100: c[>>>];200: <<c[>>];10000/1000: <<k[>>];"))
        #expect(rules.format(Int64(0)) == "z" && rules.format(Int64(12)) == "xb" && rules.format(Int64(21)) == "bxa")
        // A negative number; a fraction (digit by digit, a space between digits); the radix 1000 of "10000/1000".
        #expect(rules.format(Int64(-1)) == "−a" && rules.format(1.2) == "a,b" && rules.format(2.12) == "b,a b")
        #expect(rules.format(Int64(100)) == "c" && rules.format(Int64(10000)) == "xk" && rules.format(Int64(10001)) == "xka")
    }
}

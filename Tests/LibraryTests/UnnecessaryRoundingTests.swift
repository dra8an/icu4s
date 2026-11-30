// Rounding a DecimalNumber with .unnecessary (the code review of 2026-11-29): a number that would have to be rounded
// stays as it is and the call returns false; it was cut and kept a hidden mark, after which no formatter wrote it.

import Testing
import Numbers
@_spi(DataHooks) import RuleNumbers
import TestSupport

@Suite struct UnnecessaryRoundingTests {
    @Test func staysAndFormats() throws {
        let formatter = full.numberFormat.decimalFormatter(inLocaleIdentifier: "en")
        var number = try #require(DecimalNumber("1.25"))
        #expect(number.round(at: -1, mode: .unnecessary) == false)
        #expect(number.description == "1.25")
        #expect(formatter.format(number) == "1.25")
        #expect(formatter.format(number.rounded(at: -1, mode: .halfEven)) == "1.2")
        let same = try #require(DecimalNumber("1.25")).rounded(at: -1, mode: .unnecessary)
        #expect(same == DecimalNumber("1.25")! && formatter.format(same) == "1.25")
        // No rounding needed: the number shows the zeros to the position, as with the other modes.
        var exact = try #require(DecimalNumber("1.5"))
        #expect(exact.round(at: -3, mode: .unnecessary) && exact.description == "1.500")
        #expect(formatter.format(exact) == "1.500")
    }

    /// The hook of the rule numbers: a text that does not fit gives an empty text, never its first bytes without a 0.
    @Test func hookBuffer() throws {
        // The rules of RuleNumbersEngineTests: -1 is "−a", 4 bytes, which do not fit 3 with their 0.
        let rules = "%t:-x: −>>;x.x: <<,>>;0: z;1: a;2: b;10: x[>>];20: <<x[>>];100: c[>>>];200: <<c[>>];10000/1000: <<k[>>];"
        var small = [CChar](repeating: 0x41, count: 3)
        let length = rules.withCString { r in ".\t,\t-".withCString { s in icu4sRuleNumbersFormat(r, s, -1, &small, 3) } }
        #expect(length == 4 && small[0] == 0)
        var large = [CChar](repeating: 0x41, count: 32)
        let again = rules.withCString { r in ".\t,\t-".withCString { s in icu4sRuleNumbersFormat(r, s, -1, &large, 32) } }
        try #require(again == 4)
        #expect(large[4] == 0 && String(cString: large) == "−a")
    }
}

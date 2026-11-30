// The equality of sets with strings that differ only by normalization (the code review of 2026-11-29): ICU4C's
// UnicodeSet::operator== compares the strings by code units, so "[{aé}]" and "[{aá}]" are not equal.

import Testing
import UnicodeSets
import TestSupport

@Suite struct UnicodeSetEqualityTests {
    @Test func stringsByScalars() throws {
        let decomposed = try UnicodeSet(pattern: "[{ae\u{301}}]", properties: full.propertySource)
        let composed = try UnicodeSet(pattern: "[{a\u{E1}}]", properties: full.propertySource)
        #expect(decomposed != composed)
        #expect(Set([decomposed, composed]).count == 2)
        #expect(composed.isStrictSubset(of: try UnicodeSet(pattern: "[{a\u{E1}}{ae\u{301}}]", properties: full.propertySource)))
        // The same sets are equal and hash alike.
        let again = try UnicodeSet(pattern: "[{ae\u{301}}]", properties: full.propertySource)
        #expect(decomposed == again && decomposed.hashValue == again.hashValue)
    }
}

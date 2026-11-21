// Tests of the module UnicodeSets (decision 133), after ICU4C's usettest.cpp (TestAddRemove, TestStrings,
// TestCategories, TestEscapePattern in part). Patterns are compared with ICU4C's UnicodeSet in full by
// Scripts/verify-icu4c.sh unicodeset (every property and value, and Verification/unicodeset-patterns.txt).

import Testing
import Core
import UnicodeProperties
import UnicodeSets
import DataKit
import TestSupport

private let source = PropertySource(Registry.propertyKinds.map { row in
    let (table, locales) = full.table(row.kind)
    return (row.property, row.code, row.kind, row.type, table, locales)
})

private func set(_ pattern: String) -> UnicodeSet { try! UnicodeSet(pattern: pattern, properties: source) }

@Suite struct UnicodeSetTest {
    @Test func TestAddRemove() {
        var s = UnicodeSet()
        s.insert(0x61...0x7A)
        #expect(s.pattern == "[a-z]")
        s.remove(0x6D...0x70)
        #expect(s.pattern == "[a-lq-z]")
        s.complement()
        #expect(s.pattern == "[^a-lq-z]")
        s.complement()
        s.insert(0x6D...0x6D)
        #expect(s.pattern == "[a-mq-z]" && s.count == 23)
        #expect(s.union(UnicodeSet(0x6E...0x70)).pattern == "[a-z]")
        #expect(s.intersection(UnicodeSet(0x6B...0x73)).pattern == "[k-mq-s]")
        #expect(s.symmetricDifference(UnicodeSet(0x6B...0x73)).pattern == "[a-jn-pt-z]")
    }

    @Test func TestStrings() {
        var s = set("[a{bc}{ab}]")
        #expect(s.multiCodePointStrings == ["ab", "bc"] && s.contains("ab") && !s.contains("abc") && s.contains("a"))
        s.insert("b")
        #expect(s.pattern == "[ab{ab}{bc}]")
        s.complement()
        #expect(s.multiCodePointStrings.count == 2)
        #expect(set("[^{ab}c]").multiCodePointStrings.isEmpty)
    }

    @Test func TestCategories() {
        let letters = set("[:Lu:]")
        #expect(letters.contains(0x41) && !letters.contains(0x61) && letters.contains(0x391))
        #expect(set("[[:L:]&[:Greek:]]").contains(0x3B1) && !set("[[:L:]&[:Greek:]]").contains(0x41))
        #expect(set("\\p{Assigned}").union(set("\\p{gc=Cn}")) == set("\\p{Any}"))
    }

    @Test func TestEscapePattern() {
        #expect(set("[\\u0000-\\u0020\\u007F]").pattern == "[\\u0000-\\ \\u007F]")
        #expect(set("[\\[\\]\\-\\^\\&]").pattern == "[\\&\\-\\[\\]\\^]")
        #expect(set("[\\uD83D\\uDE00]").pattern == "[😀]")
        #expect((try? UnicodeSet(pattern: "[z-a]", properties: source)) == nil)
    }
}

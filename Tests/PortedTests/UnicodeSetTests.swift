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

    /// Comparisons of sets (decision 152): TestAddRemove's containsAll and TestAPI's containsNone, containsSome.
    @Test func TestContainsAllNoneSome() {
        // TestAddRemove: [jackiemclean] with [hitoshinamekatajamesanderson] added contains all of the second.
        let set2 = set("[hitoshinamekatajamesanderson]")
        var all = set("[jackiemclean]").union(set2)
        #expect(all.isSuperset(of: set2) && set2.isSubset(of: all) && set2.isStrictSubset(of: all))
        var set3 = set("[a-c]")
        #expect(!all.isSuperset(of: set3))
        set3.remove(0x62...0x62)
        #expect(all.isSuperset(of: set3))
        all.formIntersection(set3)
        #expect(all.isSuperset(of: set3) && all == set3 && !all.isStrictSuperset(of: set3) && all.isSubset(of: set3))
        // TestAPI: [{ab}b-kmo-z] against [a-z] and [aln]; containsNone/containsSome(a, z) and (A, Z) as sets of ranges.
        let api = set("[{ab}b-kmo-z]")
        #expect(!api.isDisjoint(with: set("[a-z]")))
        #expect(api.isDisjoint(with: set("[aln]")))
        #expect(!api.isDisjoint(with: UnicodeSet(0x61...0x7A)) && api.isDisjoint(with: UnicodeSet(0x41...0x5A)))
        // Strings count: a common string makes sets not disjoint; a missing one makes a set not a superset.
        #expect(!api.isDisjoint(with: set("[{ab}]")) && api.isDisjoint(with: set("[{ac}]")))
        #expect(api.isSuperset(of: set("[{ab}c]")) && !api.isSuperset(of: set("[{ac}c]")))
        // The empty set: a subset of every set, disjoint with every set.
        #expect(UnicodeSet().isSubset(of: api) && UnicodeSet().isDisjoint(with: api) && UnicodeSet().isDisjoint(with: UnicodeSet()))
    }

    /// As TestExhaustive: sets as bits (5 code points, one outside the BMP, and 2 strings), every pair of 128 sets, the
    /// comparisons against the same on the bits.
    @Test func TestExhaustiveComparisons() {
        let points: [UInt32] = [0x61, 0x62, 0x7A, 0x3B1, 0x1F600]
        let strings = ["ab", "\u{05D0}\u{05B7}"]
        func bitsToSet(_ bits: Int) -> UnicodeSet {
            var s = UnicodeSet()
            for (i, c) in points.enumerated() where bits & (1 << i) != 0 { s.insert(c...c) }
            for (i, string) in strings.enumerated() where bits & (1 << (points.count + i)) != 0 { s.insert(string) }
            return s
        }
        var failures = 0
        for a in 0..<128 {
            let x = bitsToSet(a)
            for b in 0..<128 {
                let y = bitsToSet(b)
                let expected = [a & b == b, a & b == a, a & b == 0, a & b == a && a != b, a & b == b && a != b]
                let got = [x.isSuperset(of: y), x.isSubset(of: y), x.isDisjoint(with: y), x.isStrictSubset(of: y), x.isStrictSuperset(of: y)]
                if got != expected { failures += 1; if failures <= 5 { Issue.record("\(a), \(b): \(got) / \(expected)") } }
            }
        }
        #expect(failures == 0)
    }

    /// The place of an error is an index of the pattern (decision 152), also after characters outside the BMP.
    @Test func errorIndex() {
        let pattern = "[\u{1F600}a-]x"
        do {
            _ = try UnicodeSet(pattern: pattern, properties: source)
            Issue.record("no error")
        } catch let error as UnicodeSetPatternError {
            #expect(error.index == pattern.firstIndex(of: "x")!, "\(error.message) at \(pattern.unicodeScalars.distance(from: pattern.startIndex, to: error.index))")
        } catch {
            Issue.record("\(error)")
        }
        // A pattern that ends too early: the index is the end of the pattern.
        let open = "[a-z"
        do { _ = try UnicodeSet(pattern: open, properties: source); Issue.record("no error") }
        catch let error as UnicodeSetPatternError { #expect(error.index == open.endIndex, "\(error.message)") }
        catch { Issue.record("\(error)") }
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

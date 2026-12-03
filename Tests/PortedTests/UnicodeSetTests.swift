// Tests of the module UnicodeSets (decision 133), after ICU4C's usettest.cpp (TestAddRemove, TestStrings,
// TestCategories, TestEscapePattern in part). Patterns are compared with ICU4C's UnicodeSet in full by
// Scripts/verify-icu4c.sh unicodeset (every property and value, and Verification/unicodeset-patterns.txt).

import Testing
import Core
import UnicodeProperties
import UnicodeSets
import DataKit
import TestSupport
import UnicodePropertySource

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

    // Overnight T13: without the evaluator of UnicodePropertySource (an app that does not link it), a property query is an
    // error that says what to do, at the query; a pattern without one still works.
    @Test func aPropertyQueryWithoutTheEvaluator() throws {
        let pattern = "[a[:Lu:]]"
        do {
            _ = try UnicodeSet(pattern: pattern, evaluator: nil)
            Issue.record("no error")
        } catch let error as UnicodeSetPatternError {
            #expect(error.message.contains("UnicodePropertySource"), "\(error.message)")
            #expect(error.index == pattern.index(pattern.startIndex, offsetBy: 2), "\(error.message)")   // the query's "["
        }
        #expect(try UnicodeSet(pattern: "[a-c{xy}]", evaluator: nil) == UnicodeSet(pattern: "[a-c{xy}]", properties: source))
        // With the evaluator, the same as the public initializer with a property source.
        #expect(try UnicodeSet(pattern: pattern, evaluator: source) == UnicodeSet(pattern: pattern, properties: source))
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

    /// TestParseErrors (ICU4C 80, the parser of UTS #61; decision 162): every expression is an error. The ones with
    /// character names (\N{...}) are errors in ICU4C for their names; in icu4s character names are not built.
    @Test func TestParseErrors() {
        let expressions: [String] = [
            #"[\u]"#, #"[\x{}]"#,
            "[a-[b]]", "a-z", "[[a]&]", "[[a]&-[z]]", "[[a]--[z]]", "[{aa}-{zz}]", "[a&z]", "[{aa}&{zz}]", "[a^z]",
            "[a-{zz}]", "[[a]-{zz}]", "[[a]&{zz}]", "[{aa]", "[a-$]", "[!-$]", "[a-a]", "[z-a]", "[[a]-z]", "[[a]&z]", "[a-z",
            #"[{\N{LATIN CAPITAL LETTER Z}]"#, #"[{\Normandie}]"#, #"[{\Picardie}]"#, #"[{Provence-Al\pes-Côte d'Azur}]"#,
            #"\N{ latin small letter a }"#,
            "[ { Z e i c h e n k e t t e } Zeichenmenge ]", #"[ { \x5A e i c h e n k e t t e } \x5Aeichenmenge ]"#,
            "[ { Z e i c h e n k e t t e } [] Zeichenmenge ]", #"[ { \x5A e i c h e n k e t t e } [] \x5Aeichenmenge ]"#,
            "[\\xD\u{200E}F]", "[\\00\u{200E}7]", "[\\0\u{200E}07]", "[\\uDBFF\u{200E}\\uDFFF]", "[\\x{DBFF}\u{200E}\\U0000DFFF]",
            "[\u{200E}:Greek:]", #"[\x{DBFF}\x{DFFF}]"#, #"[\U0000DBFF\U0000DFFF]"#,
            "[:]", #"\p"#, "[:^]", #"\P"#, #"\N"#, #"[\p{Some_Property=\u}]"#, #"[:Some_Property=\u:]"#,
            #"\p{Some_Property=\N{SOME CHARACTER}}"#, #"[\N{}]"#, #"[ \N{FFFFFFFF:NOT A CODE POINT} ]"#,
            #"[ \N{0A:LATIN CAPITAL LETTER A} ]"#, #"[ \N{41:a:LATIN CAPITAL LETTER A} ]"#, #"[ \N{BED:BED} ]"#,
            #"\p{XID_Continue=}"#, #"\p{Uppercase_Letter=}"#, #"[: ^general category = punctuation :]"#,
            #"\P{Decomposition_Type≠compat}"#, "[:^Noncharacter_Code_Point≠No:]", #"[\N{BEL}]"#,
            #"[\N{CJK UNIFIED IDEOGRAPH -55B5}]"#, #"[\N{Tibetan mark BKA-SHOG-YIG-MGO}]"#, #"[\N{CJK UNIFIED IDEOGRAPH 55B5-}]"#,
        ]
        for expression in expressions {
            #expect(throws: UnicodeSetPatternError.self, "\(expression)") { try UnicodeSet(pattern: expression, properties: source) }
        }
    }

    /// The query operator ≠ (ICU4C 80; TestPropertySet's cases): the complement of the same query with =.
    @Test func notEqualQueries() throws {
        let nonchar = set("[:Noncharacter_Code_Point=No:]")
        #expect(set("[:Noncharacter_Code_Point≠No:]") == nonchar.complemented() && set(#"\p{Noncharacter_Code_Point≠No}"#) == nonchar.complemented())
        #expect(set(#"\p{dt≠can}"#) == set(#"\p{dt=can}"#).complemented() && set("[:dt≠can:]") == set("[:dt=can:]").complemented())
        // A numeric value with white space before it, as ICU4C's strtod reads it.
        #expect(set(#"\p{Canonical Combining Class = 11}"#) == set("[:ccc=11:]") && set("[:ccc=11:]").count == 1)
    }

    /// TestDeepPattern: 20,000 nested sets are an error, not a crash (ICU4C: at most 100 levels).
    @Test func TestDeepPattern() {
        let deep = String(repeating: "[a", count: 20_000) + String(repeating: "]", count: 20_000)
        #expect(throws: UnicodeSetPatternError.self) { try UnicodeSet(pattern: deep, properties: source) }
        // 101 levels (depths 0 to 100) are allowed, 102 are not.
        #expect((try? UnicodeSet(pattern: String(repeating: "[", count: 101) + String(repeating: "]", count: 101), properties: source)) != nil)
        #expect((try? UnicodeSet(pattern: String(repeating: "[", count: 102) + String(repeating: "]", count: 102), properties: source)) == nil)
    }

    /// TestIntOverflow and TestUnusedCcc: combining classes as numbers.
    @Test func TestUnusedCcc() {
        #expect((try? UnicodeSet(pattern: "[:ccc=2222222222222222222:]", properties: source)) == nil)
        #expect(set("[:ccc=2:]").isEmpty && set("[:ccc=255:]").isEmpty)
        for pattern in ["[:ccc=-1:]", "[:ccc=256:]", "[:ccc=1.1:]"] {
            #expect((try? UnicodeSet(pattern: pattern, properties: source)) == nil, "\(pattern)")
        }
    }
}

/// More tests of ICU4C's usettest.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
@Suite struct UnicodeSetTestMore {
    /// ICU4C's expectPairs: the ranges as pairs of first and last code points.
    private func pairs(_ s: UnicodeSet) -> [UInt32] { s.ranges.flatMap { [$0.lowerBound, $0.upperBound] } }

    @Test func TestPatterns() {
        func scalars(_ text: String) -> [UInt32] { text.unicodeScalars.map(\.value) }
        #expect(pairs(set("[[a-m]&[d-z]&[k-y]]")) == scalars("km"))
        #expect(pairs(set("[[a-z]-[m-y]-[d-r]]")) == scalars("aczz"))
        #expect(pairs(set("[a\\-z]")) == scalars("--aazz"))
        #expect(pairs(set("[-az]")) == scalars("--aazz"))
        #expect(pairs(set("[az-]")) == scalars("--aazz"))
        var last = set("[[[a-z]-[aeiou]i]]")
        #expect(pairs(last) == scalars("bdfnptvz"))
        // The complement (ICU4C's pairs end at U+FFFF, the end of its pairs of UTF-16 units; the set goes on to U+10FFFF).
        last.complement()
        #expect(pairs(last) == [0, 0x61, 0x65, 0x65, 0x6F, 0x6F, 0x75, 0x75, 0x7B, 0x10FFFF])
    }

    /// The pattern of a set with a string, with unprintable characters escaped: no crash.
    @Test func Testj2268() {
        var t = UnicodeSet()
        t.insert("abc")
        #expect(t.pattern == "[{abc}]")
    }

    @Test func TestSurrogate() throws {
        for pattern in ["[abc\\uD800\\uDC00]", "[abc\\U00010000]"] {
            let s = set(pattern)
            for c: UInt32 in [0x61, 0x62, 0x63, 0x10000] { #expect(s.contains(c), "\(pattern)") }
            // The surrogates of the pair, apart, are not in the set.
            #expect(!s.contains(0xD800) && !s.contains(0xDC00))
            #expect(s.count == 4)
            #expect(try UnicodeSet(pattern: s.pattern, properties: source) == s)
        }
    }

    /// Ends out of range are pinned to 0...U+10FFFF (with UInt32, a negative start cannot occur: only 0x110000 applies).
    @Test func TestInvalidCodePoint() {
        for (start, end, xstart, xend): (UInt32, UInt32, UInt32, UInt32) in [(0, 0x10FFFF, 0, 0x10FFFF), (8, 0x110000, 8, 0x10FFFF)] {
            #expect(UnicodeSet(start...end).ranges == [xstart...xend])
            var s = UnicodeSet()
            s.insert(start...start)
            s.insert(start...end)
            #expect(s.ranges == [xstart...xend])
            var retained = UnicodeSet(0...0x10FFFF)
            retained.formIntersection(UnicodeSet(start...end))
            #expect(retained.ranges == [xstart...xend])
            var removed = UnicodeSet(0...0x10FFFF)
            removed.remove(start...end)
            removed.complement()
            #expect(removed.ranges == [xstart...xend])
        }
        #expect(!UnicodeSet(0...0x10FFFF).contains(0x110000))
    }
    /// The empty string in a set (ICU-13702); icu4s has no remove of one string, span or iterator (their parts are left out).
    @Test func TestEmptyString() {
        var s = set("[{}]")
        #expect(s.contains("") && s.count == 1 && !s.isEmpty)
        s.removeAllStrings()
        #expect(!s.contains("") && s.count == 0 && s.isEmpty)
        s.insert("")
        #expect(s.contains(""))
        s.removeAllStrings()
        #expect(!s.contains(""))
        s.insert("")
        #expect(s.contains("") && s.multiCodePointStrings == [""])
    }

    /// [^...] and its equivalents are a code point complement, without strings (ICU-21524).
    @Test func TestPatternCodePointComplement() {
        let simple = set("[^abc{ch}]")
        #expect(simple.count == 0x110000 - 3 && simple.multiCodePointStrings.isEmpty && !simple.contains(0x61))
        for pattern in ["[:^Basic_Emoji:]", "[:Basic_Emoji=No:]"] {
            let notBasic = set(pattern)
            #expect(notBasic.count > 1000 && notBasic.multiCodePointStrings.isEmpty && !notBasic.contains(0x1F6B2), "\(pattern)")
        }
    }

    /// The pattern of sets with surrogate ranges parses back to the same set (ICU-11891).
    @Test func TestPatternWithSurrogates() throws {
        func roundTrip(_ s: UnicodeSet) throws {
            #expect(try UnicodeSet(pattern: s.pattern, properties: source) == s, "\(s.pattern)")
        }
        var surrogates = UnicodeSet()
        surrogates.insert(0xD000...0xD82F)   // a range that ends with a lead surrogate
        surrogates.insert(0xD83A...0xD83A)   // a lead surrogate
        surrogates.insert(0xDC00...0xDFFF)   // a range of trail surrogates
        try roundTrip(surrogates)
        surrogates.insert(0xDBFF...0xDBFF)
        surrogates.remove(0xDC01...0xDC03)
        surrogates.insert(0x10AFFE...0x10FFFF)
        try roundTrip(surrogates)
        surrogates.insert(0...0x6789)   // shorter as a complement
        try roundTrip(surrogates)
        try roundTrip(set("[\\uD83A \\uDC00-\\uDFFF]"))
    }
    @Test func TestToPattern() throws {
        func roundTrips(_ s: UnicodeSet) -> Bool { (try? UnicodeSet(pattern: s.pattern, properties: source)) == s }
        for pattern in ["[[:latin:]&[:greek:]]", "[[:latin:]-[:greek:]]", "[:nonspacing mark:]"] { #expect(roundTrips(set(pattern)), "\(pattern)") }
        // Syntax characters and white space (ICU4C: u_isalpha, u_isspace), alone and in ranges.
        var failed: [UInt32] = []
        for c: UInt32 in 0...0x10FFFF {
            guard let scalar = Unicode.Scalar(c) else { continue }
            if (c <= 0xFF && !scalar.properties.isAlphabetic) || scalar.properties.isWhitespace {
                if c != 0 && !roundTrips(UnicodeSet(c...c)) { failed.append(c) }
                if !roundTrips(UnicodeSet(0...c)) || (c <= 0xFFFF && !roundTrips(UnicodeSet(c...0xFFFF))) { failed.append(c) }
            }
        }
        #expect(failed.isEmpty, "\(failed.prefix(5).map { String($0, radix: 16) })")
        // Multi-character strings.
        func expectPattern(_ s: UnicodeSet, _ pattern: String, _ inside: [String], _ outside: [String]) {
            #expect(s.pattern == pattern, "\(s.pattern)")
            for string in inside { #expect(s.contains(string), "\(string)") }
            for string in outside { #expect(!s.contains(string), "\(string)") }
            #expect(roundTrips(s))
        }
        var s = set("[a-z {aa} {ab}]")
        expectPattern(s, "[a-z{aa}{ab}]", ["aa", "ab"], ["ac"])
        s.insert("ac")
        expectPattern(s, "[a-z{aa}{ab}{ac}]", ["aa", "ab", "ac"], ["xy"])
        s = set("[a-z {\\{l} {r\\}}]")
        expectPattern(s, "[a-z{r\\}}{\\{l}]", ["{l", "r}"], ["xy"])
        s.insert("[]")
        expectPattern(s, "[a-z{\\[\\]}{r\\}}{\\{l}]", ["{l", "r}", "[]"], ["xy"])
        s = set("[a-z {\\u4E01\\u4E02}{\\n\\r}]")
        // ICU4C expects "{\\u4E01\\u4E02}" from toPattern with unprintable characters escaped; icu4s's pattern is ICU4C's
        // toPattern(escapeUnprintable: false), which escapes only what must always be escaped (controls).
        expectPattern(s, "[a-z{\\u000A\\u000D}{\u{4E01}\u{4E02}}]", ["\u{4E01}\u{4E02}", "\n\r"], [])
        s = UnicodeSet()
        s.insert("abc")
        s.insert("abc")
        expectPattern(s, "[{abc}]", ["abc"], ["ab"])
        // JB#3400: for 2 characters, [ab] rather than [a-b].
        #expect(UnicodeSet(0x61...0x62).pattern == "[ab]")
    }

    /// Every pair of sets of the code points 0 to 6 (bit i: code point i) against the same operations on the bits, and
    /// the pattern of each set back to the set (ICU4C's limit of 128).
    @Test func TestExhaustive() throws {
        func set(_ bits: Int) -> UnicodeSet {
            var s = UnicodeSet()
            for i in 0..<32 where bits & (1 << i) != 0 { s.insert(UInt32(i)...UInt32(i)) }
            return s
        }
        func bits(_ s: UnicodeSet) -> Int { (0..<32).reduce(0) { s.contains(UInt32($1)) ? $0 | 1 << $1 : $0 } }
        func canonical(_ s: UnicodeSet) -> Bool {
            zip(s.ranges, s.ranges.dropFirst()).allSatisfy { $0.upperBound + 1 < $1.lowerBound }
        }
        var wrong = 0
        for i in 0..<128 {
            let x = set(i)
            if bits(x.complemented()) != ~i & 0xFFFF_FFFF || !canonical(x.complemented()) { wrong += 1 }
            if (try? UnicodeSet(pattern: x.pattern, properties: source)) != x { wrong += 1 }
            for j in 0..<128 {
                let y = set(j)
                for (made, expected) in [(x.union(y), i | j), (x.symmetricDifference(y), i ^ j), (x.intersection(y), i & j), (x.subtracting(y), i & ~j)]
                    where bits(made) != expected || !canonical(made) { wrong += 1 }
            }
        }
        #expect(wrong == 0)
    }
    /// The parts of TestAPI that icu4s has (serialization, USet casts, span and the string forms of complement and
    /// retain are not built): emptiness, the count, ranges as subsets, and the inversion list operations.
    @Test func TestAPI() {
        var s = UnicodeSet()
        #expect(s.isEmpty && s.ranges.isEmpty)
        s.insert(0x61...0x61)
        #expect(!s.isEmpty && s.count == 1)
        s = UnicodeSet()
        #expect(s.isEmpty && s.count == 0)
        s.insert(0x61...0x61)
        s.insert(0x31...0x39)
        #expect(s.count == 10)
        // contains(first, last): each range of the set, and not one more at either end.
        s = set("[A-Y 1-8 b-d l-y]")
        for range in s.ranges {
            #expect(s.isSuperset(of: UnicodeSet(range)))
            #expect(!s.isSuperset(of: UnicodeSet((range.lowerBound - 1)...range.upperBound)))
            #expect(!s.isSuperset(of: UnicodeSet(range.lowerBound...(range.upperBound + 1))))
        }
        // The ported InversionList test.
        let a = UnicodeSet(3...10), b = UnicodeSet(7...15)
        var c = a.union(b)
        #expect(c == UnicodeSet(3...15))
        c.complement()
        var expected = UnicodeSet(0...2)
        expected.insert(16...0x10FFFF)
        #expect(c == expected)
        c.complement()
        #expect(c == UnicodeSet(3...15))
        c = a.symmetricDifference(b)   // complementAll
        expected = UnicodeSet(3...6)
        expected.insert(11...15)
        #expect(c == expected)
    }
}

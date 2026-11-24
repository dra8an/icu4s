// A UnicodeSet as a component of Swift's Regex (module UnicodeSetsRegex, decision 178). The comparison with ICU4C's
// regular expressions ("<set>+" on 14 cases): Scripts/verify-icu4c.sh unicodeset.

import RegexBuilder
import Testing
import UnicodeSets
import UnicodeSetsRegex
import TestSupport

struct UnicodeSetRegexTests {
    private func set(_ pattern: String) -> UnicodeSet { try! UnicodeSet(pattern: pattern, properties: full.propertySource) }

    @Test func greekWords() {
        let regex = Regex { OneOrMore(set("[[:Greek:]&[:Letter:]]")) }
        #expect("Ελληνικά abc ἀρχή".matches(of: regex).map { String($0.output) } == ["Ελληνικά", "ἀρχή"])
    }

    /// By code points, as ICU4C: a set of letters matches the base of "e" + U+0301 and leaves the mark.
    @Test func codePoints() {
        let regex = Regex { set("[a-z]") }.matchingSemantics(.unicodeScalar)
        #expect("e\u{301}".firstMatch(of: regex).map { $0.output.unicodeScalars.map(\.value) } == [0x65])
    }

    /// The longest string of the set first, else one code point.
    @Test func strings() {
        let regex = Regex { OneOrMore(set("[a{ab}{abc}]")) }
        #expect("abcaab".firstMatch(of: regex).map { String($0.output) } == "abcaab")
        #expect("abd".firstMatch(of: regex).map { String($0.output) } == "ab")
    }

    @Test func inABuilder() {
        let regex = Regex {
            Capture { OneOrMore(set("[:Lu:]")) }
            "-"
            Capture { OneOrMore(set("[:Nd:]")) }
        }
        let match = "code: ÀB-٣٤".firstMatch(of: regex)
        #expect(match.map { String($0.1) } == "ÀB")
        #expect(match.map { String($0.2) } == "٣٤")
    }
}

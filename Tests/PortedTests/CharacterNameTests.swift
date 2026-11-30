// The character names of the module UnicodeNames (decision 177). The comparison of every code point (name, alias, extended
// name and 4 lookups) with ICU4C: Scripts/verify-icu4c.sh properties.

import Testing
import UnicodeNames
import UnicodeSets
import Transliteration
import TestSupport

struct CharacterNameTests {
    let names = full.characterNames

    @Test func namesOfCharacters() {
        #expect(names.name(of: "A") == "LATIN CAPITAL LETTER A")
        #expect(names.name(of: "\u{4E00}") == "CJK UNIFIED IDEOGRAPH-4E00")
        #expect(names.name(of: "\u{AC01}") == "HANGUL SYLLABLE GAG")
        #expect(names.name(of: "\u{9}") == nil)
        #expect(names.extendedName(of: "\u{9}") == "<control-0009>")
        #expect(names.nameAlias(of: "\u{1A2}") == "LATIN CAPITAL LETTER GHA")
    }

    /// UAX #44-LM2 loose matching, as ICU4C 80's u_charFromName.
    @Test func lookups() {
        #expect(names.scalar(named: "latin small letter a") == "a")
        #expect(names.scalar(named: "LATIN_SMALL_LETTER-A") == "a")
        #expect(names.scalar(named: "cjk unified ideograph-4e00") == "\u{4E00}")
        #expect(names.scalar(named: "hangul jungseong o-e") == "\u{1180}")
        #expect(names.scalar(named: "hangul jungseong oe") == "\u{116C}")
        #expect(names.scalar(named: "<control-0009>") == "\u{9}")
        #expect(names.scalar(named: "<unassigned-0009>") == nil)
        #expect(names.scalar(named: "NO SUCH NAME") == nil)
    }

    /// A label "<category-HHHH>" names a code point with no name (the code review of 2026-11-29). ICU4C 80's
    /// u_charFromName (checked with its API): "<unassigned-0378>", "<noncharacter-FFFF>", "<lead surrogate-D800>" are
    /// those code points; "<unassigned-0041>" and "<unassigned-4E00>" are errors. ICU4C also takes the label of a named
    /// code point with its general category ("<uppercase letter-0041>" is "A"); the library refuses every label of a
    /// named code point, as it has no general category in the names data (known-differences.md).
    @Test func labels() {
        #expect(names.codePoint(named: "<unassigned-0378>") == 0x378)
        #expect(names.codePoint(named: "<noncharacter-FFFF>") == 0xFFFF)
        #expect(names.codePoint(named: "<lead surrogate-D800>") == 0xD800)
        #expect(names.scalar(named: "<unassigned-0041>") == nil)
        #expect(names.scalar(named: "<unassigned-4E00>") == nil)
        #expect(names.scalar(named: "<uppercase letter-0041>") == nil)
    }

    /// With the names installed (TestSupport installs those of the full data): \N{...} in a pattern made at run time, and
    /// the transliterators.
    @Test func patternsAndTransliterators() throws {
        let set = try UnicodeSet(pattern: "[\\N{LATIN SMALL LETTER A}-\\N{latin small letter c}\\N{0041:A:LATIN CAPITAL LETTER A}]", properties: full.propertySource)
        #expect(set.ranges == [0x41...0x41, 0x61...0x63])
        #expect(throws: (any Error).self) { try UnicodeSet(pattern: "[\\N{0042:A:LATIN CAPITAL LETTER A}]", properties: full.propertySource) }
        let toName = try Transliterator("Any-Name", data: full.transliterationData, properties: full.propertySource)
        #expect(toName.transliterate("é\t") == "\\N{LATIN SMALL LETTER E WITH ACUTE}\\N{<control-0009>}")
        let fromName = try Transliterator("Name-Any", data: full.transliterationData, properties: full.propertySource)
        #expect(fromName.transliterate("\\N{ latin small letter  e with acute }\\N{BOGUS}") == "é\\N{BOGUS}")
    }
}

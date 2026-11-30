// The cases of the code review of 2026-11-29, with ICU4C 80's usearch_first and usearch_last (an oracle in /tmp):
// UTF-16 offset and length of the match, nil for none.

import Testing
import Collation
import CollationSearch
import TestSupport

@Suite struct CollationSearchReviewTests {
    func collator(_ strength: Collator.Options.Strength, shifted: Bool = false) -> Collator {
        full.collationTables.collator(Collator.Options(strength: strength, ignoresPunctuation: shifted), inLocaleIdentifier: "und")
    }

    func place(_ range: Range<String.Index>?, _ text: String) -> [Int]? {
        range.map { [text.utf16.distance(from: text.startIndex, to: $0.lowerBound), text.utf16.distance(from: $0.lowerBound, to: $0.upperBound)] }
    }

    /// CR LF is one grapheme cluster: the byte scan found "\n" inside it, which ICU4C does not.
    @Test func crlf() {
        let root = collator(.tertiary), text = "a\r\nb"
        #expect(place(root.firstRange(of: "\n", in: text), text) == nil)
        #expect(place(root.lastRange(of: "\n", in: text), text) == nil)
        #expect(!root.contains("\n", in: text))
        // "\r" may end inside the cluster: LF has a primary weight (ICU-11750's test), as in ICU4C.
        #expect(place(root.firstRange(of: "\r", in: text), text) == [1, 1])
        #expect(place(root.lastRange(of: "\r", in: text), text) == [1, 1])
        #expect(root.contains("\r", in: text))
    }

    /// A pattern of only ignorable characters: a match of length 0; `contains` read the text's CEs, not the pattern's.
    @Test func ignorablePattern() {
        for strength in [Collator.Options.Strength.quaternary, .identical] {
            let shifted = collator(strength, shifted: true)
            #expect(place(shifted.firstRange(of: "\u{1}", in: "abc"), "abc") == [0, 0])
            #expect(place(shifted.lastRange(of: "\u{1}", in: "abc"), "abc") == [2, 0])
            #expect(shifted.contains("\u{1}", in: "abc"))
        }
        // A space at quaternary strength with shifted is not ignorable: no match; at tertiary it is.
        #expect(place(collator(.quaternary, shifted: true).firstRange(of: " ", in: "abc"), "abc") == nil)
        #expect(!collator(.quaternary, shifted: true).contains(" ", in: "abc"))
        #expect(place(collator(.tertiary, shifted: true).firstRange(of: " ", in: "abc"), "abc") == [0, 0])
        #expect(collator(.tertiary, shifted: true).contains(" ", in: "abc"))
    }
}

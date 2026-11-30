// The ranges of the items of a list (`ListPatternFormatter.formatToParts`) for patterns that CLDR does not have: the
// placeholders in the other order, a placeholder missing (the code review of 2026-11-29).

import Testing
@testable import Lists

@Suite struct ListPartsTests {
    /// The ranges of a join as UTF-8 offsets.
    func join(_ pattern: String, _ text: String, _ offsets: [Range<Int>], _ item: String) -> (String, [Range<Int>]) {
        var text = text, offsets = offsets
        ListPatternFormatter.join(pattern, &text, &offsets, item)
        return (text, offsets)
    }

    /// "{1} y {0}": the item comes first, and only the text so far moves.
    @Test func itemBeforeText() {
        let (text, offsets) = join("{1} y {0}", "A", [0..<1], "B")
        #expect(text == "B y A" && offsets == [4..<5, 0..<1])
        // An item longer than the rest of the text: its range stays inside the text (it was moved past its end).
        let (long, longOffsets) = join("{1}, {0}", "a", [0..<1], "longer")
        #expect(long == "longer, a" && longOffsets == [8..<9, 0..<6])
    }

    /// "{0} y {1}", the usual order, as before.
    @Test func textBeforeItem() {
        let (text, offsets) = join("{0} y {1}", "A, B", [0..<1, 3..<4], "C")
        #expect(text == "A, B y C" && offsets == [0..<1, 3..<4, 7..<8])
    }

    /// A pattern without one of its places: one range for each item still, an empty one for what the text lacks.
    @Test func missingPlace() {
        let (withoutItem, offsets1) = join("{0}!", "A", [0..<1], "B")
        #expect(withoutItem == "A!" && offsets1 == [0..<1, 0..<0])
        let (withoutText, offsets2) = join("<{1}>", "A", [0..<1], "B")
        #expect(withoutText == "<B>" && offsets2 == [0..<0, 1..<2])
    }

    /// A place written twice is the text twice, as `format` writes it; the ranges are of the first.
    @Test func placeTwice() {
        let (text, offsets) = join("{0} {1} {1}", "A", [0..<1], "B")
        #expect(text == "A B B" && offsets == [0..<1, 2..<3])
    }
}

// ICU4C's tests of spoof checking (test/intltest/itspoof.cpp) on the module Spoof, in part: testSkeleton,
// testMixedNumbers, testCombiningDot, testAreConfusable, testRestrictionLevel (their cases). The comparison with ICU4C's
// spoof checker (checks, skeletons, areConfusable) is Scripts/verify-icu4c.sh spoof.

import Testing
import Core
import Spoof
import TestSupport

private let checker = full.spoofData.spoofChecker()

private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

@Suite struct IntlTestSpoof {
    @Test func testSkeleton() {
        #expect(same(checker.skeleton("nochange"), "nochange"))
        #expect(same(checker.skeleton("1ove"), "love"))
        #expect(same(checker.skeleton("00PS"), "OOPS"))
        #expect(same(checker.skeleton("\u{059C}"), "\u{0301}"))
        #expect(same(checker.skeleton("\u{2A74}"), "\u{3A}\u{3A}\u{3D}"))
    }

    @Test func testMixedNumbers() {
        let cases: [(String, [UInt32])] = [("1", [0x30]), ("\u{0967}", [0x966]), ("1\u{0967}", [0x30, 0x966]), ("\u{0661}\u{06F1}", [0x660, 0x6F0]),
                                           ("\u{0061}\u{2665}", []), ("\u{0061}\u{0031}\u{0661}", [0x30, 0x660]), ("\u{0061}\u{0031}\u{0661}\u{06F1}", [0x30, 0x660, 0x6F0])]
        for (id, zeros) in cases {
            let result = checker.check(id)
            #expect(result.numerics == zeros, "\(id)")
            #expect(result.checks.contains(.mixedNumbers) == (zeros.count > 1), "\(id)")
        }
    }

    @Test func testCombiningDot() {
        let cases: [(Bool, String)] = [(false, "i"), (false, "j"), (false, "l"), (true, "i\u{0307}"), (true, "j\u{0307}"), (true, "l\u{0307}"),
                                       (true, "ı\u{0307}"), (true, "ȷ\u{0307}"), (true, "𝚤\u{0307}"), (true, "𝑗\u{0307}"), (false, "m\u{0307}"), (true, "1\u{0307}")]
        for (overlay, id) in cases {
            #expect(checker.check(id).checks.contains(.hiddenOverlay) == overlay, "\(id)")
        }
    }

    @Test func testAreConfusable() {
        #expect(checker.areConfusable("A long string that will overflow stack buffers.  A long string that will overflow stack buffers. ",
                                      "A long string that wi11 overflow stack buffers.  A long string that will overflow stack buffers. ") == .singleScriptConfusable)
        #expect(checker.areConfusable("paypal", "pаypal").contains(.mixedScriptConfusable))   // Cyrillic а
        #expect(checker.areConfusable("abc", "xyz").isEmpty)
    }

    @Test func testRestrictionLevel() {
        #expect(checker.check("abc").restrictionLevel == .ascii)
        #expect(checker.check("αβγ").restrictionLevel == .singleScriptRestrictive)
        #expect(checker.check("a\u{4E00}").restrictionLevel == .highlyRestrictive)
        #expect(checker.check("aα").restrictionLevel == .minimallyRestrictive)
        #expect(checker.check("aα").checks.contains(.restrictionLevel))
    }
}

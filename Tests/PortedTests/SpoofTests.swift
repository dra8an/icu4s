// ICU4C's tests of spoof checking (test/intltest/itspoof.cpp) on the module Spoof, in part: testSkeleton,
// testMixedNumbers, testCombiningDot, testAreConfusable, testRestrictionLevel (their cases), testBidiSkeleton and
// testAreBidiConfusable on the module SpoofBidi (decision 154). The comparison with ICU4C's
// spoof checker (checks, skeletons, areConfusable) is Scripts/verify-icu4c.sh spoof.

import Foundation
import Testing
import Core
import Spoof
import UnicodeSets
import Normalization
import UnicodeProperties
import DataKit
import SpoofBidi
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
            #expect(result.digitSets.map(\.value) == zeros, "\(id)")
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

    /// A line whose levels all have the same parity (and that ICU4C does not call mixed) is one run, as ICU4C's ubidi
    /// makes it: a combining mark at the
    /// start of a higher run keeps the base before it (an unclosed FSI that resolves right to left, then U+0308). Found
    /// by the spoof monkey with other seeds (2026-11-26). ICU4C 80's skeleton.
    @Test func bidiSkeletonOfAMarkAfterAnIsolate() {
        let id = "\u{5BA}\u{2068}\u{308}\u{2013}\u{62C}\u{634}\u{64B}"
        #expect(same(full.spoofBidiData.bidiSkeleton(id, direction: .rightToLeft, checker: checker),
                     "\u{633}\u{6DB}\u{301}\u{301}\u{62C}\u{2D}\u{307}\u{308}"))
    }

    /// Levels of one parity, but ICU4C's flags say mixed (its last FSI is empty: an LRI): several runs, so the mark at
    /// the start of the isolate's run (U+05C2) has no base before it, and the skeleton's NFD puts it before U+0300.
    /// Found by the spoof monkey with seed 20261218 (overnight 2026-12-03). ICU4C 80's bidi skeleton.
    @Test func bidiSkeletonOfALineThatICU4CCallsMixed() {
        let id = "\u{200F}\u{64B}\u{2068}\u{5C2}\u{5DD}\u{300}\u{637}\u{5E8}\u{5E7}\u{2068}"
        #expect(same(full.spoofBidiData.bidiSkeleton(id, direction: .rightToLeft, checker: checker),
                     "\u{5E7}\u{5E8}\u{637}\u{5DD}\u{307}\u{300}\u{301}\u{301}"))
    }

    /// testBidiSkeleton: the bidi skeletons of 2 identifiers in both directions (as ICU4C's CHECK_BIDI_SKELETON).
    @Test func testBidiSkeleton() {
        let data = full.spoofBidiData
        func skeleton(_ id: String, _ direction: SpoofChecker.ParagraphDirection) -> String { data.bidiSkeleton(id, direction: direction, checker: checker) }
        #expect(same(skeleton("A1<\u{05E9}\u{05C2}", .leftToRight), "Al<\u{05E9}\u{0307}"))
        #expect(same(skeleton("\u{0391}\u{05E9}\u{05BA}>1", .leftToRight), "Al<\u{05E9}\u{0307}"))
        #expect(same(skeleton("A1<\u{05E9}\u{05C2}", .rightToLeft), "\u{05E9}\u{0307}>Al"))
        #expect(same(skeleton("\u{0391}\u{05E9}\u{05BA}>1", .rightToLeft), "l<\u{05E9}\u{0307}A"))
    }

    /// testAreBidiConfusable: "J-2" and "J‏2–‏" (right-to-left marks around "2–", with an en dash) from left to right.
    @Test func testAreBidiConfusable() {
        let data = full.spoofBidiData
        #expect(data.areBidiConfusable("J-2", "J\u{200F}2\u{2013}\u{200F}", direction: .leftToRight, checker: checker) == .singleScriptConfusable)
        // Not confusable without the reordering: their plain skeletons differ.
        #expect(checker.areConfusable("J-2", "J\u{200F}2\u{2013}\u{200F}") == [])
    }
}

/// More tests of ICU4C's itspoof.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
@Suite struct IntlTestSpoofMore {
    @Test func testSpoofAPI() {
        #expect(checker.check("xyz").checks == [])
        #expect(checker.areConfusable("cxs", "\u{441}\u{445}\u{455}") == [.mixedScriptConfusable, .wholeScriptConfusable])
        #expect(same(checker.skeleton("I1l0O"), "lllOO"))
        // Persian "behrooz" and "update" (the same letters with a ZWNJ).
        #expect(checker.areConfusable("\u{628}\u{647}\u{631}\u{648}\u{632}", "\u{628}\u{647}\u{200C}\u{631}\u{648}\u{632}") == .singleScriptConfusable)
    }

    @Test func testInvisible() {
        #expect(checker.check("abcd\u{301}ef").checks == [])
        #expect(checker.check("abcd\u{301}\u{302}\u{301}ef").checks == .invisible)
        #expect(checker.check("abcd\u{E1}\u{301}xyz").checks == .invisible)
    }

    @Test func testBug8654() {
        #expect(checker.check("B\u{C1}\u{301}").checks.contains(.invisible))
    }

    @Test func testBug13314_MixedNumbers() {
        #expect(checker.areConfusable("\u{F99C}", "\u{5217}") == .singleScriptConfusable)
        #expect(checker.check("3\u{21C}").checks == [])
    }

    @Test func testBug13328_MixedCombiningMarks() {
        #expect(checker.check("a\u{F84}").checks == .restrictionLevel)
    }

    /// Every line of confusables.txt: the skeleton of a source that is NFD and not default ignorable is the NFD of its
    /// target. (ICU4C passes the line's table type; since Unicode 9 the file has only MA lines, one skeleton.)
    @Test func testConfData() throws {
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/confusables.txt"
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let nfd = full.canonicalNormalization.decomposingNormalizer()
        let row = Registry.propertyKinds.first { $0.kind == "properties/DI" }!
        let (table, locales) = full.table(row.kind)
        let ignorable = CodePointSet(table, locales, kind: row.code, name: row.kind, property: row.property)
        func hex(_ field: Substring) -> String {
            String(String.UnicodeScalarView(field.split(separator: " ").map { Unicode.Scalar(UInt32($0, radix: 16)!)! }))
        }
        var checked = 0, failures = 0
        for line in text.split(separator: "\n") {
            guard let first = line.unicodeScalars.first, first.properties.isASCIIHexDigit else { continue }
            let fields = line.split(separator: "#", maxSplits: 1)[0].split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces)[...] }
            guard fields.count >= 3 else { continue }
            let from = hex(fields[0])
            if !same(nfd.normalize(from), from) || ignorable.contains(from.unicodeScalars.first!.value) { continue }
            checked += 1
            if !same(checker.skeleton(from), nfd.normalize(hex(fields[1]))) {
                failures += 1
                if failures <= 5 { Issue.record("\(line)") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked > 6000, "\(checked)")
    }
}

/// ICU4C's C API test of spoof checking (test/cintltst/spooftest.c: TestUSpoofCAPI; the fallback of the run, 2026-11-25):
/// its results with the default checker, allowed locales (as the allowed characters of their scripts), allowed
/// characters, areConfusable and skeletons. (Serialization, clones, get/setChecks, the UTF-8 variants, preflighting and
/// the inclusion and recommended sets are object API or not built.)
@Suite struct SpoofCAPITest {
    private let goodLatin = "uz", scMixed = "s\u{441}", scLatin = "sc", goodCyrl = "\u{438}\u{43B}", goodGreek = "\u{3C0}\u{3C6}"
    private let lllLatinA = "lI1", lllLatinB = "\u{FF29}\u{217C}\u{196}", hanHiragana = "\u{3086}\u{308A} \u{77F3}\u{7530}"

    @Test func TestUSpoofCAPI() throws {
        // uspoof_check with the default checker (USPOOF_SINGLE_SCRIPT is USPOOF_RESTRICTION_LEVEL since ICU 58).
        #expect(checker.check(goodLatin).checks == [])
        #expect(checker.check(hanHiragana).checks == [])
        #expect(checker.check(scMixed).checks == .restrictionLevel)
        // Allowed locales en and ru_RU: the characters of Latin and Cyrillic (and Common, Inherited) pass, Greek does not.
        let latinCyrillic = try UnicodeSet(pattern: "[[:Latin:][:Cyrillic:][:Common:][:Inherited:]]", properties: full.propertySource).ranges
        let locales = full.spoofData.spoofChecker(checks: .characterNotAllowed, allowedCharacters: latinCyrillic)
        #expect(locales.check(goodLatin).checks == [])
        #expect(locales.check(goodGreek).checks == .characterNotAllowed)
        #expect(locales.check(goodCyrl).checks == [])
        // All characters allowed but "z": the Latin identifier fails the limit and so the restriction level.
        let withoutZ = full.spoofData.spoofChecker(allowedCharacters: [0...0x79, 0x7B...0x10FFFF])
        #expect(withoutZ.check(goodLatin).checks == [.characterNotAllowed, .restrictionLevel])
        #expect(withoutZ.check(goodGreek).checks == [])
        // areConfusable.
        #expect(checker.areConfusable(scLatin, scMixed) == .mixedScriptConfusable)
        #expect(checker.areConfusable(goodGreek, scLatin) == [])
        #expect(checker.areConfusable(lllLatinA, lllLatinB) == .singleScriptConfusable)
        // The skeleton of "lI1" is "lll", and so is its bidi skeleton in a left-to-right paragraph.
        #expect(same(checker.skeleton(lllLatinA), "lll"))
        #expect(same(full.spoofBidiData.bidiSkeleton(lllLatinA, direction: .leftToRight, checker: checker), "lll"))
    }
}

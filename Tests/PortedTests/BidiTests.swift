// ICU4C's conformance test of the bidirectional algorithm (test/intltest/bidiconf.cpp: TestBidiTest, TestBidiCharacterTest)
// on the module Bidi, with Unicode's BidiTest.txt and BidiCharacterTest.txt of ICU4C 80 (Unicode 18.0). The files are read
// from ICU4C's source tree (14.8 MB together, not copied into Tests/Golden; decision 131). As bidiconf.cpp: the levels of
// the characters that rule X9 removes ("x") are not compared, and the order leaves them out. The comparison with ICU4C's
// ubidi: Scripts/verify-icu4c.sh bidi.

import Foundation
import Testing
import Core
import Bidi
import UnicodeProperties
import DataKit
import TestSupport

private let testData = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/test/testdata/"
private let resolver = full.bidiData.resolver()

private func lines(_ file: String) -> [Substring] {
    guard let text = try? String(contentsOfFile: testData + file, encoding: .utf8) else {
        Issue.record("no \(file) in ICU4C's source tree (\(testData))")
        return []
    }
    return text.split(separator: "\n")
}

/// The levels with "x" for the characters that X9 removes, and the visual order without them, of one paragraph line.
private func expected(_ levels: [UInt8], _ order: [Int], _ removed: [Bool]) -> (String, String) {
    (zip(levels, removed).map { $1 ? "x" : String($0) }.joined(separator: " "), order.filter { !removed[$0] }.map(String.init).joined(separator: " "))
}

@Suite struct BiDiConformanceTest {
    /// TestBidiTest: BidiTest.txt, sequences of bidi classes with the paragraph levels to try (1 auto, 2 LTR, 4 RTL).
    @Test func TestBidiTest() {
        // Bidi's own classes, not CData's BidiClass (the values of the property Bidi_Class).
        let names: [String: Bidi.BidiClass] = ["L": .L, "R": .R, "EN": .EN, "ES": .ES, "ET": .ET, "AN": .AN, "CS": .CS, "B": .B, "S": .S, "WS": .WS,
                                          "ON": .ON, "LRE": .LRE, "LRO": .LRO, "AL": .AL, "RLE": .RLE, "RLO": .RLO, "PDF": .PDF, "NSM": .NSM,
                                          "BN": .BN, "FSI": .FSI, "LRI": .LRI, "RLI": .RLI, "PDI": .PDI]
        var levelsLine = "", orderLine = "", checked = 0, failures = 0
        for line in lines("BidiTest.txt") {
            let text = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].trimmingCharacters(in: .whitespaces)
            if text.isEmpty { continue }
            if text.hasPrefix("@Levels:") { levelsLine = String(text.dropFirst(8)).trimmingCharacters(in: .whitespaces); continue }
            if text.hasPrefix("@Reorder:") { orderLine = String(text.dropFirst(9)).trimmingCharacters(in: .whitespaces); continue }
            if text.hasPrefix("@") { continue }
            let parts = text.split(separator: ";")
            let classes = parts[0].split(separator: " ").map { names[String($0)]! }
            let bits = Int(parts[1].trimmingCharacters(in: .whitespaces))!
            let removed = classes.map(\.isRemovedByX9)
            for (bit, level) in [(1, nil), (2, 0), (4, 1)] as [(Int, UInt8?)] where bits & bit != 0 {
                checked += 1
                let resolved = resolveBidi(classes, brackets: .none(classes.count), paragraphLevel: level)
                // BidiTest.txt has no paragraph separator but at the end: one paragraph, one line.
                let levels = lineLevels(resolved.levels[...], classes[...], paragraphLevel: resolved.paragraphs.first?.level ?? 0)
                let (gotLevels, gotOrder) = expected(levels, visualOrder(levels), removed)
                if gotLevels != levelsLine || gotOrder != orderLine {
                    failures += 1
                    if failures <= 5 { Issue.record("\(parts[0]) (\(bit)): levels \(gotLevels) / \(levelsLine), order \(gotOrder) / \(orderLine)") }
                }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked > 400_000, "\(checked)")
    }

    /// TestBidiCharacterTest: BidiCharacterTest.txt, texts with a paragraph direction (0 LTR, 1 RTL, 2 auto), the resolved
    /// paragraph level, the levels and the order.
    @Test func TestBidiCharacterTest() {
        var checked = 0, failures = 0
        for line in lines("BidiCharacterTest.txt") {
            let text = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
            let fields = text.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 5 else { continue }
            var scalars = String.UnicodeScalarView()
            for hex in fields[0].split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(hex, radix: 16)!)!) }
            let direction: BidiDirection = fields[1] == "0" ? .leftToRight : fields[1] == "1" ? .rightToLeft : .auto
            let result = resolver.resolve(String(scalars), direction: direction)
            checked += 1
            let removed = scalars.map { full.bidiData.properties.bidiClass($0.value).isRemovedByX9 }
            // Through the public API: the levels of the runs, the visual order as indices of the text.
            let whole = result.text.startIndex..<result.text.endIndex
            var levels = [UInt8](repeating: 0, count: result.count)
            for run in result.runs(whole) { for i in result.offsets(run.range) { levels[i] = run.level } }
            let (gotLevels, gotOrder) = expected(levels, result.visualOrder(whole).map(result.offset), removed)
            let paragraphLevel = result.paragraphs.first.map { String($0.level) } ?? ""
            if paragraphLevel != fields[2] || gotLevels != fields[3] || gotOrder != fields[4] {
                failures += 1
                if failures <= 5 { Issue.record("\(fields[0]) dir \(fields[1]): paragraph \(paragraphLevel) / \(fields[2]), levels \(gotLevels) / \(fields[3]), order \(gotOrder) / \(fields[4])") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked > 90_000, "\(checked)")
    }

    /// The API on a few texts: the runs and the reordered text with mirroring.
    @Test func reorderedLines() {
        let string = "abc (\u{05D0}\u{05D1}) def"
        let text = resolver.resolve(string, direction: .leftToRight)
        #expect(text.paragraphs.count == 1 && text.paragraphs[0].range == string.startIndex..<string.endIndex && text.paragraphs[0].level == 0)
        let hebrew = resolver.resolve("\u{05D0}\u{05D1} (abc)", direction: .auto)
        #expect(hebrew.paragraphs.first?.level == 1)
        // Right to left: the brackets around the Latin text are at level 1 and mirrored in the visual order.
        let all = hebrew.text.startIndex..<hebrew.text.endIndex
        #expect(Array(hebrew.reordered(all).unicodeScalars).map(\.value) == [0x28, 0x61, 0x62, 0x63, 0x29, 0x20, 0x5D1, 0x5D0])
    }

    /// Positions are indices of the text (decision 150): runs slice the text, and turn into UTF-16 offsets.
    @Test func indicesOfTheText() {
        // Latin, Hebrew with a point (2 scalars in 1 character), an emoji outside the BMP, Latin.
        let string = "ab \u{05D0}\u{05B7}\u{05D1} \u{1F600} cd"
        let text = resolver.resolve(string, direction: .leftToRight)
        let all = string.startIndex..<string.endIndex
        let runs = text.runs(all)
        #expect(runs.map { String(string[$0.range]) } == ["ab ", "\u{05D0}\u{05B7}\u{05D1}", " \u{1F600} cd"])
        #expect(runs.map(\.isRightToLeft) == [false, true, false])
        // The UTF-16 offsets of the right-to-left run, for a framework that counts in UTF-16 (Core Text, NSString).
        let hebrew = runs[1].range
        #expect(string.utf16.distance(from: string.startIndex, to: hebrew.lowerBound) == 3)
        #expect(string.utf16.distance(from: string.startIndex, to: hebrew.upperBound) == 6)
        #expect(text.level(at: hebrew.lowerBound) == 1 && text.level(at: string.startIndex) == 0)
        // The visual order: the Hebrew letters reversed, the point after its letter in memory, before it on screen.
        let order = text.visualOrder(all).map { string.unicodeScalars[$0].value }
        #expect(Array(order[3..<6]) == [0x5D1, 0x5B7, 0x5D0])
        // An index inside the emoji (its second UTF-16 unit) counts as the emoji's start.
        let emoji = string.unicodeScalars.firstIndex { $0.value == 0x1F600 }!
        let inside = string.utf16.index(after: emoji)
        #expect(text.offset(inside) == text.offset(emoji))
        // A line of part of the text: only its runs.
        let line = string.startIndex..<hebrew.upperBound
        #expect(text.runs(line).map { String(string[$0.range]) } == ["ab ", "\u{05D0}\u{05B7}\u{05D1}"])
    }
}

/// Tests of ICU4C's cbiditst.c (the C API of the bidi algorithm; the fallback of the run, 2026-11-25), with ICU4C's names
/// and expected values, on BidiResolver and BidiText.
@Suite struct CBiDiTest {
    /// One exemplar character of each bidi class has that class (cbididat.c's charFromDirProp; ES is "+" since Unicode 4.0.1).
    @Test func testCharFromDirProp() {
        let row = Registry.propertyKinds.first { $0.kind == "properties/bc" }!
        let (table, locales) = full.table(row.kind)
        let bc = CodePointMap(table, locales, kind: row.code, name: row.kind, property: row.property)
        let exemplars: [UInt32] = [0x61, 0x5D0, 0x30, 0x2B, 0x25, 0x660, 0x2C, 0xA, 0x9, 0x20, 0x26, 0x202A, 0x202D, 0x627, 0x202B, 0x202E,
                                   0x202C, 0x308, 0x200C, 0x2068, 0x2066, 0x2067, 0x2069]
        for (direction, c) in exemplars.enumerated() { #expect(bc.value(c) == direction, "\(String(c, radix: 16))") }
    }

    /// ubidi_getBaseDirection: the direction of the first strong character. icu4s has no NEUTRAL: a text without a strong
    /// character has the paragraph level 0 (as ICU4C's UBIDI_DEFAULT_LTR).
    @Test func testGetBaseDirection() {
        let cases: [(String, UInt8?)] = [
            ("a\u{627}2\u{6F3}a4", 0), ("\u{661}\u{627}\u{662}\u{6F3}a\u{664}", 1), ("\u{5EA}\u{627}\u{662}\u{6F3}a\u{664}", 1),
            ("\u{698}\u{67E}\u{686}\u{6AF}", 1), ("\u{590}\u{5D5}\u{5EA}\u{5F1}", 1), ("qaf", 0), ("\u{663}qaf", 0), ("1\u{698}\u{67E}\u{686}\u{6AF}", 1),
            ("", nil), ("\u{10000}", 0), ("123", nil), ("\u{663}\u{664}\u{665}", nil), ("q\u{590}\u{5D5}\u{5EA}\u{5F1}", 0), ("123\u{5F1}", 1)]
        for (text, expected) in cases {
            let level = resolver.resolve(text, direction: .auto).paragraphs.first?.level ?? 0
            #expect(level == (expected ?? 0), "\(text.unicodeScalars.map { String($0.value, radix: 16) })")
        }
    }

    /// About 40 nested pairs of brackets (the bracket stack of rule N0, BD16): resolved without an error.
    @Test func testBracketOverflow() {
        let text = String(repeating: "(", count: 41) + "a)(\u{5D0}" + String(repeating: ")", count: 41)
        let resolved = resolver.resolve(text, direction: .auto)
        #expect(resolved.paragraphs.first?.level == 0)
        #expect(resolved.reordered(text.startIndex..<text.endIndex).unicodeScalars.count == text.unicodeScalars.count)
    }

    /// Texts of Arabic mathematical alphabetic symbols (U+1EE00 block, class AL) with a default LTR paragraph: written
    /// in visual order, each is the text reversed.
    @Test func testReorderArabicMathSymbols() {
        let logical = [
            "\u{1EE00}\u{1EE01}\u{1EE02}\u{1EE03}\u{20}\u{1EE24}\u{1EE05}\u{1EE06}\u{20}\u{1EE07}\u{1EE08}\u{1EE09}\u{20}\u{1EE0A}\u{1EE0B}\u{1EE0C}\u{1EE0D}\u{20}\u{1EE0E}\u{1EE0F}\u{1EE10}\u{1EE11}\u{20}\u{1EE12}\u{1EE13}\u{1EE14}\u{1EE15}\u{20}\u{1EE16}\u{1EE17}\u{1EE18}\u{20}\u{1EE19}\u{1EE1A}\u{1EE1B}",
            "\u{1EE80}\u{1EE81}\u{1EE82}\u{1EE83}\u{20}\u{1EE84}\u{1EE85}\u{1EE86}\u{20}\u{1EE87}\u{1EE88}\u{1EE89}\u{20}\u{1EE8B}\u{1EE8C}\u{1EE8D}\u{20}\u{1EE8E}\u{1EE8F}\u{1EE90}\u{1EE91}\u{20}\u{1EE92}\u{1EE93}\u{1EE94}\u{1EE95}\u{20}\u{1EE96}\u{1EE97}\u{1EE98}\u{20}\u{1EE99}\u{1EE9A}\u{1EE9B}",
            "\u{1EEA1}\u{1EEA2}\u{1EEA3}\u{20}\u{1EEA5}\u{1EEA6}\u{20}\u{1EEA7}\u{1EEA8}\u{1EEA9}\u{20}\u{1EEAB}\u{1EEAC}\u{1EEAD}\u{20}\u{1EEAE}\u{1EEAF}\u{1EEB0}\u{1EEB1}\u{20}\u{1EEB2}\u{1EEB3}\u{1EEB4}\u{1EEB5}\u{20}\u{1EEB6}\u{1EEB7}\u{1EEB8}\u{20}\u{1EEB9}\u{1EEBA}\u{1EEBB}",
            "\u{1EE21}\u{1EE22}\u{20}\u{1EE27}\u{1EE29}\u{20}\u{1EE2A}\u{1EE2B}\u{1EE2C}\u{1EE2D}\u{20}\u{1EE2E}\u{1EE2F}\u{1EE30}\u{1EE31}\u{20}\u{1EE32}\u{1EE34}\u{1EE35}\u{20}\u{1EE36}\u{1EE37}\u{20}\u{1EE39}\u{1EE3B}",
            "\u{1EE42}\u{1EE47}\u{1EE49}\u{1EE4B}\u{20}\u{1EE4D}\u{1EE4E}\u{1EE4F}\u{20}\u{1EE51}\u{1EE52}\u{1EE54}\u{1EE57}\u{20}\u{1EE59}\u{1EE5B}\u{1EE5D}\u{1EE5F}"]
        for text in logical {
            let visual = resolver.resolve(text, direction: .auto).reordered(text.startIndex..<text.endIndex, mirroring: true)
            #expect(visual.unicodeScalars.elementsEqual(text.unicodeScalars.reversed()))
        }
    }

    /// UBIDI_KEEP_BASE_COMBINING with UBIDI_DO_MIRRORING: the combining mark stays after its mirrored base (U+221D to
    /// U+1DB10) in the reversed run.
    @Test func testUBidiWriteReorderedReverseMirrorCombining() {
        let text = "A\u{5D0}\u{221D}\u{300}\u{5D1}B"
        let resolved = resolver.resolve(text, direction: .auto)
        let visual = resolved.reordered(0..<resolved.count, mirroring: true, isCombining: { $0 == 0x300 })
        #expect(visual.unicodeScalars.elementsEqual("A\u{5D1}\u{1DB10}\u{300}\u{5D0}B".unicodeScalars))
    }
}

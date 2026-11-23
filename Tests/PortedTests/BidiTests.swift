// ICU4C's conformance test of the bidirectional algorithm (test/intltest/bidiconf.cpp: TestBidiTest, TestBidiCharacterTest)
// on the module Bidi, with Unicode's BidiTest.txt and BidiCharacterTest.txt of ICU4C 80 (Unicode 18.0). The files are read
// from ICU4C's source tree (14.8 MB together, not copied into Tests/Golden; decision 131). As bidiconf.cpp: the levels of
// the characters that rule X9 removes ("x") are not compared, and the order leaves them out. The comparison with ICU4C's
// ubidi: Scripts/verify-icu4c.sh bidi.

import Foundation
import Testing
import Core
import Bidi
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

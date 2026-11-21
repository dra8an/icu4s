// ICU4C's tests of the BreakIterator (test/intltest/rbbitst.cpp) on the module Segmentation: TestExtended with the texts
// of test/testdata/rbbitst.txt (taken out by Verification/rbbitst_cases.py: Tests/Golden/rbbitst-cases.tsv), and
// TestUnicodeFiles with Unicode's GraphemeBreakTest.txt, WordBreakTest.txt, SentenceBreakTest.txt of ICU4C 80. Left out
// for now: line breaks (step N5); sentences with the option ss=standard (the exceptions after abbreviations, not built);
// words in the scripts that ICU4C breaks with dictionaries (not built); custom rules; ICU4C's monkey tests and object API.
// The comparison of every locale: Scripts/verify-icu4c.sh segmentation.

import Testing
import Core
import Segmentation
import TestSupport

private let grapheme = full.graphemeSegmentation.segmenter()

/// A text of code points in hexadecimal separated by spaces; nil for a text with a lone surrogate (ICU4C tests UTF-16
/// strings, which can have one; a Swift string cannot).
private func text(_ field: Substring) -> String? {
    var scalars = String.UnicodeScalarView()
    for part in field.split(separator: " ") {
        guard let scalar = Unicode.Scalar(UInt32(part, radix: 16)!) else { return nil }
        scalars.append(scalar)
    }
    return String(scalars)
}

private func utf16(_ text: String, _ indexes: [String.Index]) -> [Int] { indexes.map { text.utf16.distance(from: text.startIndex, to: $0) } }

/// The scripts that ICU4C breaks into words with dictionaries: Thai, Lao, Khmer, Myanmar, Han, Hiragana, Katakana.
private func hasDictionaryScript(_ text: String) -> Bool {
    text.unicodeScalars.contains { scalar in
        switch scalar.value {
        case 0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x19E0...0x19FF, 0xA9E0...0xA9FF, 0xAA60...0xAA7F,
             0x3040...0x30FF, 0x31F0...0x31FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF66...0xFF9F, 0x20000...0x3FFFF:
            return true
        default:
            return false
        }
    }
}

@Suite struct BreakIteratorTests {
    /// TestExtended: the char, word and sent sections of rbbitst.txt.
    @Test func TestExtended() {
        var wrong: [String] = [], counts: [String: Int] = [:]
        for line in golden("rbbitst-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false)
            let kind = f[0], icuLocale = String(f[1])
            let options = icuLocale.split(separator: "@").dropFirst().first.map(String.init) ?? ""
            if kind == "sent" && options.contains("ss=") { continue }
            let locale = String(icuLocale.split(separator: "@")[0]).replacingOccurrences(of: "_", with: "-")
            guard let value = text(f[2]) else { counts["surrogate", default: 0] += 1; continue }
            if (kind == "word" || kind == "line") && hasDictionaryScript(value) { continue }
            let expected = f[3].split(separator: " ").map { part -> (Int, Int) in
                let pair = part.split(separator: "/"); return (Int(pair[0])!, Int(pair[1])!)
            }
            let got: [(Int, Int)]
            switch kind {
            case "char": got = Array(zip(utf16(value, grapheme.segment(value)), [0] + grapheme.ruleStatuses(value)))
            case "word":
                let segmenter = full.wordSegmentation.segmenter(inLocaleIdentifier: locale)
                got = Array(zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)))
            case "line":
                // The keywords lb and lw of ICU4C's locale: the style.
                let strictness: LineSegmenter.Strictness = options.contains("lb=loose") ? .loose : options.contains("lb=normal") ? .normal : options.contains("lb=strict") ? .strict : .default
                let segmenter = full.lineStyleSegmentation.segmenter(strictness: strictness, phrases: options.contains("lw=phrase"), inLocaleIdentifier: locale)
                got = Array(zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)))
            default:
                let segmenter = full.sentenceSegmentation.segmenter(inLocaleIdentifier: locale)
                got = Array(zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)))
            }
            counts[String(kind), default: 0] += 1
            if got.map({ "\($0.0)/\($0.1)" }) != expected.map({ "\($0.0)/\($0.1)" }) && wrong.count < 20 {
                wrong.append("\(kind) \(icuLocale) \(f[2].prefix(60)): \(got.map { "\($0.0)/\($0.1)" }.joined(separator: " ")) | ICU4C \(f[3])")
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(8).joined(separator: "\n"))")
        // 1 text with a lone surrogate, 5 sentence texts with ss=standard and 71 word texts in dictionary scripts are left out.
        // Left out: 7 texts with a lone surrogate, 5 sentence texts with ss=standard, the word and line texts in
        // dictionary scripts.
        #expect(counts["char"] == 276 && counts["word"] == 62 && counts["sent"] == 36 && counts["line"] == 144 && counts["surrogate"] == 7, "\(counts)")
    }

    /// TestUnicodeFiles: Unicode's test files, "÷ 0020 × 0308 ÷": a boundary at each "÷".
    @Test(arguments: ["GraphemeBreakTest.txt", "WordBreakTest.txt", "SentenceBreakTest.txt", "LineBreakTest.txt"])
    func TestUnicodeFiles(_ file: String) {
        var wrong: [String] = [], count = 0
        let word = full.wordSegmentation.segmenter(inLocaleIdentifier: "en"), sentence = full.sentenceSegmentation.segmenter(inLocaleIdentifier: "en")
        for line in golden(file) {
            let data = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
            let parts = data.split(whereSeparator: { $0 == " " || $0 == "\t" })
            // A line of LineBreakTest.txt starts with "×" (no break at the start of a text); ICU4C's first() is 0 all the same.
            guard parts.first == "÷" || parts.first == "×" else { continue }
            var scalars = String.UnicodeScalarView(), expected: [Int] = []
            var lone = false
            for part in parts {
                if part == "÷" { expected.append(scalars.count) } else if part != "×" {
                    if let scalar = Unicode.Scalar(UInt32(part, radix: 16)!) { scalars.append(scalar) } else { lone = true }
                }
            }
            if lone { continue }
            if expected.first != 0 { expected.insert(0, at: 0) }
            let value = String(scalars)
            let indexes = file.hasPrefix("Grapheme") ? grapheme.segment(value) : file.hasPrefix("Word") ? word.segment(value)
                : file.hasPrefix("Line") ? full.lineSegmentation.segmenter(inLocaleIdentifier: "en").segment(value) : sentence.segment(value)
            let got = indexes.map { value.unicodeScalars.distance(from: value.startIndex, to: $0) }
            count += 1
            if got != expected && wrong.count < 20 { wrong.append("\(data.trimmingCharacters(in: .whitespaces)): got \(got)") }
        }
        #expect(count > 400)
        #expect(wrong.isEmpty, "\(file) \(wrong.count): \(wrong.prefix(5).joined(separator: "\n"))")
    }
}

/// ICU4C's boundaries of the texts of Verification/segment-texts.txt in 8 locales (Tests/Golden/segment-icu4c.txt, written
/// by Scripts/verify-icu4c.sh segmentation).
@Suite struct SegmentGoldenTests {
    @Test func againstICU4C() throws {
        let texts = try String(contentsOfFile: LoadedData.checkout + "/Verification/segment-texts.txt", encoding: .utf8).split(separator: "\n").map {
            $0.replacingOccurrences(of: "\\r", with: "\r").replacingOccurrences(of: "\\n", with: "\n").replacingOccurrences(of: "\\t", with: "\t")
        }
        var count = 0, wrong: [String] = []
        for line in golden("segment-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let locale = f[0], value = texts[Int(f[2])! - 1]
            let got: String
            switch f[1] {
            case "grapheme": got = utf16(value, grapheme.segment(value)).map(String.init).joined(separator: " ")
            case "word":
                let segmenter = full.wordSegmentation.segmenter(inLocaleIdentifier: locale)
                got = zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)).map { "\($0)/\($1)" }.joined(separator: " ")
            case "line":
                let segmenter = full.lineSegmentation.segmenter(inLocaleIdentifier: locale)
                got = zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)).map { "\($0)/\($1)" }.joined(separator: " ")
            default: got = utf16(value, full.sentenceSegmentation.segmenter(inLocaleIdentifier: locale).segment(value)).map(String.init).joined(separator: " ")
            }
            if got != f[3] { wrong.append("\(locale) \(f[1]) \(f[2]): \(got) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 8 * 24 * 4)
    }
}

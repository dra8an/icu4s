// ICU4C's tests of the BreakIterator (test/intltest/rbbitst.cpp) on the module Segmentation: TestExtended with the texts
// of test/testdata/rbbitst.txt (taken out by Verification/rbbitst_cases.py: Tests/Golden/rbbitst-cases.tsv), and
// TestUnicodeFiles with Unicode's GraphemeBreakTest.txt, WordBreakTest.txt, SentenceBreakTest.txt of ICU4C 80. Left out
// for now: line breaks (step N5); sentences with the option ss=standard (the exceptions after abbreviations, not built);
// words in the scripts that ICU4C breaks with dictionaries (not built); custom rules; ICU4C's monkey tests and object API.
// The comparison of every locale: Scripts/verify-icu4c.sh segmentation.

import Foundation
import Testing
import Core
import Segmentation
import SentenceAbbreviations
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

/// CLDR 49's test data of grapheme clusters (common/testData/segmentation/graphemeCluster: Bengali, Devanagari,
/// Gujarati, Malayalam, Odia, Telugu, the conjuncts of Unicode 15.1's GB9c; Tests/Golden/cldr-grapheme-clusters.tsv, made by
/// Verification/cldr_grapheme_cases.py).
@Suite struct CLDRGraphemeClusterTests {
    @Test func cldrTestData() {
        var same = 0, wrong: [String] = []
        for line in golden("cldr-grapheme-clusters.tsv") {
            let fields = line.split(separator: "\t").map(String.init)
            let boundaries = grapheme.segment(fields[0])
            let got = zip(boundaries, boundaries.dropFirst()).map { String(fields[0][$0..<$1]) }.joined(separator: "÷")
            if got == fields[1] { same += 1 } else { wrong.append("\(fields[0]): \(got) | CLDR \(fields[1])") }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(10))")
        #expect(same == golden("cldr-grapheme-clusters.tsv").count)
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
            let locale = String(icuLocale.split(separator: "@")[0]).replacingOccurrences(of: "_", with: "-")
            guard let value = text(f[2]) else { counts["surrogate", default: 0] += 1; continue }
            // Japanese phrases (lw=phrase) in Han or kana: ICU4C's MlBreakEngine (a model of its own), not ported.
            if options.contains("lw=phrase") && value.unicodeScalars.contains(where: { (0x3040...0x30FF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }) {
                counts["phrase", default: 0] += 1; continue
            }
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
                // ss=standard: no break after the locale's abbreviations (overnight T7).
                if options.contains("ss=standard") {
                    let segmenter = full.sentenceAbbreviationSegmentation.segmenter(inLocaleIdentifier: locale, breaksAfterAbbreviations: false)
                    got = Array(zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatusesAfterAbbreviations(value)))
                } else {
                    let segmenter = full.sentenceSegmentation.segmenter(inLocaleIdentifier: locale)
                    got = Array(zip(utf16(value, segmenter.segment(value)), [0] + segmenter.ruleStatuses(value)))
                }
            }
            counts[String(kind), default: 0] += 1
            if got.map({ "\($0.0)/\($0.1)" }) != expected.map({ "\($0.0)/\($0.1)" }) && wrong.count < 20 {
                wrong.append("\(kind) \(icuLocale) \(f[2].prefix(60)): \(got.map { "\($0.0)/\($0.1)" }.joined(separator: " ")) | ICU4C \(f[3])")
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(8).joined(separator: "\n"))")
        // Left out: 7 texts with a lone surrogate, 33 line texts of Japanese phrases
        // (lw=phrase: ICU4C's MlBreakEngine). The texts with dictionaries run since overnight T6: Thai, Lao, Khmer, Burmese
        // 28 word and 30 line (step 1), Han and kana 43 word and 26 line (step 2). The 5 sentence texts with ss=standard run
        // since overnight T7.
        #expect(counts["char"] == 276 && counts["word"] == 133 && counts["sent"] == 41 && counts["line"] == 200 && counts["phrase"] == 33
                && counts["surrogate"] == 7, "\(counts)")
    }

    /// ss=standard where the text ends inside a longer abbreviation (the code review of 2026-12-02): ICU4C 80's boundaries
    /// (BreakIterator::createSentenceInstance of "en@ss=standard"). Its forward walk counts a text that ends inside
    /// "Ph.D." as the abbreviation.
    @Test func abbreviationAtTheEndOfTheText() {
        let segmenter = full.sentenceAbbreviationSegmentation.segmenter(inLocaleIdentifier: "en", breaksAfterAbbreviations: false)
        for (text, expected) in [("He is a Ph.D", [0, 12]), ("He is a Ph.D. Then", [0, 14, 18]), ("He is a Ph.", [0, 11]),
                                 ("He is a Ph.Dx", [0, 13]), ("I saw Mr. Smith", [0, 15])] {
            #expect(utf16(text, segmenter.segment(text)) == expected, "\(text)")
        }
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

/// More tests of ICU4C's rbbitst.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values. The
/// positions are UTF-16 offsets, as in ICU4C.
@Suite struct RBBITestMore {
    private let word = full.wordSegmentation.segmenter(inLocaleIdentifier: "en")

    @Test func TestEndBehaviour() {
        let text = "boo."
        #expect(utf16(text, word.segment(text)) == [0, 3, 4])
    }

    /// A soft hyphen after the period: the sentence ends after the space (6), then at the end (10).
    @Test func TestBug5775() {
        let text = "One.\u{AD} Two."
        #expect(utf16(text, full.sentenceSegmentation.segmenter(inLocaleIdentifier: "en").segment(text)) == [0, 6, 10])
    }

    @Test func TestBug13447() {
        let text = "1234"
        let segments = word.segments(text)
        #expect(segments.count == 1 && segments.first?.type == .number)
        #expect(utf16(text, word.segment(text)) == [0, 4])
    }

    /// A number of 1,000,000 digits with spaces among its first 20 characters: no boundary 5 before its end, without
    /// taking long.
    @Test func TestBug13692() {
        var scalars = [Unicode.Scalar](repeating: "3", count: 1_000_000)
        for i in stride(from: 0, to: 20, by: 2) { scalars[i] = " " }
        let text = String(String.UnicodeScalarView(scalars))
        let boundaries = utf16(text, word.segment(text))
        #expect(!boundaries.contains(1_000_000 - 5))
        #expect(boundaries.last == 1_000_000)
    }

    /// Every emoji sequence of ICU4C's test/testdata/emoji-test.txt: no grapheme, word or line boundary inside it (en).
    @Test func TestEmoji() throws {
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/test/testdata/emoji-test.txt"
        let file = try String(contentsOfFile: path, encoding: .utf8)
        let line = full.lineSegmentation.segmenter(inLocaleIdentifier: "en")
        var checked = 0, failures = 0
        for row in file.split(separator: "\n") {
            let field = row.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)[0].trimmingCharacters(in: .whitespaces)
            guard let first = field.unicodeScalars.first, first.properties.isASCIIHexDigit, row.contains(";") else { continue }
            guard let emoji = text(field[...]) else { continue }
            checked += 1
            let whole = [0, emoji.utf16.count]
            for (name, boundaries) in [("char", grapheme.segment(emoji)), ("word", word.segment(emoji)), ("line", line.segment(emoji))]
            where utf16(emoji, boundaries) != whole {
                failures += 1
                if failures <= 5 { Issue.record("\(field): \(name) \(utf16(emoji, boundaries))") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked == 3377, "\(checked)")  // the lines of the file
    }
}

/// rbbitst.cpp's TestWordBreaks, TestLineBreaks and TestSentBreaks: ICU4C compares its en break iterators with the test's
/// reference implementations (the monkeys) on fixed texts; here the boundaries of the same texts are compared with
/// ICU4C's (Tests/Golden/rbbitst-break-lists.tsv, from Verification/rbbitst_break_lists.sh). A text with a lone surrogate
/// is left out (a Swift string cannot hold one).
@Suite struct RBBITestBreakLists {
    private func check(_ test: String, _ segment: (String) -> [String.Index]) throws {
        let golden = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/rbbitst-break-lists.tsv", encoding: .utf8)
        var checked = 0, skipped = 0
        for row in golden.split(separator: "\n") where row.hasPrefix("rbbitst.cpp:\(test)\t") {
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            let units = fields[1].split(separator: " ").map { UInt16($0, radix: 16)! }
            guard let text = String(validating: units, as: UTF16.self) else { skipped += 1; continue }
            checked += 1
            let expected = fields[2].split(separator: " ").map { Int($0)! }
            #expect(utf16(text, segment(text)) == expected, "\(fields[1])")
        }
        #expect(checked > 0, "\(test): \(checked) checked, \(skipped) with a lone surrogate")
    }

    @Test func TestWordBreaks() throws { try check("TestWordBreaks", full.wordSegmentation.segmenter(inLocaleIdentifier: "en").segment) }
    @Test func TestLineBreaks() throws { try check("TestLineBreaks", full.lineSegmentation.segmenter(inLocaleIdentifier: "en").segment) }
    @Test func TestSentBreaks() throws { try check("TestSentBreaks", full.sentenceSegmentation.segmenter(inLocaleIdentifier: "en").segment) }
}

/// rbbitst.cpp's TestMonkey: ICU4C compares its break iterators with the test's reference implementations of UAX #29 and
/// UAX #14 (the monkeys) on random texts. Here random texts made the way the monkeys make theirs (each character a random
/// member of a random class of the break properties; Verification/segment_monkey_texts.py, without the dictionary scripts)
/// are compared with ICU4C's boundaries and rule statuses in en (Tests/Golden/segment-monkey-icu4c.txt, written by
/// Scripts/verify-icu4c.sh segmentation).
@Suite struct RBBIMonkeyTest {
    /// A line of the texts file: "\n", "\r", "\t" are escapes, read by scalars.
    private func unescape(_ line: Substring) -> String {
        var out = String.UnicodeScalarView(), escaped = false
        for c in line.unicodeScalars {
            if escaped {
                switch c {
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                default: out.append("\\"); out.append(c)
                }
                escaped = false
            } else if c == "\\" { escaped = true } else { out.append(c) }
        }
        if escaped { out.append("\\") }
        return String(out)
    }

    @Test func TestMonkey() throws {
        let texts = try String(contentsOfFile: LoadedData.checkout + "/Verification/segment-monkey-texts.txt", encoding: .utf8).split(separator: "\n").map(unescape)
        let golden = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/segment-monkey-icu4c.txt", encoding: .utf8).split(separator: "\n")
        let word = full.wordSegmentation.segmenter(inLocaleIdentifier: "en"), sentence = full.sentenceSegmentation.segmenter(inLocaleIdentifier: "en")
        let line = full.lineSegmentation.segmenter(inLocaleIdentifier: "en")
        var checked = 0, failures = 0
        for row in golden {
            let f = row.split(separator: "\t", omittingEmptySubsequences: false)
            let text = texts[Int(f[2])! - 1]
            let made: String
            switch f[1] {
            case "grapheme": made = utf16(text, grapheme.segment(text)).map(String.init).joined(separator: " ")
            case "word": made = zip(utf16(text, word.segment(text)), [0] + word.ruleStatuses(text)).map { "\($0)/\($1)" }.joined(separator: " ")
            case "sentence": made = utf16(text, sentence.segment(text)).map(String.init).joined(separator: " ")
            default: made = zip(utf16(text, line.segment(text)), [0] + line.ruleStatuses(text)).map { "\($0)/\($1)" }.joined(separator: " ")
            }
            checked += 1
            if made != f[3] {
                failures += 1
                if failures <= 5 { Issue.record("\(f[1]) \(f[2]): \(made) / ICU4C \(f[3])") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked == 8004, "\(checked)")
    }
}

// ICU4C's conformance test of normalization (test/intltest/normconf.cpp) on the module Normalization, with Unicode's
// NormalizationTest.txt of ICU4C 80 (Unicode 18.0, copied to Tests/Golden). Not built: TestConformance32 (the
// normalization of Unicode 3.2, for IDNA2003). The comparison of every code point with ICU4C's Normalizer2:
// Scripts/verify-icu4c.sh normalization.

import Testing
import Core
import Normalization
import UnicodeSets
import UnicodeProperties
import DataKit
import TestSupport
import UnicodePropertySource

private let nfc = full.canonicalNormalization.composingNormalizer()
private let nfd = full.canonicalNormalization.decomposingNormalizer()
private let nfkc = full.compatibilityNormalization.composingNormalizer()
private let nfkd = full.compatibilityNormalization.decomposingNormalizer()

/// A field of NormalizationTest.txt: code points in hexadecimal, separated by spaces.
private func text(_ field: Substring) -> String {
    var scalars = String.UnicodeScalarView()
    for part in field.split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(part, radix: 16)!)!) }
    return String(scalars)
}

private func scalars(_ text: String) -> String { text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ") }

/// The same code points. Not `==`: Swift compares strings by canonical equivalence, so NFC and NFD of a text are "equal".
private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

/// checkConformance of normconf.cpp: the 5 columns c1..c5 against the 4 forms, and isNormalized.
private func check(_ c: [String], _ line: Substring, _ wrong: inout [String]) {
    func expect(_ form: String, _ got: String, _ want: String) {
        if !same(got, want) && wrong.count < 40 { wrong.append("\(line) \(form): \(scalars(got))") }
    }
    for i in 0..<3 {
        expect("NFC(c\(i + 1))", nfc.normalize(c[i]), c[1])
        expect("NFD(c\(i + 1))", nfd.normalize(c[i]), c[2])
    }
    for i in 3..<5 {
        expect("NFC(c\(i + 1))", nfc.normalize(c[i]), c[3])
        expect("NFD(c\(i + 1))", nfd.normalize(c[i]), c[4])
    }
    for i in 0..<5 {
        expect("NFKC(c\(i + 1))", nfkc.normalize(c[i]), c[3])
        expect("NFKD(c\(i + 1))", nfkd.normalize(c[i]), c[4])
    }
    if !nfc.isNormalized(c[1]) || !nfd.isNormalized(c[2]) || !nfkc.isNormalized(c[3]) || !nfkd.isNormalized(c[4]) {
        if wrong.count < 40 { wrong.append("\(line) isNormalized") }
    }
}

@Suite struct NormalizerConformanceTests {
    /// TestConformance: every line of NormalizationTest.txt; and every code point that is not in Part 1 is the same in all
    /// 4 forms.
    @Test func TestConformance() {
        var wrong: [String] = [], lines = 0, inPart1 = false
        var part1 = Set<UInt32>()
        for line in golden("NormalizationTest.txt") {
            if line.hasPrefix("@Part") { inPart1 = line.hasPrefix("@Part1"); continue }
            let data = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
            guard !data.allSatisfy({ $0 == " " }) else { continue }
            let fields = data.split(separator: ";", omittingEmptySubsequences: false)
            let c = (0..<5).map { text(fields[$0]) }
            if inPart1, let only = c[0].unicodeScalars.first, c[0].unicodeScalars.count == 1 { part1.insert(only.value) }
            check(c, line, &wrong)
            lines += 1
        }
        #expect(lines > 20000)
        var unchanged = 0
        for value in UInt32(0)...0x10FFFF where !part1.contains(value) {
            guard let scalar = Unicode.Scalar(value) else { continue }
            let one = String(scalar)
            if !same(nfc.normalize(one), one) || !same(nfd.normalize(one), one) || !same(nfkc.normalize(one), one) || !same(nfkd.normalize(one), one) {
                if wrong.count < 40 { wrong.append("U+\(String(value, radix: 16)) is not in Part 1 and changes") }
            } else {
                unchanged += 1
            }
        }
        #expect(unchanged > 1_000_000)
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(10))")
    }

    /// TestCase6: U+0385 GREEK DIALYTIKA TONOS.
    @Test func TestCase6() {
        var wrong: [String] = []
        let line: Substring = "0385;0385;00A8 0301;0020 0308 0301;0020 0308 0301;"
        let fields = line.split(separator: ";", omittingEmptySubsequences: false)
        check((0..<5).map { text(fields[$0]) }, line, &wrong)
        #expect(wrong.isEmpty, "\(wrong)")
    }
}

/// The tests of ICU4C's test/intltest/tstnorm.cpp that normalize a text (their staticTest half; ICU4C's iterating
/// Normalizer, compare, concatenate, FCD, custom data and edits are not built). The tables canonTests, compatTests and
/// hangulCanon are taken out by Verification/tstnorm_cases.py (Tests/Golden/tstnorm-cases.tsv).
@Suite struct NormalizationBasicTests {
    /// The rows of a table: (source, decomposition, composition).
    func table(_ name: String) -> [(String, String, String)] {
        golden("tstnorm-cases.tsv").compactMap { line in
            let f = line.split(separator: "\t", omittingEmptySubsequences: false)
            return f[0] == name ? (text(f[2]), text(f[3]), text(f[4])) : nil
        }
    }

    func check(_ rows: [(String, String, String)], _ normalize: (String) -> String, _ column: Int, _ count: Int) {
        #expect(rows.count == count)
        for row in rows {
            let want = column == 1 ? row.1 : row.2
            #expect(same(normalize(row.0), want), "\(scalars(row.0)) -> \(scalars(normalize(row.0))), want \(scalars(want))")
        }
    }

    @Test func TestDecomp() { check(table("canonTests"), nfd.normalize, 1, 24) }
    @Test func TestCompatDecomp() { check(table("compatTests"), nfkd.normalize, 1, 11) }
    @Test func TestCanonCompose() { check(table("canonTests"), nfc.normalize, 2, 24) }
    @Test func TestCompatCompose() { check(table("compatTests"), nfkc.normalize, 2, 11) }
    @Test func TestHangulDecomp() { check(table("hangulCanon"), nfd.normalize, 1, 2) }
    @Test func TestHangulCompose() { check(table("hangulCanon"), nfc.normalize, 2, 2) }

    @Test func TestTibetan() {
        #expect(same(nfd.normalize("\u{0F77}"), "\u{0F77}"))
        #expect(same(nfkd.normalize("\u{0F77}"), "\u{0FB2}\u{0F71}\u{0F80}"))
        #expect(same(nfc.normalize("\u{0FB2}\u{0F71}\u{0F80}"), "\u{0FB2}\u{0F71}\u{0F80}"))
        #expect(same(nfkc.normalize("\u{0FB2}\u{0F71}\u{0F80}"), "\u{0FB2}\u{0F71}\u{0F80}"))
    }

    /// A composition exclusion does not come back: NFC(NFKD(c)) is not c.
    @Test func TestCompositionExclusion() {
        let excluded: [UInt32] = [0x0340, 0x0341, 0x0343, 0x0344, 0x0374, 0x037E, 0x0387, 0x0958, 0x0959, 0x095A, 0x095B, 0x095C,
            0x095D, 0x095E, 0x095F, 0x09DC, 0x09DD, 0x09DF, 0x0A33, 0x0A36, 0x0A59, 0x0A5A, 0x0A5B, 0x0A5E, 0x0B5C, 0x0B5D, 0x0F43,
            0x0F4D, 0x0F52, 0x0F57, 0x0F5C, 0x0F69, 0x0F73, 0x0F75, 0x0F76, 0x0F78, 0x0F81, 0x0F93, 0x0F9D, 0x0FA2, 0x0FA7, 0x0FAC,
            0x0FB9, 0x1F71, 0x1F73, 0x1F75, 0x1F77, 0x1F79, 0x1F7B, 0x1F7D, 0x1FBB, 0x1FBE, 0x1FC9, 0x1FCB, 0x1FD3, 0x1FDB, 0x1FE3,
            0x1FEB, 0x1FEE, 0x1FEF, 0x1FF9, 0x1FFB, 0x1FFD, 0x2000, 0x2001, 0x2126, 0x212A, 0x212B, 0x2329, 0x232A, 0xF900, 0xFA10,
            0xFA12, 0xFA15, 0xFA20, 0xFA22, 0xFA25, 0xFA26, 0xFA2A, 0xFB1F, 0xFB2A, 0xFB2B, 0xFB2C, 0xFB2D, 0xFB2E, 0xFB2F, 0xFB30,
            0xFB31, 0xFB32, 0xFB33, 0xFB34, 0xFB35, 0xFB36, 0xFB38, 0xFB39, 0xFB3A, 0xFB3B, 0xFB3C, 0xFB3E, 0xFB40, 0xFB41, 0xFB43,
            0xFB44, 0xFB46, 0xFB47, 0xFB48, 0xFB49, 0xFB4A, 0xFB4B, 0xFB4C, 0xFB4D, 0xFB4E]
        for value in excluded {
            let a = String(Unicode.Scalar(value)!)
            #expect(!same(nfc.normalize(nfkd.normalize(a)), a), "U+\(String(value, radix: 16))")
        }
    }

    /// TestZeroIndex: the texts (not the index mapping). Each row: the source, its NFC, its NFD.
    @Test func TestZeroIndex() {
        let data = ["A\u{0316}\u{0300}", "\u{00C0}\u{0316}", "A\u{0316}\u{0300}",
                    "A\u{0300}\u{0316}", "\u{00C0}\u{0316}", "A\u{0316}\u{0300}",
                    "A\u{0327}\u{0300}", "\u{00C0}\u{0327}", "A\u{0327}\u{0300}",
                    "c\u{0321}\u{0327}", "c\u{0321}\u{0327}", "c\u{0321}\u{0327}",
                    "c\u{0327}\u{0321}", "\u{00E7}\u{0321}", "c\u{0327}\u{0321}"]
        for i in stride(from: 0, to: data.count, by: 3) {
            #expect(scalars(nfc.normalize(data[i])) == scalars(data[i + 1]), "NFC \(scalars(data[i]))")
            #expect(scalars(nfd.normalize(data[i])) == scalars(data[i + 2]), "NFD \(scalars(data[i]))")
        }
    }

    @Test func TestVerisign() {
        let data = [("\u{05B8}\u{05B9}\u{05B1}\u{0591}\u{05C3}\u{05B0}\u{05AC}\u{059F}", "\u{05B1}\u{05B8}\u{05B9}\u{0591}\u{05C3}\u{05B0}\u{05AC}\u{059F}"),
                    ("\u{0592}\u{05B7}\u{05BC}\u{05A5}\u{05B0}\u{05C0}\u{05C4}\u{05AD}", "\u{05B0}\u{05B7}\u{05BC}\u{05A5}\u{0592}\u{05C0}\u{05AD}\u{05C4}")]
        for (source, want) in data {
            #expect(scalars(nfd.normalize(source)) == scalars(want))
            #expect(scalars(nfc.normalize(source)) == scalars(want))
        }
    }

    /// A Hangul LV syllable does not compose with U+11A7, which is not a trailing jamo of a syllable.
    @Test func TestComposeJamoTBase() {
        let source = "\u{1100}\u{1161}\u{11A7}\u{1100}\u{314F}\u{11A7}\u{AC00}\u{11A7}"
        let want = "\u{AC00}\u{11A7}\u{AC00}\u{11A7}\u{AC00}\u{11A7}"
        #expect(scalars(nfkc.normalize(source)) == scalars(want))
        #expect(!nfkc.isNormalized(source))
        #expect(nfkc.isNormalized(nfkc.normalize(source)))
    }

    /// TestComposeBoundaryAfter: the text (hasBoundaryAfter is not built).
    @Test func TestComposeBoundaryAfter() {
        #expect(scalars(nfkc.normalize("\u{02DA}\u{0339} \u{FB2C}\u{05B6}")) == scalars(" \u{0339}\u{030A} \u{05E9}\u{05B6}\u{05BC}\u{05C1}"))
    }
}

/// ICU4C's tests of the quick check (test/cintltst/cnormtst.c: TestQuickCheckResultNO, TestQuickCheckResultYES,
/// TestQuickCheckResultMAYBE; decision 170). TestQuickCheckStringResult's texts are compared with ICU4C in
/// Scripts/verify-icu4c.sh normalization, with the quick check of every code point and of NormalizationTest.txt's texts.
struct QuickCheckTests {
    private func check(_ values: [UInt32], _ form: (String) -> QuickCheckResult, _ want: QuickCheckResult, _ name: String) {
        for value in values {
            #expect(form(String(Unicode.Scalar(value)!)) == want, "\(name) U+\(String(value, radix: 16, uppercase: true))")
        }
    }

    @Test func resultNo() {
        check([0x00C5, 0x0407, 0x1E00, 0x1F57, 0x220C, 0x30AE, 0xAC00, 0xD7A3, 0xFB36, 0xFB4E], nfd.quickCheck, .no, "NFD")
        check([0x0340, 0x0F93, 0x1F77, 0x1FBB, 0x1FEB, 0x2000, 0x232A, 0xF900, 0xFA1E, 0xFB4E], nfc.quickCheck, .no, "NFC")
        check([0x00A0, 0x02E4, 0x1FDB, 0x24EA, 0x32FE, 0xAC00, 0xFB4E, 0xFA10, 0xFF3F, 0xFA2D], nfkd.quickCheck, .no, "NFKD")
        check([0x00A0, 0x017F, 0x2000, 0x24EA, 0x32FE, 0x33FE, 0xFB4E, 0xFA10, 0xFF3F, 0xFA2D], nfkc.quickCheck, .no, "NFKC")
    }

    @Test func resultYes() {
        let low = Array(UInt32(0)..<0xA0)
        for (form, name) in [(nfd.quickCheck, "NFD"), (nfc.quickCheck, "NFC"), (nfkd.quickCheck, "NFKD"), (nfkc.quickCheck, "NFKC")] as [((String) -> QuickCheckResult, String)] {
            check(low, form, .yes, name)
        }
        check([0x00C6, 0x017F, 0x0F74, 0x1000, 0x1E9A, 0x2261, 0x3075, 0x4000, 0x5000, 0xF000], nfd.quickCheck, .yes, "NFD")
        check([0x0400, 0x0540, 0x0901, 0x1000, 0x1500, 0x1E9A, 0x3000, 0x4000, 0x5000, 0xF000], nfc.quickCheck, .yes, "NFC")
        check([0x00AB, 0x02A0, 0x1000, 0x1027, 0x2FFB, 0x3FFF, 0x4FFF, 0xA000, 0xF000, 0xFA27], nfkd.quickCheck, .yes, "NFKD")
        check([0x00B0, 0x0100, 0x0200, 0x0A02, 0x1000, 0x2010, 0x3030, 0x4000, 0xA000, 0xFA0E], nfkc.quickCheck, .yes, "NFKC")
    }

    @Test func resultMaybe() {
        check([0x0306, 0x0654, 0x0BBE, 0x102E, 0x1161, 0x116A, 0x1173, 0x1175, 0x3099, 0x309A], nfc.quickCheck, .maybe, "NFC")
        check([0x0300, 0x0654, 0x0655, 0x09D7, 0x0B3E, 0x0DCF, 0x0DDF, 0x102E, 0x11A8, 0x3099], nfkc.quickCheck, .maybe, "NFKC")
    }
}

/// ICU4C's test of the FCD check (test/cintltst/cnormtst.c: TestCheckFCD; decision 171), with FCDNormalizer. Its random
/// strings come from a fixed generator here (ICU4C seeds rand() with the time): 1,000 strings of 19 characters, whose FCD
/// check must say yes exactly when the NFD of each character, one after the other, is the NFD of the string.
struct FCDTests {
    private let fcd = full.canonicalNormalization.fcdNormalizer()

    private func text(_ values: [UInt32]) -> String {
        var scalars = String.UnicodeScalarView()
        for value in values { scalars.append(Unicode.Scalar(value)!) }
        return String(scalars)
    }

    @Test func checkFCD() {
        #expect(fcd.quickCheck(text([0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A])) == .yes)
        #expect(fcd.quickCheck(text([0x0001, 0x0002, 0x02EA, 0x03EB, 0x0300, 0x0301, 0x02B9, 0x0314, 0x0315, 0x0316])) == .no)
        #expect(fcd.quickCheck(text([0x0030, 0x0040, 0x0440, 0x056D, 0x064F, 0x06E7, 0x0050, 0x0730, 0x09EE, 0x1E10])) == .yes)
        let data: [([UInt32], QuickCheckResult)] = [([0x0061, 0x030A, 0x1E05, 0x0302], .yes), ([0x0061, 0x030A, 0x00E2, 0x0323], .no),
                                                    ([0x0061, 0x0323, 0x00E2, 0x0323], .no), ([0x0061, 0x0323, 0x1E05, 0x0302], .yes)]
        for (values, want) in data { #expect(fcd.quickCheck(text(values)) == want, "\(values)") }
    }

    @Test func randomStrings() {
        let characters: [UInt32] = [0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a,
                                    0xe0, 0xe1, 0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea,
                                    0x0300, 0x0301, 0x0302, 0x0303, 0x0304, 0x0305, 0x0306, 0x0307, 0x0308, 0x0309, 0x030a,
                                    0x0320, 0x0321, 0x0322, 0x0323, 0x0324, 0x0325, 0x0326, 0x0327, 0x0328, 0x0329, 0x032a,
                                    0x1e00, 0x1e01, 0x1e02, 0x1e03, 0x1e04, 0x1e05, 0x1e06, 0x1e07, 0x1e08, 0x1e09, 0x1e0a]
        var state: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int(state >> 33) % characters.count
        }
        for _ in 0..<1000 {
            let values = (0..<19).map { _ in characters[next()] }
            let pieces = values.map { nfd.normalize(text([$0])) }.joined()
            let whole = nfd.normalize(text(values))
            let want: QuickCheckResult = pieces.unicodeScalars.elementsEqual(whole.unicodeScalars) ? .yes : .no
            #expect(fcd.quickCheck(text(values)) == want, "\(values)")
            // A text in FCD stays as it is; another becomes FCD.
            let made = fcd.normalize(text(values))
            #expect(fcd.isNormalized(made))
            if want == .yes { #expect(made.unicodeScalars.elementsEqual(text(values).unicodeScalars)) }
        }
    }
}

/// tstnorm.cpp's TestSkippable (the fallback of the run, 2026-11-25): the NF*_Inert sets equal the sets ICU4C's
/// initExpectedSkippables derives from the quick-check properties, ccc and the Hangul syllable type, with the NFC
/// characters taken out that combine with a following NFC_QC=Maybe character.
@Suite struct BasicNormalizerTest {
    @Test func TestSkippable() throws {
        let source = PropertySource(Registry.propertyKinds.map { row in
            let (table, locales) = full.table(row.kind)
            return (row.property, row.code, row.kind, row.type, table, locales)
        })
        func set(_ pattern: String) throws -> UnicodeSet { try UnicodeSet(pattern: pattern, properties: source) }
        let row = Registry.propertyKinds.first { $0.kind == "properties/tccc" }!
        let (table, locales) = full.table(row.kind)
        let tccc = CodePointMap(table, locales, kind: row.code, name: row.kind, property: row.property)
        let cccRow = Registry.propertyKinds.first { $0.kind == "properties/ccc" }!
        let (cccTable, cccLocales) = full.table(cccRow.kind)
        let ccc = CodePointMap(cccTable, cccLocales, kind: cccRow.code, name: cccRow.kind, property: cccRow.property)

        var expectedNFC = try set("[[:NFC_QC=Yes:]&[:ccc=0:]-[:HST=LV:]]"), expectedNFKC = try set("[[:NFKC_QC=Yes:]&[:ccc=0:]-[:HST=LV:]]")
        let combineBack = try set("[:NFC_QC=Maybe:]").ranges.flatMap { $0 }.map { ($0, ccc.value($0)) }
        let unsure = expectedNFC.subtracting(try set("[[:C:][:Unified_Ideograph:][:HST=LVT:]]"))
        for range in unsure.ranges {
            for c in range {
                let first = String(Unicode.Scalar(c)!)
                let trailing = tccc.value(c)
                for (c2, cc2) in combineBack where trailing == 0 || cc2 != 0 {
                    if !nfc.isNormalized(first + String(Unicode.Scalar(c2)!)) {
                        expectedNFC.subtract(UnicodeSet(c...c))
                        expectedNFKC.subtract(UnicodeSet(c...c))
                        break
                    }
                }
            }
        }
        let cases = [("NFD", "[:NFD_Inert:]", try set("[[:NFD_QC=Yes:]&[:ccc=0:]]")), ("NFKD", "[:NFKD_Inert:]", try set("[[:NFKD_QC=Yes:]&[:ccc=0:]]")),
                     ("NFC", "[:NFC_Inert:]", expectedNFC), ("NFKC", "[:NFKC_Inert:]", expectedNFKC)]
        for (name, pattern, expected) in cases {
            let skip = try set(pattern)
            #expect(skip.ranges == expected.ranges, "\(name): skip-expect \(skip.subtracting(expected).ranges.prefix(5)), expect-skip \(expected.subtracting(skip).ranges.prefix(5))")
        }
    }
}

/// ICU4X's normalizer tests (components/normalizer/tests/tests.rs, ICU4X at d39c574): the texts of test_nfd_basic,
/// test_nfkd_basic, test_nfc_basic, test_nfkc_basic, test_accented_digraph and test_ddd. The rest of the file tests
/// ICU4X's Rust API (UTF-8 and UTF-16 errors, owned forms) or NormalizationTest.txt, which NormalizationConformance runs.
@Suite struct ICU4XNormalizerTests {
    @Test func basic() {
        let cases: [(String, String, String)] = [
        ("nfd", "\u{E4}", "a\u{308}"),
        ("nfd", "\u{C4}", "A\u{308}"),
        ("nfd", "\u{1EC7}", "e\u{323}\u{302}"),
        ("nfd", "\u{1EC6}", "E\u{323}\u{302}"),
        ("nfd", "\u{1D15E}", "\u{1D157}\u{1D165}"),
        ("nfd", "\u{2126}", "\u{3A9}"),
        ("nfd", "\u{FF8D}\u{FF9E}", "\u{FF8D}\u{FF9E}"),
        ("nfd", "\u{FF8D}\u{FF9F}", "\u{FF8D}\u{FF9F}"),
        ("nfd", "\u{FB01}", "\u{FB01}"),
        ("nfd", "\u{FDFA}", "\u{FDFA}"),
        ("nfd", "\u{320E}", "\u{320E}"),
        ("nfd", "\u{345}", "\u{345}"),
        ("nfkd", "\u{E4}", "a\u{308}"),
        ("nfkd", "\u{C4}", "A\u{308}"),
        ("nfkd", "\u{1EC7}", "e\u{323}\u{302}"),
        ("nfkd", "\u{1EC6}", "E\u{323}\u{302}"),
        ("nfkd", "\u{1D15E}", "\u{1D157}\u{1D165}"),
        ("nfkd", "\u{2126}", "\u{3A9}"),
        ("nfkd", "\u{FF8D}\u{FF9E}", "\u{30D8}\u{3099}"),
        ("nfkd", "\u{FF8D}\u{FF9F}", "\u{30D8}\u{309A}"),
        ("nfkd", "\u{FB01}", "fi"),
        ("nfkd", "\u{FDFA}", "\u{635}\u{644}\u{649} \u{627}\u{644}\u{644}\u{647} \u{639}\u{644}\u{64A}\u{647} \u{648}\u{633}\u{644}\u{645}"),
        ("nfkd", "\u{320E}", "(\u{1100}\u{1161})"),
        ("nfkd", "\u{345}", "\u{345}"),
        ("nfc", "a\u{308}", "\u{E4}"),
        ("nfc", "A\u{308}", "\u{C4}"),
        ("nfc", "e\u{323}\u{302}", "\u{1EC7}"),
        ("nfc", "E\u{323}\u{302}", "\u{1EC6}"),
        ("nfc", "\u{1D15E}", "\u{1D157}\u{1D165}"),
        ("nfc", "\u{2126}", "\u{3A9}"),
        ("nfc", "\u{FF8D}\u{FF9E}", "\u{FF8D}\u{FF9E}"),
        ("nfc", "\u{FF8D}\u{FF9F}", "\u{FF8D}\u{FF9F}"),
        ("nfc", "\u{FB01}", "\u{FB01}"),
        ("nfc", "\u{FDFA}", "\u{FDFA}"),
        ("nfc", "\u{320E}", "\u{320E}"),
        ("nfc", "\u{345}", "\u{345}"),
        ("nfkc", "a\u{308}", "\u{E4}"),
        ("nfkc", "A\u{308}", "\u{C4}"),
        ("nfkc", "e\u{323}\u{302}", "\u{1EC7}"),
        ("nfkc", "E\u{323}\u{302}", "\u{1EC6}"),
        ("nfkc", "\u{1D15E}", "\u{1D157}\u{1D165}"),
        ("nfkc", "\u{2126}", "\u{3A9}"),
        ("nfkc", "\u{FF8D}\u{FF9E}", "\u{30D9}"),
        ("nfkc", "\u{FF8D}\u{FF9F}", "\u{30DA}"),
        ("nfkc", "\u{FB01}", "fi"),
        ("nfkc", "\u{FDFA}", "\u{635}\u{644}\u{649} \u{627}\u{644}\u{644}\u{647} \u{639}\u{644}\u{64A}\u{647} \u{648}\u{633}\u{644}\u{645}"),
        ("nfkc", "\u{320E}", "(\u{AC00})"),
        ("nfkc", "\u{345}", "\u{345}"),
        ("nfkd", "\u{1C4}\u{323}", "DZ\u{323}\u{30C}"),
        ("nfkd", "DZ\u{30C}\u{323}", "DZ\u{323}\u{30C}"),
        ("nfd", "\u{DDD}\u{334}", "\u{DD9}\u{DCF}\u{334}\u{DCA}"),
        ]
        #expect(cases.count == 51)
        for (form, input, output) in cases {
            let made = form == "nfd" ? nfd.normalize(input) : form == "nfkd" ? nfkd.normalize(input) : form == "nfc" ? nfc.normalize(input) : nfkc.normalize(input)
            #expect(made.unicodeScalars.elementsEqual(output.unicodeScalars), "\(form) \(input.unicodeScalars.map { String($0.value, radix: 16) })")
        }
    }
}

// ICU4C's tests of the transliterator API (test/intltest/transapi.cpp), its errors (trnserr.cpp), compound
// transliterators (cpdtrtst.cpp) and the Jamo transliterators (jamotest.cpp), with ICU4C's names and expected values (the
// fallback of the run, 2026-11-25), on the module Transliteration. What is ICU4C's object API is left out: filters adopted
// as objects (here they are written in the identifier), compounds built from objects (here from identifiers), clones,
// toRules, display names, and the incremental API with positions and ranges (not built).

import Foundation
import Testing
import Core
import Transliteration
import UnicodeSets
import TestSupport

private func id(_ text: String, _ direction: TransliterationDirection = .forward) throws -> Transliterator {
    try Transliterator(text, direction: direction, data: full.transliterationData, properties: full.propertySource)
}

private func rules(_ text: String, _ direction: TransliterationDirection = .forward) throws -> Transliterator {
    try Transliterator(rules: text, direction: direction, data: full.transliterationData, properties: full.propertySource)
}

private func expect(_ t: Transliterator, _ source: String, _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) {
    let result = t.transliterate(source)
    #expect(Array(result.unicodeScalars) == Array(expected.unicodeScalars), "\(t.identifier): \(source) → \(result), expected \(expected)", sourceLocation: sourceLocation)
}

@Suite struct TransliteratorAPITest {
    @Test func TestgetInverse() throws {
        #expect(try id("Katakana-Latin").inverse().identifier == (try id("Latin-Katakana")).identifier)
        #expect(try id("Latin-Devanagari").inverse().identifier == (try id("Devanagari-Latin")).identifier)
        for (a, b) in [("Halfwidth-Fullwidth", "Fullwidth-Halfwidth"), ("Greek-Latin", "Latin-Greek"), ("Katakana-Latin", "Latin-Katakana"),
                       ("Cyrillic-Latin", "Latin-Cyrillic"), ("Devanagari-Latin", "Latin-Devanagari"), ("Any-Hex", "Hex-Any")] {
            #expect(try id(a).inverse().identifier == b)
        }
    }

    /// Every available identifier but Thai's makes a transliterator with that identifier (ICU4C's getAvailableIDs:
    /// work/verify/translit-ids.txt, written by Scripts/verify-icu4c.sh translit).
    @Test func TestgetID() throws {
        #expect(try id("Latin-Greek").identifier == "Latin-Greek")
        let ids = try String(contentsOfFile: LoadedData.checkout + "/work/verify/translit-ids.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        #expect(ids.count > 700)
        for identifier in ids where !identifier.contains("Thai") {
            #expect((try? id(identifier))?.identifier == identifier, "\(identifier)")
        }
    }

    @Test func TestTransliterate1() throws {
        let cases = [("Any-Hex", "hello", "\\u0068\\u0065\\u006C\\u006C\\u006F"), ("Hex-Any", "\\u0068\\u0065\\u006C\\u006C\\u006F", "hello"),
                     ("Latin-Devanagari", "bha\u{304}rata", "\u{92D}\u{93E}\u{930}\u{924}"),
                     ("Latin-Devanagari", "kra ksha khra gra cra dya dhya", "\u{915}\u{94D}\u{930} \u{915}\u{94D}\u{936} \u{916}\u{94D}\u{930} \u{917}\u{94D}\u{930} \u{91A}\u{94D}\u{930} \u{926}\u{94D}\u{92F} \u{927}\u{94D}\u{92F}"),
                     ("Devanagari-Latin", "\u{92D}\u{93E}\u{930}\u{924}", "bh\u{101}rata")]
        for (identifier, source, expected) in cases { expect(try id(identifier), source, expected) }
    }

    /// Any-Hex without a filter, and with ICU4C's 3 test filters (they skip a/A/c/C, e/l, o/w), written as identifiers.
    @Test func TestGetAdoptFilter() throws {
        let data = "ABCabcbbCBa"
        expect(try id("Any-Hex"), data, "\\u0041\\u0042\\u0043\\u0061\\u0062\\u0063\\u0062\\u0062\\u0043\\u0042\\u0061")
        expect(try id("[^aAcC]Any-Hex"), data, "A\\u0042Ca\\u0062c\\u0062\\u0062C\\u0042a")
        let el = try id("[^el]Any-Hex")
        expect(el, "heelloe", "\\u0068eell\\u006Fe")
        expect(el, "are well", "\\u0061\\u0072e\\u0020\\u0077ell")
        let ow = try id("[^ow]Any-Hex")
        expect(ow, "ho, wow!", "\\u0068o\\u002C\\u0020wow\\u0021")
        expect(ow, "owl", "ow\\u006C")
    }

    /// Any-Null leaves a text unchanged. (The limit it returns for a range, and finishTransliteration, are the
    /// incremental API.)
    @Test func TestNullTransliterator() throws {
        expect(try id("Any-Null"), "Transliterate using null transliterator", "Transliterate using null transliterator")
    }
}

@Suite struct TransliteratorErrorTest {
    /// A bogus identifier fails; the inverse of rules that have no registered inverse fails; malformed rules fail. (The
    /// out-of-bounds ranges and positions are the incremental API.)
    @Test func TestTransliteratorErrors() throws {
        #expect((try? id("LATINGREEK-GREEKLATIN")) == nil)
        let made = try Transliterator(rules: "zzz > Z; f <> ph", identifier: "Bogus-Latin", data: full.transliterationData, properties: full.propertySource)
        #expect((try? made.inverse()) == nil)
        #expect((try? rules("a } [b-g m-p ")) == nil)
    }

    @Test func TestUnicodeSetErrors() {
        #expect((try? UnicodeSet(pattern: "[[:L:]-[0x0300-0x0400]", properties: full.propertySource)) == nil)
    }

    /// Rules of control characters fail without a crash.
    @Test func test23365Initialization() {
        #expect((try? rules("\u{1C00}\u{0}\u{1}\u{1818}$\u{1818}+", .reverse)) == nil)
    }
}

@Suite struct CompoundTransliteratorTest {
    /// Latin-Hangul made in reverse (Jitterbug 914). (The constructors, copies and getCount are object API.)
    @Test func TestConstruction() throws {
        #expect(try id("Latin-Hangul", .reverse).identifier == "Hangul-Latin")
    }

    @Test func TestTransliterate() throws {
        let cases = [("Any-Hex;Hex-Any;Any-Hex", "hello", "\\u0068\\u0065\\u006C\\u006C\\u006F"), ("Any-Hex;Hex-Any", "hello! How are you?", "hello! How are you?"),
                     ("Latin-Cyrillic;Cyrillic-Latin", "a'b'k'd'e'f'g'h'i'j'Shch'shch'zh'h", "a'b'k'd'e'f'g'h'i'j'Shch'shch'zh'h"),
                     ("Latin-Greek;Greek-Latin", "ABGabgAKLMN", "ABGabgAKLMN"),
                     ("Hiragana-Katakana", "\u{3041}\u{308F}\u{3099}\u{306E}\u{304B}\u{3092}\u{3099}", "\u{30A1}\u{30F7}\u{30CE}\u{30AB}\u{30FA}"),
                     ("Hiragana-Katakana;Katakana-Hiragana", "\u{3041}\u{308F}\u{3099}\u{306E}\u{304B}\u{3051}", "\u{3041}\u{308F}\u{3099}\u{306E}\u{304B}\u{3051}"),
                     ("Katakana-Hiragana;Hiragana-Katakana", "\u{30A1}\u{30F7}\u{30CE}\u{30F5}\u{30F6}", "\u{30A1}\u{30F7}\u{30CE}\u{30AB}\u{30B1}"),
                     ("Latin-Katakana;Katakana-Latin", "vavivuvevohuzizuzonyinyunyasesuzezu", "vavivuvevohuzizuzonyinyunyasesuzezu")]
        for (identifier, source, expected) in cases { expect(try id(identifier), source, expected) }
    }
}

/// jamotest.cpp's rules from short names to jamo: "(Gi)" <> U+1100, ...
private let jamoNamesRules = "'(Gi)' <> \\u1100;'(GGi)' <> \\u1101;'(Ni)' <> \\u1102;'(Di)' <> \\u1103;'(DD)' <> \\u1104;'(R)' <> \\u1105;'(Mi)' <> \\u1106;'(Bi)' <> \\u1107;'(BB)' <> \\u1108;'(Si)' <> \\u1109;'(SSi)' <> \\u110A;'(IEUNG)' <> \\u110B;'(Ji)' <> \\u110C;'(JJ)' <> \\u110D;'(Ci)' <> \\u110E;'(Ki)' <> \\u110F;'(Ti)' <> \\u1110;'(Pi)' <> \\u1111;'(Hi)' <> \\u1112;'(A)' <> \\u1161;'(AE)' <> \\u1162;'(YA)' <> \\u1163;'(YAE)' <> \\u1164;'(EO)' <> \\u1165;'(E)' <> \\u1166;'(YEO)' <> \\u1167;'(YE)' <> \\u1168;'(O)' <> \\u1169;'(WA)' <> \\u116A;'(WAE)' <> \\u116B;'(OE)' <> \\u116C;'(YO)' <> \\u116D;'(U)' <> \\u116E;'(WEO)' <> \\u116F;'(WE)' <> \\u1170;'(WI)' <> \\u1171;'(YU)' <> \\u1172;'(EU)' <> \\u1173;'(YI)' <> \\u1174;'(I)' <> \\u1175;'(Gf)' <> \\u11A8;'(GGf)' <> \\u11A9;'(GS)' <> \\u11AA;'(Nf)' <> \\u11AB;'(NJ)' <> \\u11AC;'(NH)' <> \\u11AD;'(Df)' <> \\u11AE;'(L)' <> \\u11AF;'(LG)' <> \\u11B0;'(LM)' <> \\u11B1;'(LB)' <> \\u11B2;'(LS)' <> \\u11B3;'(LT)' <> \\u11B4;'(LP)' <> \\u11B5;'(LH)' <> \\u11B6;'(Mf)' <> \\u11B7;'(Bf)' <> \\u11B8;'(BS)' <> \\u11B9;'(Sf)' <> \\u11BA;'(SSf)' <> \\u11BB;'(NG)' <> \\u11BC;'(Jf)' <> \\u11BD;'(Cf)' <> \\u11BE;'(Kf)' <> \\u11BF;'(Tf)' <> \\u11C0;'(Pf)' <> \\u11C1;'(Hf)' <> \\u11C2;"

@Suite struct JamoTest {
    private func nameToJamo(_ names: String) throws -> String { try rules(jamoNamesRules).transliterate(names) }

    /// Latin-Jamo and its inverse on romanized Korean words: each case is the Latin, the jamo as names, and the Latin it
    /// gives back when not the same.
    @Test func TestJamo() throws {
        let latinJamo = try id("Latin-Jamo"), jamoLatin = try latinJamo.inverse()
        let cases: [(String, String, String?)] = [
            ("gach", "(Gi)(A)(Cf)", nil),
            ("geumhui", "(Gi)(EU)(Mf)(Hi)(YI)", nil),
            ("choe", "(Ci)(OE)", nil),
            ("wo", "(IEUNG)(WEO)", nil),
            ("Wonpil", "(IEUNG)(WEO)(Nf)(Pi)(I)(L)", "wonpil"),
            ("GIPPEUM", "(Gi)(I)(BB)(EU)(Mf)", "gippeum"),
            ("EUTTEUM", "(IEUNG)(EU)(DD)(EU)(Mf)", "eutteum"),
            ("KKOTNAE", "(GGi)(O)(Tf)(Ni)(AE)", "kkotnae"),
            ("gaga", "(Gi)(A)(Gi)(A)", nil),
            ("gag-a", "(Gi)(A)(Gf)(IEUNG)(A)", nil),
            ("gak-ka", "(Gi)(A)(Kf)(Ki)(A)", nil),
            ("gakka", "(Gi)(A)(GGi)(A)", nil),
            ("gakk-a", "(Gi)(A)(GGf)(IEUNG)(A)", nil),
            ("gakkka", "(Gi)(A)(GGf)(Ki)(A)", nil),
            ("gak-kka", "(Gi)(A)(Kf)(GGi)(A)", nil),
            ("bab", "(Bi)(A)(Bf)", nil),
            ("babb", "(Bi)(A)(Bf)(Bi)(EU)", "babbeu"),
            ("babbba", "(Bi)(A)(Bf)(Bi)(EU)(Bi)(A)", "babbeuba"),
            ("bagg", "(Bi)(A)(Gf)(Gi)(EU)", "baggeu"),
            ("baggga", "(Bi)(A)(Gf)(Gi)(EU)(Gi)(A)", "baggeuga"),
            ("kabsa", "(Ki)(A)(Bf)(Si)(A)", nil),
            ("kabska", "(Ki)(A)(BS)(Ki)(A)", nil),
            ("gabsbka", "(Gi)(A)(BS)(Bi)(EU)(Ki)(A)", "gabsbeuka"),
            ("gga", "(Gi)(EU)(Gi)(A)", "geuga"),
            ("bsa", "(Bi)(EU)(Si)(A)", "beusa"),
            ("agg", "(IEUNG)(A)(Gf)(Gi)(EU)", "aggeu"),
            ("agga", "(IEUNG)(A)(Gf)(Gi)(A)", nil),
            ("la", "(R)(A)", nil),
            ("bs", "(Bi)(EU)(Sf)", "beus"),
            ("kalgga", "(Ki)(A)(L)(Gi)(EU)(Gi)(A)", "kalgeuga"),
            ("karka", "(Ki)(A)(L)(Ki)(A)", "kalka")]
        for (latin, names, back) in cases {
            let jamo = try nameToJamo(names)
            expect(latinJamo, latin, jamo)
            expect(jamoLatin, jamo, back ?? latin)
        }
    }

    /// The Korean words of "What is Unicode": Hangul to jamo, Latin, jamo and Hangul again gives the word back.
    @Test func TestRealText() throws {
        let latinJamo = try id("Latin-Jamo"), jamoHangul = try id("NFC(NFD)")
        let roundTrip = [try jamoHangul.inverse(), try latinJamo.inverse(), latinJamo, jamoHangul]
        let words: [String] = [
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{C5D0}",
            "\u{B300}\u{D574}",
            "?",
            "\u{C5B4}\u{B5A4}",
            "\u{D50C}\u{B7AB}\u{D3FC},",
            "\u{C5B4}\u{B5A4}",
            "\u{D504}\u{B85C}\u{ADF8}\u{B7A8},",
            "\u{C5B4}\u{B5A4}",
            "\u{C5B8}\u{C5B4}\u{C5D0}\u{B3C4}",
            "\u{C0C1}\u{AD00}\u{C5C6}\u{C774}",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B294}",
            "\u{BAA8}\u{B4E0}",
            "\u{BB38}\u{C790}\u{C5D0}",
            "\u{B300}\u{D574}",
            "\u{ACE0}\u{C720}",
            "\u{BC88}\u{D638}\u{B97C}",
            "\u{C81C}\u{ACF5}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{AE30}\u{BCF8}\u{C801}\u{C73C}\u{B85C}",
            "\u{CEF4}\u{D4E8}\u{D130}\u{B294}",
            "\u{C22B}\u{C790}\u{B9CC}",
            "\u{CC98}\u{B9AC}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{AE00}\u{C790}\u{B098}",
            "\u{B2E4}\u{B978}",
            "\u{BB38}\u{C790}\u{C5D0}\u{B3C4}",
            "\u{C22B}\u{C790}\u{B97C}",
            "\u{C9C0}\u{C815}\u{D558}\u{C5EC}",
            "\u{C800}\u{C7A5}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{AC00}",
            "\u{AC1C}\u{BC1C}\u{B418}\u{AE30}",
            "\u{C804}\u{C5D0}\u{B294}",
            "\u{C774}\u{B7EC}\u{D55C}",
            "\u{C22B}\u{C790}\u{B97C}",
            "\u{C9C0}\u{C815}\u{D558}\u{AE30}",
            "\u{C704}\u{D574}",
            "\u{C218}\u{BC31}",
            "\u{AC00}\u{C9C0}\u{C758}",
            "\u{B2E4}\u{B978}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{C2DC}\u{C2A4}\u{D15C}\u{C744}",
            "\u{C0AC}\u{C6A9}\u{D588}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{B2E8}\u{C77C}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C73C}\u{B85C}\u{B294}",
            "\u{BAA8}\u{B4E0}",
            "\u{BB38}\u{C790}\u{B97C}",
            "\u{D3EC}\u{D568}\u{D560}",
            "\u{C218}",
            "\u{C5C6}\u{C5C8}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C608}\u{B97C}",
            "\u{B4E4}\u{C5B4}",
            "\u{C720}\u{B7FD}",
            "\u{C5F0}\u{D569}\u{C5D0}\u{C11C}\u{B9CC}",
            "\u{BCF4}\u{B354}\u{B77C}\u{B3C4}",
            "\u{BAA8}\u{B4E0}",
            "\u{AC01}",
            "\u{B098}\u{B77C}\u{BCC4}",
            "\u{C5B8}\u{C5B4}\u{B97C}",
            "\u{CC98}\u{B9AC}\u{D558}\u{B824}\u{BA74}",
            "\u{C5EC}\u{B7EC}",
            "\u{AC1C}\u{C758}",
            "\u{B2E4}\u{B978}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C774}",
            "\u{D544}\u{C694}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{C601}\u{C5B4}\u{C640}",
            "\u{AC19}\u{C740}",
            "\u{B2E8}\u{C77C}",
            "\u{C5B8}\u{C5B4}\u{C758}",
            "\u{ACBD}\u{C6B0}\u{B3C4}",
            "\u{ACF5}\u{D1B5}\u{C801}\u{C73C}\u{B85C}",
            "\u{C0AC}\u{C6A9}\u{B418}\u{B294}",
            "\u{BAA8}\u{B4E0}",
            "\u{AE00}\u{C790},",
            "\u{BB38}\u{C7A5}",
            "\u{BD80}\u{D638}",
            "\u{BC0F}",
            "\u{D14C}\u{D06C}\u{B2C8}\u{CEEC}",
            "\u{AE30}\u{D638}\u{C5D0}",
            "\u{B9DE}\u{B294}",
            "\u{B2E8}\u{C77C}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C744}",
            "\u{AC16}\u{ACE0}",
            "\u{C788}\u{C9C0}",
            "\u{BABB}\u{D558}\u{C600}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C774}\u{B7EC}\u{D55C}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{C2DC}\u{C2A4}\u{D15C}\u{C740}",
            "\u{B610}\u{D55C}",
            "\u{B2E4}\u{B978}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{C2DC}\u{C2A4}\u{D15C}\u{ACFC}",
            "\u{CDA9}\u{B3CC}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{C989}",
            "\u{B450}",
            "\u{AC00}\u{C9C0}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C774}",
            "\u{B450}",
            "\u{AC1C}\u{C758}",
            "\u{B2E4}\u{B978}",
            "\u{BB38}\u{C790}\u{C5D0}",
            "\u{B300}\u{D574}",
            "\u{AC19}\u{C740}",
            "\u{BC88}\u{D638}\u{B97C}",
            "\u{C0AC}\u{C6A9}\u{D558}\u{AC70}\u{B098}",
            "\u{AC19}\u{C740}",
            "\u{BB38}\u{C790}\u{C5D0}",
            "\u{B300}\u{D574}",
            "\u{B2E4}\u{B978}",
            "\u{BC88}\u{D638}\u{B97C}",
            "\u{C0AC}\u{C6A9}\u{D560}",
            "\u{C218}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C8FC}\u{C5B4}\u{C9C4}",
            "\u{BAA8}\u{B4E0}",
            "\u{CEF4}\u{D4E8}\u{D130}(\u{D2B9}\u{D788}",
            "\u{C11C}\u{BC84})\u{B294}",
            "\u{C11C}\u{B85C}",
            "\u{B2E4}\u{B978}",
            "\u{C5EC}\u{B7EC}",
            "\u{AC00}\u{C9C0}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C744}",
            "\u{C9C0}\u{C6D0}\u{D574}\u{C57C}",
            "\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{ADF8}\u{B7EC}\u{B098},",
            "\u{B370}\u{C774}\u{D130}\u{B97C}",
            "\u{C11C}\u{B85C}",
            "\u{B2E4}\u{B978}",
            "\u{AE30}\u{D638}\u{D654}",
            "\u{BC29}\u{BC95}\u{C774}\u{B098}",
            "\u{D50C}\u{B7AB}\u{D3FC}",
            "\u{AC04}\u{C5D0}",
            "\u{C804}\u{B2EC}\u{D560}",
            "\u{B54C}\u{B9C8}\u{B2E4}",
            "\u{ADF8}",
            "\u{B370}\u{C774}\u{D130}\u{B294}",
            "\u{D56D}\u{C0C1}",
            "\u{C190}\u{C0C1}\u{C758}",
            "\u{C704}\u{D5D8}\u{C744}",
            "\u{ACAA}\u{AC8C}",
            "\u{B429}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B85C}",
            "\u{BAA8}\u{B4E0}",
            "\u{AC83}\u{C744}",
            "\u{D574}\u{ACB0}\u{D560}",
            "\u{C218}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}!",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B294}",
            "\u{C0AC}\u{C6A9}",
            "\u{C911}\u{C778}",
            "\u{D50C}\u{B7AB}\u{D3FC},",
            "\u{D504}\u{B85C}\u{ADF8}\u{B7A8},",
            "\u{C5B8}\u{C5B4}\u{C5D0}",
            "\u{AD00}\u{ACC4}\u{C5C6}\u{C774}",
            "\u{BB38}\u{C790}\u{B9C8}\u{B2E4}",
            "\u{ACE0}\u{C720}\u{D55C}",
            "\u{C22B}\u{C790}\u{B97C}",
            "\u{C81C}\u{ACF5}\u{D569}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{D45C}\u{C900}\u{C740}",
            "\u{BC0F}",
            "\u{AE30}\u{D0C0}",
            "\u{C5EC}\u{B7EC}",
            "\u{D68C}\u{C0AC}\u{C640}",
            "\u{AC19}\u{C740}",
            "\u{C5C5}\u{ACC4}",
            "\u{C120}\u{B450}\u{C8FC}\u{C790}\u{C5D0}",
            "\u{C758}\u{D574}",
            "\u{CC44}\u{D0DD}\u{B418}\u{C5C8}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B294}",
            "\u{B4F1}\u{ACFC}",
            "\u{AC19}\u{C774}",
            "\u{D604}\u{C7AC}",
            "\u{B110}\u{B9AC}",
            "\u{C0AC}\u{C6A9}\u{B418}\u{B294}",
            "\u{D45C}\u{C900}\u{C5D0}\u{C11C}",
            "\u{D544}\u{C694}\u{D558}\u{BA70}",
            "\u{C774}\u{B294}",
            "10646\u{C744}",
            "\u{AD6C}\u{D604}\u{D558}\u{B294}",
            "\u{ACF5}\u{C2DD}\u{C801}\u{C778}",
            "\u{BC29}\u{BC95}\u{C785}\u{B2C8}\u{B2E4}.",
            "\u{C774}\u{B294}",
            "\u{B9CE}\u{C740}",
            "\u{C6B4}\u{C601}",
            "\u{CCB4}\u{C81C},",
            "\u{C694}\u{C998}",
            "\u{C0AC}\u{C6A9}\u{B418}\u{B294}",
            "\u{BAA8}\u{B4E0}",
            "\u{BE0C}\u{B77C}\u{C6B0}\u{C800}",
            "\u{BC0F}",
            "\u{AE30}\u{D0C0}",
            "\u{B9CE}\u{C740}",
            "\u{C81C}\u{D488}\u{C5D0}\u{C11C}",
            "\u{C9C0}\u{C6D0}\u{B429}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{D45C}\u{C900}\u{C758}",
            "\u{BD80}\u{C0C1}\u{ACFC}",
            "\u{C774}\u{B97C}",
            "\u{C9C0}\u{C6D0}\u{D558}\u{B294}",
            "\u{B3C4}\u{AD6C}\u{C758}",
            "\u{AC00}\u{C6A9}\u{C131}\u{C740}",
            "\u{CD5C}\u{ADFC}",
            "\u{C804}",
            "\u{C138}\u{ACC4}\u{C5D0}",
            "\u{BD88}\u{ACE0}",
            "\u{C788}\u{B294}",
            "\u{AE30}\u{C220}",
            "\u{ACBD}\u{D5A5}\u{C5D0}\u{C11C}",
            "\u{AC00}\u{C7A5}",
            "\u{C911}\u{C694}\u{D55C}",
            "\u{BD80}\u{BD84}\u{C744}",
            "\u{CC28}\u{C9C0}\u{D558}\u{ACE0}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B97C}",
            "\u{D074}\u{B77C}\u{C774}\u{C5B8}\u{D2B8} \u{C11C}\u{BC84}",
            "\u{B610}\u{B294}",
            "\u{B2E4}\u{C911} \u{C5F0}\u{ACB0}",
            "\u{C751}\u{C6A9}",
            "\u{D504}\u{B85C}\u{ADF8}\u{B7A8}\u{ACFC}",
            "\u{C6F9}",
            "\u{C0AC}\u{C774}\u{D2B8}\u{C5D0}",
            "\u{D1B5}\u{D569}\u{D558}\u{BA74}",
            "\u{B808}\u{AC70}\u{C2DC}",
            "\u{BB38}\u{C790}",
            "\u{C138}\u{D2B8}",
            "\u{C0AC}\u{C6A9}\u{C5D0}",
            "\u{C788}\u{C5B4}\u{C11C}",
            "\u{C0C1}\u{B2F9}\u{D55C}",
            "\u{BE44}\u{C6A9}",
            "\u{C808}\u{AC10}",
            "\u{D6A8}\u{ACFC}\u{AC00}",
            "\u{B098}\u{D0C0}\u{B0A9}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}\u{B97C}",
            "\u{D1B5}\u{D574}",
            "\u{B9AC}\u{C5D4}\u{C9C0}\u{B2C8}\u{C5B4}\u{B9C1}",
            "\u{C5C6}\u{C774}",
            "\u{B2E4}\u{C911}",
            "\u{D50C}\u{B7AB}\u{D3FC},",
            "\u{C5B8}\u{C5B4}",
            "\u{BC0F}",
            "\u{AD6D}\u{AC00}",
            "\u{AC04}\u{C5D0}",
            "\u{B2E8}\u{C77C}",
            "\u{C18C}\u{D504}\u{D2B8}\u{C6E8}\u{C5B4}",
            "\u{D50C}\u{B7AB}\u{D3FC}",
            "\u{B610}\u{B294}",
            "\u{B2E8}\u{C77C}",
            "\u{C6F9}",
            "\u{C0AC}\u{C774}\u{D2B8}\u{B97C}",
            "\u{BAA9}\u{D45C}\u{B85C}",
            "\u{C0BC}\u{C744}",
            "\u{C218}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C774}\u{B97C}",
            "\u{C0AC}\u{C6A9}\u{D558}\u{BA74}",
            "\u{B370}\u{C774}\u{D130}\u{B97C}",
            "\u{C190}\u{C0C1}",
            "\u{C5C6}\u{C774}",
            "\u{C5EC}\u{B7EC}",
            "\u{C2DC}\u{C2A4}\u{D15C}\u{C744}",
            "\u{D1B5}\u{D574}",
            "\u{C804}\u{C1A1}\u{D560}",
            "\u{C218}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{CF58}\u{C18C}\u{C2DC}\u{C5C4}\u{C5D0}",
            "\u{B300}\u{D574}",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{CF58}\u{C18C}\u{C2DC}\u{C5C4}\u{C740}",
            "\u{BE44}\u{C601}\u{B9AC}",
            "\u{C870}\u{C9C1}\u{C73C}\u{B85C}\u{C11C}",
            "\u{D604}\u{B300}",
            "\u{C18C}\u{D504}\u{D2B8}\u{C6E8}\u{C5B4}",
            "\u{C81C}\u{D488}\u{ACFC}",
            "\u{D45C}\u{C900}\u{C5D0}\u{C11C}",
            "\u{D14D}\u{C2A4}\u{D2B8}\u{C758}",
            "\u{D45C}\u{D604}\u{C744}",
            "\u{C9C0}\u{C815}\u{D558}\u{B294}",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{D45C}\u{C900}\u{C758}",
            "\u{C0AC}\u{C6A9}\u{C744}",
            "\u{AC1C}\u{BC1C}\u{D558}\u{ACE0}",
            "\u{D655}\u{C7A5}\u{D558}\u{BA70}",
            "\u{C7A5}\u{B824}\u{D558}\u{AE30}",
            "\u{C704}\u{D574}",
            "\u{C138}\u{C6CC}\u{C84C}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{CF58}\u{C18C}\u{C2DC}\u{C5C4}",
            "\u{BA64}\u{BC84}\u{C27D}\u{C740}",
            "\u{CEF4}\u{D4E8}\u{D130}\u{C640}",
            "\u{C815}\u{BCF4}",
            "\u{CC98}\u{B9AC}",
            "\u{C0B0}\u{C5C5}\u{C5D0}",
            "\u{C885}\u{C0AC}\u{D558}\u{ACE0}",
            "\u{C788}\u{B294}",
            "\u{AD11}\u{BC94}\u{C704}\u{D55C}",
            "\u{D68C}\u{C0AC}",
            "\u{BC0F}",
            "\u{C870}\u{C9C1}\u{C758}",
            "\u{BC94}\u{C704}\u{B97C}",
            "\u{B098}\u{D0C0}\u{B0C5}\u{B2C8}\u{B2E4}.",
            "\u{CF58}\u{C18C}\u{C2DC}\u{C5C4}\u{C758}",
            "\u{C7AC}\u{C815}\u{C740}",
            "\u{C804}\u{C801}\u{C73C}\u{B85C}",
            "\u{D68C}\u{BE44}\u{C5D0}",
            "\u{C758}\u{D574}",
            "\u{CDA9}\u{B2F9}\u{B429}\u{B2C8}\u{B2E4}.",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{CEE8}\u{C18C}\u{C2DC}\u{C5C4}\u{C5D0}\u{C11C}\u{C758}",
            "\u{BA64}\u{BC84}\u{C27D}\u{C740}",
            "\u{C804}",
            "\u{C138}\u{ACC4}",
            "\u{C5B4}\u{B290}",
            "\u{ACF3}\u{C5D0}\u{C11C}\u{B098}",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{D45C}\u{C900}\u{C744}",
            "\u{C9C0}\u{C6D0}\u{D558}\u{ACE0}",
            "\u{ADF8}",
            "\u{D655}\u{C7A5}\u{ACFC}",
            "\u{AD6C}\u{D604}\u{C744}",
            "\u{C9C0}\u{C6D0}\u{D558}\u{ACE0}\u{C790}\u{D558}\u{B294}",
            "\u{C870}\u{C9C1}\u{ACFC}",
            "\u{AC1C}\u{C778}\u{C5D0}\u{AC8C}",
            "\u{AC1C}\u{BC29}\u{B418}\u{C5B4}",
            "\u{C788}\u{C2B5}\u{B2C8}\u{B2E4}.",
            "\u{B354}",
            "\u{C790}\u{C138}\u{D55C}",
            "\u{B0B4}\u{C6A9}\u{C740}",
            "\u{C6A9}\u{C5B4}\u{C9D1},",
            "\u{C608}\u{C81C}",
            "\u{C720}\u{B2C8}\u{CF54}\u{B4DC}",
            "\u{C0AC}\u{C6A9}",
            "\u{AC00}\u{B2A5}",
            "\u{C81C}\u{D488},",
            "\u{AE30}\u{C220}",
            "\u{C815}\u{BCF4}",
            "\u{BC0F}",
            "\u{AE30}\u{D0C0}",
            "\u{C720}\u{C6A9}\u{D55C}",
            "\u{C815}\u{BCF4}\u{B97C}",
            "\u{CC38}\u{C870}\u{D558}\u{C2ED}\u{C2DC}\u{C624}."]
        var failures = 0
        for word in words {
            let back = roundTrip.reduce(word) { $1.transliterate($0) }
            if !back.unicodeScalars.elementsEqual(word.unicodeScalars) {
                failures += 1
                Issue.record("\(word) → \(back)")
            }
        }
        #expect(failures == 0, "\(failures) of \(words.count)")
    }

    /// One syllable through NFD, NFC, Latin-Jamo, Jamo-Latin, Hangul-Latin, Latin-Hangul and 3 compounds.
    @Test func TestPiecemeal() throws {
        let hangul = "\u{BC0F}", jamo = try nameToJamo("(Mi)(I)(Cf)"), latin = "mic", latin2 = "mich"
        expect(try id("NFD"), hangul, jamo)
        expect(try id("NFC"), jamo, hangul)
        expect(try id("Latin-Jamo"), latin, jamo)
        expect(try id("Jamo-Latin"), jamo, latin2)
        expect(try id("Hangul-Latin"), hangul, latin2)
        expect(try id("Latin-Hangul"), latin, hangul)
        expect(try id("Hangul-Latin; Latin-Jamo"), hangul, jamo)
        expect(try id("Jamo-Latin; Latin-Hangul"), jamo, hangul)
        expect(try id("Hangul-Latin; Latin-Hangul"), hangul, hangul)
    }
}

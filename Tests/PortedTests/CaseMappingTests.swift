// ICU4C's tests of case mapping (test/intltest/strcase.cpp, with test/testdata/casing.txt) on the module CaseMapping. Texts
// are compared by code points (Swift's == compares by canonical equivalence). Not ported: the title break iterator
// (UBRK_TITLE, type 4 of casing.txt), edits (TestEdits and the others with Edits, the edit column of TestDutchTitle's table),
// UTF-8 functions, buffers and in-place APIs, TestFullCaseFoldingIterator (the closure of case folding). The comparison of
// every code point and of texts in every locale: Scripts/verify-icu4c.sh casemap.

import Testing
import Core
import CaseMapping
import Segmentation
import TestSupport

private let mapper = full.caseMapData.caseMapper()
private let titles = full.titleCaseMapData.titlecaseMapper()

private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

/// ICU4C's u_strToTitle with a break iterator: -1 the default (words of the locale), 0 characters, 1 words, 3 sentences,
/// -2 none (the text is one segment). Options: "A" no break adjustment, "L" no lowercase.
private func titled(_ text: String, _ locale: String, _ type: Int, _ options: String) -> String {
    let boundaries: [String.Index]
    switch type {
    case -2: boundaries = [text.startIndex, text.endIndex]
    case 0: boundaries = full.graphemeSegmentation.segmenter().segment(text)
    case 3: boundaries = full.sentenceSegmentation.segmenter(inLocaleIdentifier: locale.isEmpty ? "und" : locale).segment(text)
    default: boundaries = full.wordSegmentation.segmenter(inLocaleIdentifier: locale.isEmpty ? "und" : locale).segment(text)
    }
    return titles.titlecase(text, boundaries: boundaries, locale: locale.isEmpty ? "und" : locale,
                            leadingAdjustment: options.contains("A") ? .none : .auto, trailingCase: options.contains("L") ? .unchanged : .lower)
}

@Suite struct StringCaseTests {
    /// TestCasing: test/testdata/casing.txt.
    @Test func TestCasing() {
        let lower: [(String, String, String)] = [(" tHe QUIcK bRoWn", " the quick brown", ""), ("aBIΣßΣ/񟿿𐐅", "abiσßς/񟿿𐐭", ""), ("aBIΣßΣ/񟿿𐐅", "abıσßς/񟿿𐐭", "tur")]
        for (input, output, locale) in lower { #expect(same(mapper.lowercase(input, locale: locale.isEmpty ? "und" : locale), output), "\(input) \(locale)") }
        let upper: [(String, String, String)] = [(" tHe QUIcK bRoWn", " THE QUICK BROWN", ""), ("aBiσßς/ﬃ񟿿𐐭", "ABIΣSSΣ/FFI񟿿𐐅", ""), ("aBiσßς/ﬃ񟿿𐐭", "ABİΣSSΣ/FFI񟿿𐐅", "az")]
        for (input, output, locale) in upper { #expect(same(mapper.uppercase(input, locale: locale.isEmpty ? "und" : locale), output), "\(input) \(locale)") }
        let titleCases: [(String, String, String, Int, String)] = [
            ("ʻaMeLikA huI Pū ʻʻʻiA", "ʻAmelika Hui Pū ʻʻʻIa", "", -1, ""),
            ("ǄǅǆǇǈǉǊǋǌ", "ǅǅǅǈǈǈǋǋǋ", "", 0, ""),
            ("ǉubav ljubav", "ǈubav Ljubav", "", -1, ""),
            ("ijssel igloo IJMUIDEN", "Ijssel Igloo Ijmuiden", "", 1, ""),
            ("ijssel igloo IJMUIDEN", "IJssel Igloo IJmuiden", "nl", 1, ""),
            ("'oH dOn'T tItLeCaSe AfTeR lEtTeR+'", "'Oh Don't Titlecase After Letter+'", "", -1, ""),
            ("a ʻCaT. A ʻdOg! ʻeTc.", "A ʻCat. A ʻDog! ʻEtc.", "", -1, ""),
            ("a ʻCaT. A ʻdOg! ʻeTc.", "A ʻcat. A ʻdog! ʻetc.", "", -1, "A"),
            ("a ʻCaT. A ʻdOg! ʻeTc.", "A ʻCaT. A ʻdOg! ʻETc.", "", 3, "L"),
            ("ʻcAt! ʻeTc.", "ʻCat! ʻetc.", "", -2, ""),
            ("ʻcAt! ʻeTc.", "ʻcat! ʻetc.", "", -2, "A"),
            ("ʻcAt! ʻeTc.", "ʻCAt! ʻeTc.", "", -2, "L"),
            ("ʻcAt! ʻeTc.", "ʻcAt! ʻeTc.", "", -2, "AL"),
            ("a b c", "A B C", "", 1, "L"),
        ]
        for (input, output, locale, type, options) in titleCases {
            let got = titled(input, locale, type, options)
            #expect(same(got, output), "\(input) \(locale) \(type) \(options): \(got)")
        }
        #expect(same(mapper.fold("aBİIıϐßﬃ񟿿"), "abi̇iıβssffi񟿿"))
        #expect(same(mapper.fold("aBİIıϐßﬃ񟿿", turkic: true), "abiııβssffi񟿿"))
    }

    @Test func TestGreekUpper() {
        let cases = [
            ("άδικος, κείμενο, ίριδα", "ΑΔΙΚΟΣ, ΚΕΙΜΕΝΟ, ΙΡΙΔΑ"), ("Πατάτα", "ΠΑΤΑΤΑ"), ("Αέρας, Μυστήριο, Ωραίο", "ΑΕΡΑΣ, ΜΥΣΤΗΡΙΟ, ΩΡΑΙΟ"),
            ("Μαΐου, Πόρος, Ρύθμιση", "ΜΑΪΟΥ, ΠΟΡΟΣ, ΡΥΘΜΙΣΗ"), ("ΰ, Τηρώ, Μάιος", "Ϋ, ΤΗΡΩ, ΜΑΪΟΣ"), ("άυλος", "ΑΫΛΟΣ"), ("ΑΫΛΟΣ", "ΑΫΛΟΣ"),
            ("Άκλιτα ρήματα ή άκλιτες μετοχές", "ΑΚΛΙΤΑ ΡΗΜΑΤΑ Ή ΑΚΛΙΤΕΣ ΜΕΤΟΧΕΣ"),
            ("Επειδή η αναγνώριση της αξιοπρέπειας", "ΕΠΕΙΔΗ Η ΑΝΑΓΝΩΡΙΣΗ ΤΗΣ ΑΞΙΟΠΡΕΠΕΙΑΣ"), ("νομικού ή διεθνούς", "ΝΟΜΙΚΟΥ Ή ΔΙΕΘΝΟΥΣ"),
            ("Ἐπειδὴ ἡ ἀναγνώριση", "ΕΠΕΙΔΗ Η ΑΝΑΓΝΩΡΙΣΗ"), ("νομικοῦ ἢ διεθνοῦς", "ΝΟΜΙΚΟΥ Ή ΔΙΕΘΝΟΥΣ"), ("Νέο, Δημιουργία", "ΝΕΟ, ΔΗΜΙΟΥΡΓΙΑ"),
            ("Ελάτε να φάτε τα καλύτερα παϊδάκια!", "ΕΛΑΤΕ ΝΑ ΦΑΤΕ ΤΑ ΚΑΛΥΤΕΡΑ ΠΑΪΔΑΚΙΑ!"), ("Μαΐου, τρόλεϊ", "ΜΑΪΟΥ, ΤΡΟΛΕΪ"),
            ("Το ένα ή το άλλο.", "ΤΟ ΕΝΑ Ή ΤΟ ΑΛΛΟ."), ("ρωμέικα", "ΡΩΜΕΪΚΑ"), ("ή.", "Ή."), ("ᾠδή, -ήν, -ῆς, -ῇ", "ΩΙΔΗ, -ΗΝ, -ΗΣ, -ΗΙ"), ("ᾍδης", "ΑΙΔΗΣ"),
        ]
        for (input, output) in cases { #expect(same(mapper.uppercase(input, locale: "el"), output), "\(input)") }
    }

    @Test func TestArmenian() {
        let s = "և Երևանի"
        #expect(same(mapper.uppercase(s), "ԵՒ ԵՐԵՒԱՆԻ"))
        #expect(same(mapper.uppercase(s, locale: "hy"), "ԵՎ ԵՐԵՎԱՆԻ"))
        #expect(same(mapper.uppercase(s, locale: "hyw"), "ԵՒ ԵՐԵՒԱՆԻ"))
        #expect(same(titled(s, "", -1, ""), "Եւ Երևանի"))
        #expect(same(titled(s, "hy", -1, ""), "Եվ Երևանի"))
        #expect(same(titled(s, "hyw", -1, ""), "Եւ Երևանի"))
    }

    /// TestDutchTitle: the 2 texts (not its table of edits).
    @Test func TestDutchTitle() {
        #expect(same(titled("ijssel igloo IJMUIDEN", "", -1, ""), "Ijssel Igloo Ijmuiden"))
        #expect(same(titled("ijssel igloo IJMUIDEN", "nl", -1, ""), "IJssel Igloo IJmuiden"))
    }

    /// ICU4X's test_dutch (components/casemap/tests/conversions.rs, ICU4X at d39c574): one segment in Dutch, with the
    /// rest in lower case and unchanged; ICU4C's u_strToTitle gives the same 24 texts (checked 2026-11-25).
    @Test func icu4xDutch() {
        let cases: [(String, String)] = [
            ("ijssel", "IJssel"),
            ("igloo", "Igloo"),
            ("ij", "IJ"),
            ("IJ", "IJ"),
            ("\u{ED}j\u{301}", "\u{CD}J\u{301}"),
            ("\u{CD}J\u{301}", "\u{CD}J\u{301}"),
            ("\u{ED}J\u{301}", "\u{CD}J\u{301}"),
            ("Ij\u{301}", "Ij\u{301}"),
            ("ij\u{301}", "Ij\u{301}"),
            ("\u{EF}j\u{301}", "\u{CF}j\u{301}"),
            ("\u{ED}j\u{308}", "\u{CD}j\u{308}"),
            ("\u{ED}j\u{301}\u{1D16E}", "\u{CD}j\u{301}\u{1D16E}"),
            ("\u{ED}j\u{1ABE}", "\u{CD}j\u{1ABE}"),
            ("ijabc", "IJabc"),
            ("IJabc", "IJabc"),
            ("\u{ED}j\u{301}abc", "\u{CD}J\u{301}abc"),
            ("\u{CD}J\u{301}abc", "\u{CD}J\u{301}abc"),
            ("\u{ED}J\u{301}abc", "\u{CD}J\u{301}abc"),
            ("Ij\u{301}abc", "Ij\u{301}abc"),
            ("ij\u{301}abc", "Ij\u{301}abc"),
            ("\u{EF}j\u{301}abc", "\u{CF}j\u{301}abc"),
            ("\u{ED}jabc\u{308}", "\u{CD}jabc\u{308}"),
            ("\u{ED}j\u{301}abc\u{1D16E}", "\u{CD}J\u{301}abc\u{1D16E}"),
            ("\u{ED}jabc\u{1ABE}", "\u{CD}jabc\u{1ABE}"),
        ]
        #expect(cases.count == 24)
        for trailing in [TitlecaseMapper.TrailingCase.unchanged, .lower] {
            for (input, output) in cases {
                #expect(same(titles.titlecaseSegment(input, locale: "nl", trailingCase: trailing), output), "\(input)")
            }
        }
    }
}

/// ICU4C's results for the texts of Verification/casemap-texts.txt in 8 locales (Tests/Golden/casemap-icu4c.txt, written by
/// Scripts/verify-icu4c.sh casemap).
@Suite struct CaseMapGoldenTests {
    @Test func againstICU4C() throws {
        let texts = try String(contentsOfFile: LoadedData.checkout + "/Verification/casemap-texts.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        var count = 0, wrong: [String] = []
        for line in golden("casemap-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let locale = f[0], text = texts[Int(f[2])! - 1]
            let got: String
            switch f[1] {
            case "lower": got = mapper.lowercase(text, locale: locale)
            case "upper": got = mapper.uppercase(text, locale: locale)
            case "title": got = titled(text, locale, -1, "")
            case "fold": got = mapper.fold(text)
            default: got = mapper.fold(text, turkic: true)
            }
            let hex = got.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ")
            if hex != f[3] { wrong.append("\(locale) \(f[1]) \(f[2]): \(hex) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 8 * 13 * 5)
    }
}

/// More tests of ICU4C's strcase.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
@Suite struct StringCaseTestMore {
    private func check(_ made: String, _ expected: String, _ label: String) {
        #expect(same(made, expected), "\(label): \(made.unicodeScalars.map { String($0.value, radix: 16) })")
    }

    @Test func TestCaseConversion() {
        let upperGreek = "\u{399}\u{395}\u{3A3}\u{3A5}\u{3A3} \u{3A7}\u{3A1}\u{399}\u{3A3}\u{3A4}\u{39F}\u{3A3}"
        let lowerGreek = "\u{3B9}\u{3B5}\u{3C3}\u{3C5}\u{3C2} \u{3C7}\u{3C1}\u{3B9}\u{3C3}\u{3C4}\u{3BF}\u{3C2}"
        let istanbul = "\u{130}STANBUL, NOT CONSTANTINOPLE!"
        check(mapper.lowercase(istanbul), "i\u{307}stanbul, not constantinople!", "1. root lower")
        check(mapper.lowercase(istanbul, locale: "tr-TR"), "istanbul, not constant\u{131}nople!", "2. tr lower")
        let topkapi = "topkap\u{131} palace, istanbul"
        check(mapper.uppercase(topkapi), "TOPKAPI PALACE, ISTANBUL", "root upper")
        check(mapper.uppercase(topkapi, locale: "tr-TR"), "TOPKAPI PALACE, \u{130}STANBUL", "tr upper")
        check(mapper.uppercase("S\u{FC}\u{DF}mayrstra\u{DF}e", locale: "de-DE"), "S\u{DC}SSMAYRSTRASSE", "de upper")
        check(mapper.lowercase(upperGreek, locale: "el-GR"), lowerGreek, "el lower")
        check(mapper.uppercase(lowerGreek), upperGreek, "root upper of Greek")
        let beforeLower = "aBI\u{3A3}\u{DF}\u{3A3}/\u{5FFFF}", beforeUpper = "aBi\u{3C2}\u{DF}\u{3C3}/\u{FB03}\u{FB03}\u{FB03}\u{5FFFF}"
        check(mapper.lowercase(beforeLower), "abi\u{3C3}\u{DF}\u{3C2}/\u{5FFFF}", "root lower")
        check(mapper.lowercase(beforeLower, locale: "tr"), "ab\u{131}\u{3C3}\u{DF}\u{3C2}/\u{5FFFF}", "tr lower")
        check(mapper.uppercase(beforeUpper), "ABI\u{3A3}SS\u{3A3}/FFIFFIFFI\u{5FFFF}", "root upper")
        check(mapper.uppercase(beforeUpper, locale: "tr"), "AB\u{130}\u{3A3}SS\u{3A3}/FFIFFIFFI\u{5FFFF}", "tr upper")
        check(mapper.uppercase("\u{DF}a"), "SSA", "short root upper")
        // Deseret (plane 1).
        check(mapper.lowercase("\u{1043C}\u{10414}"), "\u{1043C}\u{1043C}", "Deseret lower")
        check(mapper.uppercase("\u{1043C}\u{10414}"), "\u{10414}\u{10414}", "Deseret upper")
        // LJ digraphs.
        let lj = "ab'cD \u{FB00}i\u{131}I\u{130} \u{1C7}\u{1C8}\u{1C9} \u{1043C}\u{10414}"
        check(mapper.lowercase(lj, locale: "en"), "ab'cd \u{FB00}i\u{131}ii\u{307} \u{1C9}\u{1C9}\u{1C9} \u{1043C}\u{1043C}", "LJ lower")
        check(mapper.uppercase(lj, locale: "en"), "AB'CD FFIII\u{130} \u{1C7}\u{1C7}\u{1C7} \u{10414}\u{10414}", "LJ upper")
        // Final sigma.
        let sigmas = "i\u{307}\u{3A3}\u{308}j \u{307}\u{3A3}\u{308}j i\u{AD}\u{3A3}\u{308} \u{307}\u{3A3}\u{308} "
        check(mapper.lowercase(sigmas), "i\u{307}\u{3C3}\u{308}j \u{307}\u{3C3}\u{308}j i\u{AD}\u{3C2}\u{308} \u{307}\u{3C3}\u{308} ", "sigmas lower")
        check(mapper.uppercase(sigmas), "I\u{307}\u{3A3}\u{308}J \u{307}\u{3A3}\u{308}J I\u{AD}\u{3A3}\u{308} \u{307}\u{3A3}\u{308} ", "sigmas upper")
        // Turkish dots.
        let dotsI = "I \u{130} I\u{307} I\u{327}\u{307} I\u{301}\u{307} I\u{327}\u{307}\u{301}"
        check(mapper.lowercase(dotsI, locale: "tr"), "\u{131} i i i\u{327} \u{131}\u{301}\u{307} i\u{327}\u{301}", "tr dots")
        check(mapper.lowercase(dotsI, locale: "de"), "i i\u{307} i\u{307} i\u{327}\u{307} i\u{301}\u{307} i\u{327}\u{307}\u{301}", "de dots")
        // Lithuanian dots.
        let dots = "a\u{307} \u{307} i\u{307} j\u{327}\u{307} j\u{301}\u{307}"
        check(mapper.uppercase(dots, locale: "lt"), "A\u{307} \u{307} I J\u{327} J\u{301}\u{307}", "lt upper")
        check(mapper.uppercase(dots, locale: "de"), "A\u{307} \u{307} I\u{307} J\u{327}\u{307} J\u{301}\u{307}", "de upper")
        let i = "I I\u{301} J J\u{301} \u{12E} \u{12E}\u{301} \u{CC}\u{CD}\u{128}"
        check(mapper.lowercase(i, locale: "lt"), "i i\u{307}\u{301} j j\u{307}\u{301} \u{12F} \u{12F}\u{307}\u{301} i\u{307}\u{300}i\u{307}\u{301}i\u{307}\u{303}", "lt lower")
        check(mapper.lowercase(i, locale: "de"), "i i\u{301} j j\u{301} \u{12F} \u{12F}\u{301} \u{EC}\u{ED}\u{129}", "de lower")
        // Folding, and with the special I excluded (U_FOLD_CASE_EXCLUDE_SPECIAL_I: the Turkic folding).
        let s = "A\u{DF}\u{B5}\u{FB03}\u{1040C}\u{130}\u{131}"
        check(mapper.fold(s), "ass\u{3BC}ffi\u{10434}i\u{307}\u{131}", "fold")
        check(mapper.fold(s, turkic: true), "ass\u{3BC}ffi\u{10434}i\u{131}", "fold Turkic")
    }
    /// The title options: the whole string or sentences (U_TITLECASE_WHOLE_STRING, _SENTENCES), no lowercase, no break
    /// adjustment, adjust to cased. (The illegal combinations of options are errors of ICU4C's C++ API: here each is one
    /// argument.)
    @Test func TestTitleOptions() {
        func title(_ text: String, _ locale: String, sentences: Bool = false, adjustment: TitlecaseMapper.LeadingAdjustment = .auto,
                   trailing: TitlecaseMapper.TrailingCase = .lower) -> String {
            let boundaries = sentences ? full.sentenceSegmentation.segmenter(inLocaleIdentifier: locale.isEmpty ? "und" : locale).segment(text)
                                       : [text.startIndex, text.endIndex]
            return titles.titlecase(text, boundaries: boundaries, locale: locale.isEmpty ? "und" : locale, leadingAdjustment: adjustment, trailingCase: trailing)
        }
        check(title("\u{2BB}cAt! \u{2BB}eTc.", ""), "\u{2BB}Cat! \u{2BB}etc.", "whole")
        check(title("a \u{2BB}CaT. A \u{2BB}dOg! \u{2BB}eTc.", "", sentences: true, trailing: .unchanged), "A \u{2BB}CaT. A \u{2BB}dOg! \u{2BB}ETc.", "sentences, no lowercase")
        check(title("49eRs", ""), "49ers", "whole 49ers")
        check(title("\u{AB}\u{4E30}(aBc)\u{BB}", ""), "\u{AB}\u{4E30}(abc)\u{BB}", "whole \u{4E30}")
        check(title("49eRs", "", adjustment: .toCased), "49Ers", "adjust to cased")
        check(title("\u{AB}\u{4E30}(aBc)\u{BB}", "", adjustment: .toCased), "\u{AB}\u{4E30}(Abc)\u{BB}", "adjust to cased \u{4E30}")
        check(title(" john. Smith", "", trailing: .unchanged), " John. Smith", "no lowercase")
        check(title(" john. Smith", "", adjustment: .none), " john. smith", "no break adjustment")
        check(title("\u{AB}ijs\u{BB}", "nl-BE"), "\u{AB}IJs\u{BB}", "nl-BE")
        check(title("\u{AB}ijs\u{BB}", "tr-DE"), "\u{AB}\u{130}js\u{BB}", "tr-DE")
    }

    /// Title casing of Han text in English: no crash (the words of a text without spaces).
    @Test func TestBug13127() {
        check(titled("\u{65E5}\u{672C}\u{8A9E}", "en", -1, ""), "\u{65E5}\u{672C}\u{8A9E}", "Han title")
    }

    @Test func TestCaseMapGreekExtended() {
        check(mapper.lowercase("\u{1F80}\u{1F88}\u{1FFC}"), "\u{1F80}\u{1F80}\u{1FF3}", "lower")
        check(titled("\u{1F80}\u{1F88}\u{1FFC}", "", -1, ""), "\u{1F88}\u{1F80}\u{1FF3}", "title")
    }

    @Test func TestLongUnicodeString() {
        let text = String(repeating: "aaaaaaaaaabbbbbbbbbbccccccccccddddddddddeeeeeeeeeeF", count: 6)
        check(mapper.uppercase(text), text.uppercased(), "306 characters")
        #expect(mapper.uppercase(text).unicodeScalars.count == 306)
    }
    /// The second half: whole results (the first half's U_OMIT_UNCHANGED_TEXT, with only the changed text, is an option of
    /// ICU4C's buffer API).
    @Test func TestCaseMapToString() {
        check(mapper.lowercase("IstanBul", locale: "tr"), "\u{131}stanbul", "tr lower")
        check(mapper.uppercase("\u{3A0}\u{3B1}\u{3C4}\u{3AC}\u{3C4}\u{3B1}", locale: "el"), "\u{3A0}\u{391}\u{3A4}\u{391}\u{3A4}\u{391}", "el upper")
        check(titled("IjssEL IglOo", "nl", -1, "AL"), "IJssEL IglOo", "nl title, no lowercase, no break adjustment")
        check(mapper.fold("I\u{DF}tanBul", turkic: true), "\u{131}sstanbul", "fold, special I excluded")
    }
}

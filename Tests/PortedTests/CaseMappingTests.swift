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

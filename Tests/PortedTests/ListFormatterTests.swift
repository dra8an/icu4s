// ICU4C's tests of ListFormatter (test/intltest/listformattertest.cpp) and of its C API (test/cintltst/ulistfmttest.c),
// on the ListPatternFormatter of the module Lists, with the expected texts of the C++ and C files. Not ported: the tests of
// field positions (TestFieldPositionIterator*, TestFormattedValue, TestNextPosition, Test21871, TestUListFmtToValue,
// TestUList21871_*: the library has no field positions yet), TestOutOfOrderPatterns (patterns of the caller),
// TestBogus (ICU4C falls back to the default locale of the process; the library has none, by design), TestInt32Overflow
// (the limit of a UTF-16 length). The comparison of every locale is in Scripts/verify-icu4c.sh lists.

import Testing
import Core
import Lists
import TestSupport

private func formatter(_ locale: String, _ type: ListPatternFormatter.ListType = .and, _ width: ListPatternFormatter.Width = .wide) -> ListPatternFormatter {
    full.listFormat.formatter(type, width: width, inLocaleIdentifier: locale)
}

@Suite struct ListFormatterTests {
    let one = "Alice", two = "Bob", three = "Charlie", four = "Delta"

    /// CheckFourCases: 1, 2, 3 and 4 items.
    func checkFourCases(_ locale: String, _ results: [String]) {
        let f = formatter(locale)
        let inputs = [[one], [one, two], [one, two, three], [one, two, three, four]]
        for (input, expected) in zip(inputs, results) { #expect(f.format(input) == expected, "\(locale) \(input.count)") }
    }

    @Test func TestRoot() {
        checkFourCases("und", [one, one + ", " + two, one + ", " + two + ", " + three, one + ", " + two + ", " + three + ", " + four])
    }

    @Test func TestEnglish() {
        checkFourCases("en", [one, one + " and " + two, one + ", " + two + ", and " + three, one + ", " + two + ", " + three + ", and " + four])
    }

    @Test func Test9946() {
        #expect(formatter("en").format(["{0}", "{1}", "{2}"]) == "{0}, {1}, and {2}")
    }

    @Test func TestEnglishUS() {
        checkFourCases("en-US", [one, one + " and " + two, one + ", " + two + ", and " + three, one + ", " + two + ", " + three + ", and " + four])
    }

    /// A region that overrides only some of the patterns of its parent (#12994).
    @Test func TestEnglishGB() {
        checkFourCases("en-GB", [one, one + " and " + two, one + ", " + two + " and " + three, one + ", " + two + ", " + three + " and " + four])
    }

    @Test func TestNynorsk() {
        checkFourCases("nn", [one, one + " og " + two, one + ", " + two + " og " + three, one + ", " + two + ", " + three + " og " + four])
    }

    /// A region that overrides only some of the patterns of its parent (#12994).
    @Test func TestChineseTradHK() {
        let and = "\u{53CA}", comma = "\u{3001}"
        checkFourCases("zh-Hant-HK", [one, one + and + two, one + comma + two + and + three, one + comma + two + comma + three + and + four])
    }

    @Test func TestRussian() {
        let and = " \u{0438} "
        checkFourCases("ru", [one, one + and + two, one + ", " + two + and + three, one + ", " + two + ", " + three + and + four])
    }

    @Test func TestMalayalam() {
        checkFourCases("ml", [one, one + ", " + two, one + ", " + two + ", " + three, one + ", " + two + ", " + three + ", " + four])
    }

    @Test func TestZulu() {
        checkFourCases("zu", [one, one + " ne-" + two, one + ", " + two + ", ne-" + three, one + ", " + two + ", " + three + ", ne-" + four])
    }

    @Test func TestDifferentStyles() {
        let input = ["rouge", "jaune", "bleu", "vert"]
        #expect(formatter("fr", .and, .wide).format(input) == "rouge, jaune, bleu et vert")
        #expect(formatter("fr", .or, .wide).format(input) == "rouge, jaune, bleu ou vert")
        #expect(formatter("fr", .unit, .wide).format(input) == "rouge, jaune, bleu et vert")
        #expect(formatter("fr", .unit, .narrow).format(input) == "rouge jaune bleu vert")
        #expect(formatter("fr", .unit, .short).format(input) == "rouge, jaune, bleu et vert")
    }

    @Test func TestCreateStyled() {
        let cases: [(String, ListPatternFormatter.ListType, ListPatternFormatter.Width, String, String, String)] = [
            ("pt", .and, .wide, "A, B e C", "A e B", "A"), ("pt", .and, .short, "A, B e C", "A e B", "A"),
            ("pt", .and, .narrow, "A, B, C", "A, B", "A"), ("pt", .or, .wide, "A, B ou C", "A ou B", "A"),
            ("pt", .or, .short, "A, B ou C", "A ou B", "A"), ("pt", .or, .narrow, "A, B ou C", "A ou B", "A"),
            ("pt", .unit, .wide, "A, B e C", "A e B", "A"), ("pt", .unit, .short, "A, B e C", "A e B", "A"),
            ("pt", .unit, .narrow, "A B C", "A B", "A"),
            ("en", .and, .wide, "A, B, and C", "A and B", "A"), ("en", .and, .short, "A, B, & C", "A & B", "A"),
            ("en", .and, .narrow, "A, B, C", "A, B", "A"), ("en", .or, .wide, "A, B, or C", "A or B", "A"),
            ("en", .or, .short, "A, B, or C", "A or B", "A"), ("en", .or, .narrow, "A, B, or C", "A or B", "A"),
            ("en", .unit, .wide, "A, B, C", "A, B", "A"), ("en", .unit, .short, "A, B, C", "A, B", "A"),
            ("en", .unit, .narrow, "A B C", "A B", "A"),
        ]
        for (locale, type, width, three, two, one) in cases {
            let f = formatter(locale, type, width)
            #expect(f.format(["A", "B", "C"]) == three, "\(locale) \(type) \(width)")
            #expect(f.format(["A", "B"]) == two, "\(locale) \(type) \(width)")
            #expect(f.format(["A"]) == one, "\(locale) \(type) \(width)")
        }
    }

    /// The Spanish "e" and "u", the Hebrew "ו-": in every width, and in 4 spellings of each locale.
    @Test func TestContextual() {
        let es = ["es", "es-419", "es-PY", "es-DO"], he = ["he", "he-IL", "iw", "iw-IL"]
        let cases: [([String], ListPatternFormatter.ListType, String, [String])] = [
            (es, .and, "fascinante e increíblemente", ["fascinante", "increíblemente"]),
            (es, .and, "Comunicaciones Industriales e IIoT", ["Comunicaciones Industriales", "IIoT"]),
            (es, .and, "España e Italia", ["España", "Italia"]),
            (es, .and, "hijas intrépidas e hijos solidarios", ["hijas intrépidas", "hijos solidarios"]),
            (es, .and, "a un hombre e hirieron a otro", ["a un hombre", "hirieron a otro"]),
            (es, .and, "hija e hijo", ["hija", "hijo"]),
            (es, .and, "esposa, hija e hijo", ["esposa", "hija", "hijo"]),
            // The exceptions of "y".
            (es, .and, "oro y hierro", ["oro", "hierro"]),
            (es, .and, "agua y hielo", ["agua", "hielo"]),
            (es, .and, "colágeno y hialurónico", ["colágeno", "hialurónico"]),
            (es, .or, "desierto u oasis", ["desierto", "oasis"]),
            (es, .or, "oasis, desierto u océano", ["oasis", "desierto", "océano"]),
            (es, .or, "7 u 8", ["7", "8"]),
            (es, .or, "7 u 80", ["7", "80"]),
            (es, .or, "7 u 800", ["7", "800"]),
            (es, .or, "6, 7 u 8", ["6", "7", "8"]),
            (es, .or, "10 u 11", ["10", "11"]),
            (es, .or, "10 o 111", ["10", "111"]),
            (es, .or, "10 o 11.2", ["10", "11.2"]),
            (es, .or, "9, 10 u 11", ["9", "10", "11"]),
            (he, .and, "a, b ו-c", ["a", "b", "c"]),
            (he, .and, "a ו-b", ["a", "b"]),
            (he, .and, "1, 2 ו-3", ["1", "2", "3"]),
            (he, .and, "1 ו-2", ["1", "2"]),
            (he, .and, "אהבה ומקווה", ["אהבה", "מקווה"]),
            (he, .and, "אהבה, מקווה ואמונה", ["אהבה", "מקווה", "אמונה"]),
        ]
        for width in [ListPatternFormatter.Width.wide, .short, .narrow] {
            for (locales, type, expected, items) in cases {
                for locale in locales {
                    #expect(formatter(locale, type, width).format(items) == expected, "\(locale) \(type) \(width)")
                }
            }
        }
    }
}

@Suite struct ListFormatterCTests {
    /// TestUListFmt of ulistfmttest.c: listFmtTestEntries.
    @Test func TestUListFmt() {
        let strings = ["A", "Bb", "Ccc", "Dddd", "Eeeee"]
        let entries: [(String, Int, String)] = [
            ("en", 5, "A, Bb, Ccc, Dddd, and Eeeee"), ("en", 2, "A and Bb"),
            ("de", 5, "A, Bb, Ccc, Dddd und Eeeee"), ("de", 2, "A und Bb"),
            ("ja", 5, "A\u{3001}Bb\u{3001}Ccc\u{3001}Dddd\u{3001}Eeeee"), ("ja", 2, "A\u{3001}Bb"),
            ("zh", 5, "A\u{3001}Bb\u{3001}Ccc\u{3001}Dddd\u{548C}Eeeee"), ("zh", 2, "A\u{548C}Bb"),
        ]
        for (locale, count, expected) in entries {
            #expect(formatter(locale).format(Array(strings.prefix(count))) == expected, "\(locale) \(count)")
        }
    }

    /// TestUListOpenStyled: the text (not the field positions).
    @Test func TestUListOpenStyled() {
        #expect(formatter("en", .or, .short).format(["A", "B", "C"]) == "A, B, or C")
    }
}

/// ICU4C's lists in 8 locales, 9 styles and the cases of Verification/list-cases.txt (Tests/Golden/lists-icu4c.txt, written
/// by Scripts/verify-icu4c.sh lists).
@Suite struct ListGoldenTests {
    @Test func againstICU4C() throws {
        let cases = try String(contentsOfFile: LoadedData.checkout + "/Verification/list-cases.txt", encoding: .utf8).split(separator: "\n").map { line in
            line == "(none)" ? [] : line.unicodeScalars.split(separator: "|", omittingEmptySubsequences: false).map { String(String.UnicodeScalarView($0)) }
        }
        let styles: [String: (ListPatternFormatter.ListType, ListPatternFormatter.Width)] = [
            "standard": (.and, .wide), "standard-short": (.and, .short), "standard-narrow": (.and, .narrow),
            "or": (.or, .wide), "or-short": (.or, .short), "or-narrow": (.or, .narrow),
            "unit": (.unit, .wide), "unit-short": (.unit, .short), "unit-narrow": (.unit, .narrow)]
        var count = 0, wrong: [String] = []
        for line in golden("lists-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let (type, width) = try #require(styles[f[1]])
            let text = formatter(f[0], type, width).format(cases[Int(f[2])! - 1])
            // By code points: Swift's == compares by canonical equivalence.
            if !text.unicodeScalars.elementsEqual(f[3].unicodeScalars) { wrong.append("\(f[0]) \(f[1]) \(f[2]): \(text) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 8 * 9 * 36)
    }
}

/// The place of each item (decision 167): ICU4C's TestFieldPositionIteratorWith1Item ... With3ItemsPatternShift. The values
/// are ICU4C's (the element fields of its tests; the literal fields are the rest of the text). Every case in every locale
/// is compared with ICU4C's FormattedList by Scripts/verify-icu4c.sh lists.
@Suite struct ListFieldPositionTest {
    func offsets(_ result: (text: String, items: [Range<String.Index>])) -> [[Int]] {
        result.items.map { [result.text.utf16.distance(from: result.text.startIndex, to: $0.lowerBound), result.text.utf16.distance(from: result.text.startIndex, to: $0.upperBound)] }
    }

    @Test func TestFieldPositionIteratorWith1Item() {
        let result = full.listFormat.formatter(inLocaleIdentifier: "en").formatToParts(["cc"])
        #expect(result.text == "cc" && offsets(result) == [[0, 2]])
    }

    @Test func TestFieldPositionIteratorWith2Items() {
        let result = full.listFormat.formatter(inLocaleIdentifier: "en").formatToParts(["bbb", "cc"])
        #expect(result.text == "bbb and cc" && offsets(result) == [[0, 3], [8, 10]])
    }

    @Test func TestFieldPositionIteratorWith3Items() {
        let result = full.listFormat.formatter(inLocaleIdentifier: "en").formatToParts(["a", "bbb", "cc"])
        #expect(result.text == "a, bbb, and cc" && offsets(result) == [[0, 1], [3, 6], [12, 14]])
    }

    @Test func TestFieldPositionIteratorWith2ItemsPatternShift() {
        let result = full.listFormat.formatter(inLocaleIdentifier: "ur-IN").formatToParts(["bbb", "cc"])
        #expect(result.text.unicodeScalars.elementsEqual("bbb اور cc".unicodeScalars) && offsets(result) == [[0, 3], [8, 10]])
    }

    @Test func TestFieldPositionIteratorWith3ItemsPatternShift() {
        let result = full.listFormat.formatter(inLocaleIdentifier: "ur-IN").formatToParts(["a", "bbb", "cc"])
        #expect(result.text.unicodeScalars.elementsEqual("a، bbb، اور cc".unicodeScalars) && offsets(result) == [[0, 1], [3, 6], [12, 14]])
    }

    /// Any sequence of items, and an empty item's empty range.
    @Test func sequencesAndEmptyItems() {
        let formatter = full.listFormat.formatter(inLocaleIdentifier: "en")
        #expect(formatter.format(Set(["b"])) == "b" && formatter.format(["a", "b", "c"].lazy.map { $0.uppercased() }) == "A, B, and C")
        let result = formatter.formatToParts(["x", ""])
        #expect(result.text == "x and " && result.items.count == 2 && result.items[1].isEmpty)
    }
}

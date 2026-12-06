// ICU4C's measfmttest.cpp, the tests that format one measure with MeasureFormat (Tests/Golden/measfmttest-cases.tsv,
// taken out by Verification/measfmttest_cases.py): a MeasureFormat with a width is the number skeleton
// "unit/<identifier> unit-width-…" here, as ICU4C's MeasureFormat is a LocalizedNumberFormatter inside.

import Testing
import DataKit
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import Units
import TestSupport

@Suite struct MeasureFormatTests {
    @Test func oneMeasure() throws {
        var counts: [String: Int] = [:]
        for line in golden("measfmttest-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let formatter = try #require(numberFormatter(skeleton: f[2], locale: f[1]), "\(f[0]) \(f[2])")
            #expect(formatter.format(Double(f[3])!) == f[4], "\(f[0]) \(f[1]) \(f[2]) \(f[3])")
            counts[f[0], default: 0] += 1
        }
        #expect(counts == ["TestGram": 2, "TestGreek": 56, "Test20332_PersonUnits": 12, "TestSimplePer": 16, "TestNumeratorPlurals": 4,
                           "TestUnitPerUnitResolution": 1, "TestIndividualPluralFallback": 1, "Test10219FractionalPlurals": 6], "\(counts)")
    }

    /// MeasureFormat::formatMeasures: several measures in one text.
    func measures(_ list: [(Double, String)], _ width: NumberOptions.CurrencyWidth, _ locale: String, last: NumberOptions? = nil) throws -> String {
        var options = last ?? NumberOptions()
        options.currencyWidth = width
        return try #require(full.unitFormat.format(measures: list.map { (value: $0.0, unitIdentifier: $0.1) }, options, inLocaleIdentifier: LocaleForm.bcp47(locale)))
    }

    /// MeasureFormat with the numeric width: hours, minutes and seconds in the locale's pattern; else the narrow width.
    func numeric(_ list: [(Double, String)], _ locale: String, maxFraction: Int = 3) throws -> String {
        var options = NumberOptions()
        options.precision = .fraction(min: 0, max: maxFraction)
        return try #require(full.unitFormat.formatNumeric(measures: list.map { (value: $0.0, unitIdentifier: $0.1) }, options, inLocaleIdentifier: LocaleForm.bcp47(locale)))
    }

    @Test func TestNumericTime() throws {
        let (h, m, s, fh, fm, fs) = ((112.0, "hour"), (113.0, "minute"), (114.0, "second"), (112.8765, "hour"), (113.8765, "minute"), (114.8765, "second"))
        let cases: [([(Double, String)], String)] = [
            ([h], "112h"), ([m], "113m"), ([s], "114s"), ([fh], "112.876h"), ([fm], "113.876m"), ([fs], "114.876s"),
            ([h, m], "112:113"), ([h, s], "112:00:114"), ([m, s], "113:114"), ([h, fm], "112:113.876"), ([h, fs], "112:00:114.876"),
            ([m, fs], "113:114.876"), ([fh, m], "112:113"), ([fh, s], "112:00:114"), ([fm, s], "113:114"), ([fh, fm], "112:113.876"),
            ([fh, fs], "112:00:114.876"), ([fm, fs], "113:114.876"), ([h, m, s], "112:113:114"), ([fh, fm, fs], "112:113:114.876"),
        ]
        for (list, expected) in cases { #expect(try numeric(list, "en") == expected, "\(list)") }
    }

    /// Lithuanian pads the hour with a zero; Danish has "." between hours and minutes.
    @Test func TestNumericTimeSomeSpecialFormats() throws {
        let list: [(Double, String)] = [(2.8765432, "hour"), (3.8765432, "minute")]
        #expect(try numeric(list, "lt") == "02:03,877")
        #expect(try numeric(list, "da") == "2.03,877")
    }

    @Test func TestManyLocaleDurations() throws {
        let list: [(Double, String)] = [(5, "hour"), (37, "minute")]
        let cases: [(String, String, String)] = [
            ("da", "5 t og 37 m", "5.37"), ("de", "5h, 37 Min.", "5:37"), ("en", "5h 37m", "5:37"), ("en_GB", "5h 37m", "5:37"),
            ("es", "5h 37min", "5:37"), ("fi", "5t 37min", "5.37"), ("fr", "5h 37min", "5:37"), ("is", "5 klst. og 37 m\u{ED}n.", "5:37"),
            ("ja", "5h37m", "5:37"), ("nb", "5t, 37m", "5:37"), ("nl", "5 u, 37 m", "5:37"), ("nn", "5t 37m", "5:37"), ("sv", "5h 37m", "5:37"),
            ("zh", "5\u{5C0F}\u{65F6}37\u{5206}\u{949F}", "5:37"),
        ]
        for (locale, narrow, numericText) in cases {
            #expect(try measures(list, .narrow, locale) == narrow, "\(locale)")
            #expect(try numeric(list, locale) == numericText, "\(locale)")
        }
    }

    /// TestFormatPeriodEn (Tests/Golden/measfmttest-periods.tsv, taken out by Verification/measfmttest_periods.py): 8
    /// tables of en, de, bn, bn-u-nu-latn in the 4 widths, with at most 4 fraction digits. Not the 2 with spelled-out numbers.
    @Test func TestFormatPeriodEn() throws {
        let widths: [String: NumberOptions.CurrencyWidth] = ["wide": .fullName, "short": .short, "narrow": .narrow]
        var count = 0, wrong: [String] = []
        for line in golden("measfmttest-periods.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let list = f[3].split(separator: ",").map { part -> (Double, String) in
                let pieces = part.split(separator: " ")
                return (Double(pieces[0])!, String(pieces[1]))
            }
            var options = NumberOptions()
            options.precision = .fraction(min: 0, max: 4)
            let text: String
            if f[2] == "numeric" {
                text = try numeric(list, f[1], maxFraction: 4)
            } else {
                text = try measures(list, widths[f[2]]!, f[1], last: options)
            }
            if text != f[4] { wrong.append("\(f[0]) \(f[3]): \(text) | ICU4C \(f[4])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(count == 71)
    }

    /// The last measure with exactly 2 fraction digits; the others whole numbers, rounded toward zero.
    @Test func TestDoubleZero() throws {
        var twoDigits = NumberOptions()
        twoDigits.precision = .fraction(min: 2, max: 2)
        #expect(try measures([(4.7, "hour"), (23, "minute"), (16, "second")], .fullName, "en", last: twoDigits) == "4 hours, 23 minutes, 16.00 seconds")
        #expect(try measures([(-4.7, "hour"), (23, "minute"), (16, "second")], .fullName, "en", last: twoDigits) == "-4 hours, 23 minutes, 16.00 seconds")
    }

    @Test func TestExamplesInDocs() throws {
        #expect(try measures([(23, "celsius")], .short, "fr") == "23\u{202F}\u{00B0}C")
        #expect(try measures([(70, "fahrenheit")], .short, "fr") == "70\u{202F}\u{00B0}F")
        #expect(try measures([(70, "foot"), (5.3, "inch")], .fullName, "fr") == "70 pieds et 5,3\u{00A0}pouces")
        #expect(try measures([(1, "foot"), (1, "inch")], .fullName, "fr") == "1\u{00A0}pied et 1\u{00A0}pouce")
        #expect(try measures([(1, "foot"), (1, "inch")], .narrow, "fr") == "1\u{2032} 1\u{2033}")
        #expect(try measures([(1, "inch"), (2, "foot")], .fullName, "en-US") == "1 inch, 2 feet")
    }

    @Test func TestMultiples() throws {
        let list: [(Double, String)] = [(2, "mile"), (1, "foot"), (2.3, "inch")]
        #expect(try measures(list, .fullName, "en") == "2 miles, 1 foot, 2.3 inches")
        #expect(try measures(list, .short, "en") == "2 mi, 1 ft, 2.3 in")
        #expect(try measures(list, .narrow, "en") == "2mi 1\u{2032} 2.3\u{2033}")
        #expect(try measures(list, .fullName, "ru") == "2 \u{043C}\u{0438}\u{043B}\u{0438} 1 \u{0444}\u{0443}\u{0442} 2,3 \u{0434}\u{044E}\u{0439}\u{043C}\u{0430}")
        #expect(try measures(list, .short, "ru") == "2 \u{043C}\u{0438} 1 \u{0444}\u{0442} 2,3 \u{0434}\u{044E}\u{0439}\u{043C}.")
        #expect(try measures(list, .narrow, "ru") == "2 \u{043C}\u{0438} 1 \u{0444}\u{0442} 2,3 \u{0434}\u{044E}\u{0439}\u{043C}.")
    }

    @Test func Test21223_FrenchDuration() throws {
        #expect(try measures([(5, "hour"), (10, "minute")], .narrow, "fr-FR") == "5h 10min")
    }

    @Test func TestFormatMeasuresZeroArg() throws {
        #expect(try measures([], .fullName, "en") == "")
    }

    /// The display name of a unit (MeasureFormat::getUnitDisplayName).
    @Test func TestDisplayNames() {
        let cases: [(String, String, NumberOptions.CurrencyWidth, String)] = [
            ("year", "en", .fullName, "years"),
            ("year", "ja", .fullName, "\u{5E74}"),
            ("year", "es", .fullName, "a\u{00F1}os"),
            ("year", "pt", .fullName, "anos"),
            ("year", "pt-PT", .fullName, "anos"),
            ("ampere", "en", .fullName, "amperes"),
            ("ampere", "ja", .fullName, "\u{30A2}\u{30F3}\u{30DA}\u{30A2}"),
            ("ampere", "es", .fullName, "amperios"),
            ("ampere", "pt", .fullName, "amperes"),
            ("ampere", "pt-PT", .fullName, "amperes"),
            ("meter-per-second-squared", "pt", .fullName, "metros por segundo ao quadrado"),
            ("meter-per-second-squared", "pt-PT", .fullName, "metros por segundo quadrado"),
            ("square-kilometer", "pt", .narrow, "km\u{00B2}"),
            ("square-kilometer", "pt", .short, "km\u{00B2}"),
            ("square-kilometer", "pt", .fullName, "quil\u{00F4}metros quadrados"),
            ("second", "pt-PT", .narrow, "s"),
            ("second", "pt-PT", .short, "s"),
            ("second", "pt-PT", .fullName, "segundos"),
            ("second", "pt", .narrow, "s"),
            ("second", "pt", .short, "s"),
            ("second", "pt", .fullName, "segundos"),
        ]
        for (unit, locale, width, expected) in cases {
            #expect(full.unitFormat.displayName(ofUnitIdentifier: unit, width: width, inLocaleIdentifier: LocaleForm.bcp47(locale)) == expected, "\(unit) \(locale) \(width)")
        }
    }
}


extension MeasureFormatTests {
    @Test func TestFormatSingleArg() throws {
        #expect(try #require(numberFormatter(skeleton: "measure-unit/length-foot unit-width-full-name", locale: "en")).format(3.5) == "3.5 feet")
    }

    /// A currency amount: MeasureFormat takes ICU4C's currency format of its width (wide: the plural name, short: the
    /// ISO code, narrow and numeric: the symbol).
    @Test func TestCurrencies() throws {
        let widths = [("currency/USD unit-width-full-name", ["-1.00 US dollars", "1.00 US dollars", "2.00 US dollars"]),
                      ("currency/USD unit-width-iso-code", ["-USD\u{A0}1.00", "USD\u{A0}1.00", "USD\u{A0}2.00"]),
                      ("currency/USD", ["-$1.00", "$1.00", "$2.00"])]
        for (skeleton, expected) in widths {
            let formatter = try #require(numberFormatter(skeleton: skeleton, locale: "en"))
            #expect([-1.0, 1.0, 2.0].map { formatter.format($0) } == expected, "\(skeleton)")
        }
    }

    /// Several measures with grouping separators (the field position of the test is not here).
    @Test func TestGroupingSeparator() throws {
        let list: [(Double, String)] = [(2147483647, "year"), (-2147483648, "month"), (-987, "day"), (1362, "hour"), (987, "minute")]
        #expect(try measures(list, .short, "en") == "2,147,483,647 yrs, -2,147,483,648 mths, -987 days, 1,362 hr, 987 min")
    }
}

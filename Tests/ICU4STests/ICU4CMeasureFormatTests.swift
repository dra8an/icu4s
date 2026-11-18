// ICU4C's measfmttest.cpp, the tests that format one measure with MeasureFormat (Tests/Golden/measfmttest-cases.tsv,
// taken out by Verification/measfmttest_cases.py): a MeasureFormat with a width is the number skeleton
// "unit/<identifier> unit-width-…" here, as ICU4C's MeasureFormat is a LocalizedNumberFormatter inside.

import Testing
@testable import ICU4SNumbers
import ICU4SUnits
import ICU4STestSupport

@Suite struct ICU4CMeasureFormatTests {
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
    func measures(_ list: [(Double, String)], _ width: ICUNumberOptions.CurrencyWidth, _ locale: String, last: ICUNumberOptions? = nil) throws -> String {
        var options = last ?? ICUNumberOptions()
        options.currencyWidth = width
        return try #require(full.unitFormat.format(measures: list.map { (value: $0.0, unitIdentifier: $0.1) }, options, inLocaleIdentifier: locale))
    }

    /// The last measure with exactly 2 fraction digits; the others whole numbers, rounded toward zero.
    @Test func TestDoubleZero() throws {
        var twoDigits = ICUNumberOptions()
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
        let cases: [(String, String, ICUNumberOptions.CurrencyWidth, String)] = [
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
            #expect(full.unitFormat.displayName(ofUnitIdentifier: unit, width: width, inLocaleIdentifier: locale) == expected, "\(unit) \(locale) \(width)")
        }
    }
}


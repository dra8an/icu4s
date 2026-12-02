// numrgts.cpp of ICU4C: the regressions of NumberFormat and DecimalFormat that format a number. The default locale of
// a test is en-US. What a test does beside formatting (parsing, round trips, writing a pattern back, field positions,
// the setters of symbols) is not here.

import Testing
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport

@Suite struct NumberRegressionTests {
    @Test func Test4088161() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMinimumFractionDigits(0)
        format.properties.setMaximumFractionDigits(17)
        #expect(format.format(100.0) == "100")
    }

    @Test func Test4087535() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMinimumIntegerDigits(0)
        #expect(!format.format(0.0).isEmpty && !format.format(0.1).isEmpty)
    }

    @Test func Test4071492() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMaximumFractionDigits(4)
        #expect(format.format(0.00159999) == "0.0016")
    }

    /// The localized pattern "# ###,00;(# ###,00)" of fr (applyLocalizedPattern) is "#,###.00;(#,###.00)".
    @Test func Test4086575() throws {
        let format = try DecimalFormatModel("#,###.00;(#,###.00)", "fr")
        #expect(format.format(1234) == "1\u{202F}234,00")
        #expect(format.format(-1234) == "(1\u{202F}234,00)")
    }

    /// The number that the test parses from "123.55456", with at most 999 digits on each side.
    @Test func Test4068693() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMaximumFractionDigits(999)
        format.properties.setMaximumIntegerDigits(999)
        #expect(format.format(123.55456) == "123.55456")
    }

    @Test func Test4090489() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMinimumFractionDigits(10)
        format.properties.setMaximumFractionDigits(999)
        format.properties.groupingUsed = false
        #expect(format.format(1.000000000000001E7) == "10000000.0000000100")
    }

    /// The number, currency and percent styles of 4 locales with an old currency.
    @Test func Test4070798_4071005_4071014_4071859() {
        let cases: [(String, String?, String, String, Double, String)] = [
            ("fr-FR", "FRF", "-5\u{202F}789,988", "5\u{202F}789,99\u{A0}F", 5789.9876, "-578\u{202F}999\u{A0}%"),
            ("fr-CA", nil, "-5\u{A0}789,988", "5\u{A0}789,99\u{A0}$", 5789.9876, "-578\u{A0}999\u{A0}%"),
            ("de-DE", "DEM", "-5.789,988", "5.789,99\u{A0}DM", 5789.9876, "-578.999\u{A0}%"),
            // Decision 209: a style follows the locale's rule for numbers with 4 digits; ICU4C's DecimalFormat gives "-5.789,988" and "-ITL 5.790" for it-IT.
            ("it-IT", "ITL", "-5789,988", "-ITL\u{A0}5790", -5789.9876, "-578.999%"),
        ]
        for (locale, currency, number, money, amount, percent) in cases {
            let identifier = currency.map { "\(locale)-u-cu-\($0.lowercased())" } ?? locale
            #expect(DecimalFormatModel(style: 0, identifier).format(-5789.9876) == number, "\(locale)")
            #expect(DecimalFormatModel(style: 3, locale, currencyKeyword: currency).format(amount) == money, "\(locale)")
            #expect(DecimalFormatModel(style: 1, identifier).format(-5789.9876) == percent, "\(locale)")
        }
    }

    @Test func Test4074454() throws {
        #expect(try DecimalFormatModel("#,#00.00 p''ieces;-#,#00.00 p''ieces").format(3456.78) == "3,456.78 p'ieces")
    }

    /// Negative zero, and a negative number that rounds to zero, keep the sign (also with the positive prefix "+").
    @Test func Test4106658_4106667_4147706() throws {
        var format = DecimalFormatModel(style: 0, "en-US")
        #expect(format.format(-0.0) == "-0" && format.format(-0.0001) == "-0")
        format.properties.positivePrefix = "+"
        #expect(format.format(-0.0) == "-0")
        let pattern = try DecimalFormatModel("#,##0.0##", "en")
        #expect(pattern.format(-0.0) == "-0.0" && pattern.format(-0.0001) == "-0.0")
    }

    @Test func Test4125885() throws {
        #expect(try DecimalFormatModel("000.00").format(12.34) == "012.34")
        #expect(try DecimalFormatModel("+000.00%;-000.00%").format(0.1234) == "+012.34%")
    }

    @Test func Test4134034() throws {
        let format = try DecimalFormatModel("##,###,###.00")
        #expect(format.format(9.02) == "9.02" && format.format(0) == ".00")
    }

    @Test func Test4134300() throws {
        for (pattern, expected) in [("#.00", "1.20"), ("0.00", "1.20"), ("00.00", "01.20"), ("#0.0#", "1.2"), ("#0.00", "1.20")] {
            #expect(try DecimalFormatModel(pattern).format(1.2) == expected, "\(pattern)")
        }
    }

    /// An empty pattern with the symbols of en.
    @Test func Test4140009() throws {
        let format = try DecimalFormatModel("", "en")
        #expect(format.format(123.456) == "123.456")
        #expect(format.format(-123.456) == "-123.456")
    }

    /// A decimal number of more digits than the default format shows: its last digits stay.
    @Test func Test4141750() {
        #expect(DecimalFormatModel(style: 0, "en-US").format(decimal: "12345.67").hasSuffix("67"))
    }

    @Test func Test4179818() throws {
        for (value, pattern, expected) in [(1.2511, "#.#", "1.3"), (1.2501, "#.#", "1.3"), (0.9999, "#", "1")] {
            #expect(try DecimalFormatModel(pattern, "en-US").format(value) == expected, "\(value) \(pattern)")
        }
    }

    @Test func Test4217661() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMaximumFractionDigits(2)
        for (value, expected) in [(0.001, "0"), (1.001, "1"), (0.006, "0.01"), (1.006, "1.01")] {
            #expect(format.format(value) == expected, "\(value)")
        }
    }

    @Test func Test4161100() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMinimumFractionDigits(1)
        format.properties.setMaximumFractionDigits(1)
        #expect(format.format(-0.09) == "-0.1")
    }

    /// "0." rounds half to even.
    @Test func Test4243011() throws {
        let format = try DecimalFormatModel("0.", "en-US")
        let cases: [(Double, String)] = [(-2.5, "-2."), (-1.5, "-2."), (-0.5, "-0."), (0.5, "0."), (1.5, "2."), (2.5, "2."), (3.5, "4."), (4.5, "4.")]
        for (value, expected) in cases { #expect(format.format(value) == expected, "\(value)") }
    }

    @Test func Test4243108() throws {
        #expect(try DecimalFormatModel("#.#", "en-US").format(0.0) == "0")
    }
}

// numfmtst.cpp of ICU4C: the tests that format a number with a NumberFormat or a DecimalFormat.
// Each test has the name of the ICU4C test; the expected texts are those of the C++ file.
// What a test does beside formatting (parsing, writing a pattern, the getters) is not here.

import Foundation
import Testing
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport

/// ICU4C's DecimalFormat, for the tests: a locale, the properties, and a currency that is set.
struct DecimalFormatModel {
    var locale: String
    var properties: DecimalFormatProperties
    var currency: String?

    /// `DecimalFormat(pattern, DecimalFormatSymbols(locale))`.
    init(_ pattern: String, _ locale: String = "en-US") throws {
        self.locale = locale
        properties = try #require(DecimalFormatProperties(pattern: pattern), "\(pattern)")
    }

    /// A DecimalFormat with no pattern.
    init(locale: String) {
        self.locale = locale
        properties = DecimalFormatProperties()
    }

    /// `NumberFormat::createInstance(locale, style)`: 0 decimal, 1 percent, 2 scientific, 3 currency, 4 accounting.
    /// A currency style has the currency of the region of the locale, or the one of the keyword "currency".
    init(style: Int, _ locale: String, currencyKeyword: String? = nil) {
        self.locale = locale
        let made: NumberOptionsFormatter
        if style >= 3 {
            currency = currencyKeyword ?? full.currencyFormat.localCurrencyCode(inLocaleIdentifier: locale) ?? "XXX"
            made = full.currencyFormat.formatter(style: style == 3 ? .standard : .accounting, currencyCode: currency!, inLocaleIdentifier: locale)
        } else {
            made = full.numberFormat.formatter(style: NumberStyle(rawValue: style)!, inLocaleIdentifier: locale)
        }
        properties = made.options.decimalFormat ?? DecimalFormatProperties()
    }

    /// `applyPattern`: the digits of the pattern count also for money.
    mutating func applyPattern(_ pattern: String) throws {
        properties.apply(try #require(NumberPattern(pattern)), ignoreRounding: .never)
    }

    var formatter: NumberOptionsFormatter {
        var options = NumberOptions()
        options.decimalFormat = properties
        return currency.map { full.currencyFormat.resolve($0, options, locale) } ?? full.numberFormat.resolve(options, locale)
    }

    func format(_ value: Double) -> String { formatter.format(value) }
    func format(_ value: Int) -> String { formatter.format(value) }
    func format(decimal: String) -> String { formatter.format(decimal: decimal) ?? "ERROR" }
}

@Suite struct NumberFormatTests {
    @Test func TestQuotes() throws {
        #expect(try DecimalFormatModel("a'fo''o'b#").format(123) == "afo'ob123")
        #expect(try DecimalFormatModel("a''b#").format(123) == "a'b123")
    }

    @Test func TestPerMill() throws {
        #expect(try DecimalFormatModel("###.###\u{2030}").format(0.4857) == "485.7\u{2030}")
    }

    @Test func TestSecondaryGrouping() throws {
        var format = try DecimalFormatModel("#,##,###")
        #expect(format.format(123456789) == "12,34,56,789")
        try format.applyPattern("#,###")
        format.properties.secondaryGroupingSize = 4
        #expect(format.format(123456789) == "12,3456,789")
        #expect(DecimalFormatModel(style: 0, "hi-IN").format(1876543210) == "1,87,65,43,210")
    }

    @Test func TestExponent() throws {
        #expect(try DecimalFormatModel("0.###E0").format(1234) == "1.234E3" && DecimalFormatModel("0.###E+0").format(1234) == "1.234E+3")
    }

    @Test func TestRounding487() {
        var format = DecimalFormatModel(style: 0, "en-US")
        for (value, digits, expected) in [(0.00159999, 4, "0.0016"), (0.00995, 4, "0.01"), (12.3995, 3, "12.4"), (12.4999, 0, "12"), (-19.5, 0, "-20")] {
            format.properties.setMaximumFractionDigits(digits)
            #expect(format.format(value) == expected)
        }
    }

    @Test func TestInt64() throws {
        var format = try DecimalFormatModel("#.#E0")
        format.properties.setMaximumFractionDigits(20)
        for (value, expected) in [(0, "0E0"), (-1, "-1E0"), (1, "1E0"), (2147483647, "2.147483647E9"), (-2147483648, "-2.147483648E9"),
                                  (Int.max, "9.223372036854775807E18"), (Int.min, "-9.223372036854775808E18")] {
            #expect(format.format(value) == expected)
        }
    }

    @Test func TestPad() throws {
        func text(_ pattern: String, _ value: Double) throws -> String { try DecimalFormatModel(pattern).format(value) }
        #expect(try text("*^##.##", 0) == "^^^^0" && text("*^##.##", -1.3) == "^-1.3")
        #expect(try text("##0.0####E0*_ 'g-m/s^2'", 0) == "0.0E0______ g-m/s^2" && text("##0.0####E0*_ 'g-m/s^2'", 1.0 / 3) == "333.333E-3_ g-m/s^2")
        #expect(try text("##0.0####*_ 'g-m/s^2'", 0) == "0.0______ g-m/s^2" && text("##0.0####*_ 'g-m/s^2'", 1.0 / 3) == "0.33333__ g-m/s^2")
        let before = "*x#,###,###,##0.0#;*x(###,###,##0.0#)"
        for (value, expected) in [(-10, "xxxxxxxxxx(10.0)"), (-1000, "xxxxxxx(1,000.0)"), (-1000000, "xxx(1,000,000.0)"), (-100.37, "xxxxxxxx(100.37)"),
                                  (-10456.37, "xxxxx(10,456.37)"), (-1120456.37, "xx(1,120,456.37)"), (-112045600.37, "(112,045,600.37)"),
                                  (-1252045600.37, "(1,252,045,600.37)"), (10, "xxxxxxxxxxxx10.0"), (1000, "xxxxxxxxx1,000.0"), (1000000, "xxxxx1,000,000.0"),
                                  (100.37, "xxxxxxxxxx100.37"), (10456.37, "xxxxxxx10,456.37"), (1120456.37, "xxxx1,120,456.37"),
                                  (112045600.37, "xx112,045,600.37"), (10252045600.37, "10,252,045,600.37")] {
            #expect(try text(before, value) == expected)
        }
        let after = "#,###,###,##0.0#*x;(###,###,##0.0#*x)"
        for (value, expected) in [(-10, "(10.0xxxxxxxxxx)"), (-1000, "(1,000.0xxxxxxx)"), (-1000000, "(1,000,000.0xxx)"), (-100.37, "(100.37xxxxxxxx)"),
                                  (-10456.37, "(10,456.37xxxxx)"), (-1120456.37, "(1,120,456.37xx)"), (-112045600.37, "(112,045,600.37)"),
                                  (-1252045600.37, "(1,252,045,600.37)"), (10, "10.0xxxxxxxxxxxx"), (1000, "1,000.0xxxxxxxxx"), (1000000, "1,000,000.0xxxxx"),
                                  (100.37, "100.37xxxxxxxxxx"), (10456.37, "10,456.37xxxxxxx"), (1120456.37, "1,120,456.37xxxx"),
                                  (112045600.37, "112,045,600.37xx"), (10252045600.37, "10,252,045,600.37")] {
            #expect(try text(after, value) == expected)
        }
    }

    /// The patterns with padding that are not valid.
    @Test func TestPatterns2() {
        #expect(DecimalFormatProperties(pattern: "$*^$#") == nil && DecimalFormatProperties(pattern: "#$*^$") == nil)
        for (pattern, position, width, pad) in [("*^#", 0, 1, "^"), ("$*^#", 1, 2, "^"), ("#*^", 2, 1, "^"), ("#$*^", 3, 2, "^"),
                                                ("'pre'#,##0*x'post'", 2, 12, "x"), ("''#0*x", 2, 3, "x"), ("'I''ll'*a###.##", 1, 10, "a")] {
            let properties = DecimalFormatProperties(pattern: pattern)
            #expect(properties?.padPosition == position && properties?.formatWidth == width && properties?.padString == pad, "\(pattern)")
        }
    }

    @Test func TestCurrencyObject() {
        // expectCurrency of ICU4C: the currency of a locale is set, and a no-break space counts as a space.
        func text(_ format: DecimalFormatModel, _ currencyOf: String?) -> String {
            var changed = format
            if let currencyOf { changed.currency = full.currencyFormat.localCurrencyCode(inLocaleIdentifier: currencyOf) }
            return changed.format(1234.56).replacing("\u{A0}", with: " ")
        }
        let american = DecimalFormatModel(style: 3, "en-US")
        #expect(text(american, nil) == "$1,234.56" && text(american, "fr-FR") == "\u{20AC}1,234.56" && text(american, "ja-JP") == "\u{A5}1,235")
        #expect(text(american, "fr-CH") == "CHF 1,234.56" && text(american, "en-US") == "$1,234.56")
        let french = DecimalFormatModel(style: 3, "fr-FR")
        #expect(text(french, nil) == "1\u{202F}234,56 \u{20AC}" && text(french, "ja-JP") == "1\u{202F}235 JPY" && text(french, "fr-CH") == "1\u{202F}234,56 CHF")
        #expect(text(french, "en-US") == "1\u{202F}234,56 $US" && text(french, "fr-FR") == "1\u{202F}234,56 \u{20AC}")
    }

    @Test func TestSignificantDigits() {
        let input: [Double] = [0, 0, 0.1, -0.1, 123, -123, 12345, -12345, 123.45, -123.45, 123.44501, -123.44501, 0.001234, -0.001234,
                               0.00000000123, -0.00000000123, 0.0000000000000000000123, -0.0000000000000000000123, 1.2, -1.2,
                               0.0000000012344501, -0.0000000012344501, 123445.01, -123445.01,
                               12344501000000000000000000000000000.0, -12344501000000000000000000000000000.0]
        let expected = ["0.00", "0.00", "0.100", "-0.100", "123", "-123", "12345", "-12345", "123.45", "-123.45", "123.45", "-123.45",
                        "0.001234", "-0.001234", "0.00000000123", "-0.00000000123", "0.0000000000000000000123", "-0.0000000000000000000123",
                        "1.20", "-1.20", "0.0000000012345", "-0.0000000012345", "123450", "-123450",
                        "12345000000000000000000000000000000", "-12345000000000000000000000000000000"]
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setSignificantDigitsUsed(true)
        format.properties.setMinimumSignificantDigits(3)
        format.properties.setMaximumSignificantDigits(5)
        format.properties.groupingUsed = false
        for (value, text) in zip(input, expected) { #expect(format.format(value) == text) }
        // A DecimalFormat with no pattern.
        var plain = DecimalFormatModel(locale: "en-US")
        plain.properties.setSignificantDigitsUsed(true)
        #expect(plain.format(9.87654321) == "9.87654")
        plain.properties.setMaximumSignificantDigits(3)
        #expect(plain.format(9.87654321) == "9.88")
        plain.properties.setSignificantDigitsUsed(true)
        #expect(plain.format(9.87654321) == "9.88")
        plain.properties.setMinimumSignificantDigits(2)
        #expect(plain.format(9) == "9.0")
        plain.properties.setSignificantDigitsUsed(true)
        #expect(plain.format(9) == "9.0")
        plain.properties.setSignificantDigitsUsed(false)
        #expect(plain.format(9.87654321) == "9.876543" && plain.format(9) == "9")
        plain.properties.setSignificantDigitsUsed(true)
        plain.properties.setMinimumSignificantDigits(2)
        #expect(plain.format(9.87654321) == "9.87654" && plain.format(9) == "9.0")
        plain.properties.setSignificantDigitsUsed(true)
        #expect(plain.format(9.87654321) == "9.87654" && plain.format(9) == "9.0")
    }

    @Test func TestShowZero() {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setSignificantDigitsUsed(true)
        format.properties.setMaximumSignificantDigits(3)
        #expect(format.format(0.0) == "0")
    }

    @Test func TestNonpositiveMultiplier() throws {
        var format = try DecimalFormatModel("0")
        // A multiplier of 0 is the multiplier 1.
        format.properties.setMultiplier(0)
        #expect(format.properties.multiplier == 1 && format.properties.magnitudeMultiplier == 0)
        format.properties.setMultiplier(-1)
        #expect(format.properties.multiplier == -1)
        for (value, expected) in [(Int.min, "9223372036854775808"), (Int.min + 1, "9223372036854775807"), (-123, "123"), (123, "-123"),
                                  (Int.max - 1, "-9223372036854775806"), (Int.max, "-9223372036854775807")] {
            #expect(format.format(value) == expected)
        }
        format.properties.setMultiplier(-2)
        for (value, expected) in [(-(Int.min / 2) - 1, "-9223372036854775806"), (-(Int.min / 2), "-9223372036854775808"), (-(Int.min / 2) + 1, "-9223372036854775810")] {
            #expect(format.format(value) == expected)
        }
        format.properties.setMultiplier(-7)
        for (value, expected) in [(-(Int.max / 7) - 1, "9223372036854775814"), (-(Int.max / 7), "9223372036854775807"), (-(Int.max / 7) + 1, "9223372036854775800")] {
            #expect(format.format(value) == expected)
        }
    }

    @Test func TestMultiplierWithScale() throws {
        var format = try DecimalFormatModel("0", "en")
        format.properties.setMultiplier(5)
        format.properties.multiplierScale = -1
        #expect(format.format(100) == "50")
    }

    @Test func Test10419RoundingWith0FractionDigits() {
        var format = DecimalFormatModel(style: 0, "en-US")
        for (mode, value, expected) in [(RoundingMode.ceiling, 1.488, "2"), (.down, 1.588, "1"), (.floor, 1.888, "1"), (.halfDown, 1.5, "1"),
                                        (.halfEven, 2.5, "2"), (.halfUp, 2.5, "3"), (.up, 1.5, "2")] {
            format.properties.roundingMode = mode
            format.properties.setMaximumFractionDigits(0)
            #expect(format.format(value) == expected)
        }
    }

    @Test func TestRoundingScientific10542() throws {
        var format = try DecimalFormatModel("0.00E0")
        let modes: [RoundingMode] = [.ceiling, .down, .floor, .halfDown, .halfEven, .halfUp, .up]
        func verify(_ values: [Double], _ expected: [String]) {
            for (row, mode) in modes.enumerated() {
                format.properties.roundingMode = mode
                for (column, value) in values.enumerated() {
                    #expect(format.format(value) == expected[row * values.count + column], "\(mode) \(value)")
                }
            }
        }
        verify([-0.003006, -0.003005, -0.003004, 0.003014, 0.003015, 0.003016], [
            "-3.00E-3", "-3.00E-3", "-3.00E-3", "3.02E-3", "3.02E-3", "3.02E-3",
            "-3.00E-3", "-3.00E-3", "-3.00E-3", "3.01E-3", "3.01E-3", "3.01E-3",
            "-3.01E-3", "-3.01E-3", "-3.01E-3", "3.01E-3", "3.01E-3", "3.01E-3",
            "-3.01E-3", "-3.00E-3", "-3.00E-3", "3.01E-3", "3.01E-3", "3.02E-3",
            "-3.01E-3", "-3.00E-3", "-3.00E-3", "3.01E-3", "3.02E-3", "3.02E-3",
            "-3.01E-3", "-3.01E-3", "-3.00E-3", "3.01E-3", "3.02E-3", "3.02E-3",
            "-3.01E-3", "-3.01E-3", "-3.01E-3", "3.02E-3", "3.02E-3", "3.02E-3"])
        verify([-3006.0, -3005, -3004, 3014, 3015, 3016], [
            "-3.00E3", "-3.00E3", "-3.00E3", "3.02E3", "3.02E3", "3.02E3",
            "-3.00E3", "-3.00E3", "-3.00E3", "3.01E3", "3.01E3", "3.01E3",
            "-3.01E3", "-3.01E3", "-3.01E3", "3.01E3", "3.01E3", "3.01E3",
            "-3.01E3", "-3.00E3", "-3.00E3", "3.01E3", "3.01E3", "3.02E3",
            "-3.01E3", "-3.00E3", "-3.00E3", "3.01E3", "3.02E3", "3.02E3",
            "-3.01E3", "-3.01E3", "-3.00E3", "3.01E3", "3.02E3", "3.02E3",
            "-3.01E3", "-3.01E3", "-3.01E3", "3.02E3", "3.02E3", "3.02E3"])
        verify([1e25, 1e25 + 1e15, 1e25 - 1e15], [
            "1.00E25", "1.01E25", "1.00E25",
            "1.00E25", "1.00E25", "9.99E24",
            "1.00E25", "1.00E25", "9.99E24",
            "1.00E25", "1.00E25", "1.00E25",
            "1.00E25", "1.00E25", "1.00E25",
            "1.00E25", "1.00E25", "1.00E25",
            "1.00E25", "1.01E25", "1.00E25"])
        verify([-1e25, -1e25 + 1e15, -1e25 - 1e15], [
            "-1.00E25", "-9.99E24", "-1.00E25",
            "-1.00E25", "-9.99E24", "-1.00E25",
            "-1.00E25", "-1.00E25", "-1.01E25",
            "-1.00E25", "-1.00E25", "-1.00E25",
            "-1.00E25", "-1.00E25", "-1.00E25",
            "-1.00E25", "-1.00E25", "-1.00E25",
            "-1.00E25", "-1.00E25", "-1.01E25"])
        verify([1e-25, 1e-25 + 1e-35, 1e-25 - 1e-35], [
            "1.00E-25", "1.01E-25", "1.00E-25",
            "1.00E-25", "1.00E-25", "9.99E-26",
            "1.00E-25", "1.00E-25", "9.99E-26",
            "1.00E-25", "1.00E-25", "1.00E-25",
            "1.00E-25", "1.00E-25", "1.00E-25",
            "1.00E-25", "1.00E-25", "1.00E-25",
            "1.00E-25", "1.01E-25", "1.00E-25"])
        verify([-1e-25, -1e-25 + 1e-35, -1e-25 - 1e-35], [
            "-1.00E-25", "-9.99E-26", "-1.00E-25",
            "-1.00E-25", "-9.99E-26", "-1.00E-25",
            "-1.00E-25", "-1.00E-25", "-1.01E-25",
            "-1.00E-25", "-1.00E-25", "-1.00E-25",
            "-1.00E-25", "-1.00E-25", "-1.00E-25",
            "-1.00E-25", "-1.00E-25", "-1.00E-25",
            "-1.00E-25", "-1.00E-25", "-1.01E-25"])
    }

    @Test func TestZeroScientific10547() throws {
        #expect(try DecimalFormatModel("0.00E0").format(-0.0) == "-0.00E0")
    }

    @Test func TestAccountingCurrency() {
        for (locale, value, expected) in [("en-US", 1234.5, "$1,234.50"), ("en-US", -1234.5, "($1,234.50)"), ("en-US", 0, "$0.00"), ("en-US", -0.2, "($0.20)"),
                                          ("ja-JP", 10000, "\u{FFE5}10,000"), ("ja-JP", -1000.5, "(\u{FFE5}1,000)"),
                                          ("de-DE", -23456.7, "-23.456,70\u{A0}\u{20AC}"), ("en-ID", 0, "Rp\u{A0}0"), ("en-ID", -0.2, "(Rp\u{A0}0)"),
                                          ("sh-ME", 0, "0,00\u{A0}\u{20AC}"), ("sh-ME", -0.2, "(0,20\u{A0}\u{20AC})")] {
            #expect(DecimalFormatModel(style: 4, locale).format(value) == expected, "\(locale) \(value)")
        }
    }

    @Test func TestCurrencyUsage() {
        let agent = 123.567
        // The Icelandic krona has no digits after the decimal point, for cash as well.
        var krona = DecimalFormatModel(style: 3, "en-US", currencyKeyword: "ISK")
        #expect(krona.format(agent) == "ISK\u{A0}124")
        krona.properties.currencyCash = true
        #expect(krona.format(agent) == "ISK\u{A0}124")
        // The Canadian dollar in cash is rounded to 0.05.
        var dollar = DecimalFormatModel(style: 3, "en-US", currencyKeyword: "CAD")
        #expect(dollar.format(agent) == "CA$123.57")
        dollar.properties.currencyCash = true
        #expect(dollar.format(agent) == "CA$123.55")
        dollar.properties.currencyCash = false
        #expect(dollar.format(agent) == "CA$123.57")
        dollar.currency = "PKR"
        #expect(dollar.format(agent) == "PKR\u{A0}123.57")
    }

    @Test func Test10727_RoundingZero() {
        var quantity = DecimalQuantity(-0.0)
        #expect(quantity.isNegative)
        quantity.round(toMagnitude: 0, .halfEven)
        #expect(quantity.isNegative)
    }

    @Test func TestSignAlwaysShown() throws {
        var format = try DecimalFormatModel("0")
        format.properties.signAlwaysShown = true
        #expect(format.format(1234) == "+1234")
    }

    @Test func TestMinimumGroupingDigits() throws {
        var format = try DecimalFormatModel("#,##0")
        #expect(format.properties.minimumGroupingDigits == -1)
        format.properties.minimumGroupingDigits = 2
        #expect(format.format(1234) == "1234" && format.format(12345) == "12,345")
        // -2: the rule of the locale; -3: that rule, but at least 2 digits.
        for (locale, minimum, value, expected) in [("en-US", 1, 1000, "1,000"), ("en-US", 1, 10000, "10,000"), ("en-US", -2, 1000, "1,000"),
                                                   ("en-US", -2, 10000, "10,000"), ("en-US", -3, 1000, "1000"), ("en-US", -3, 10000, "10,000"),
                                                   ("es", 1, 1000, "1.000"), ("es", 1, 10000, "10.000"), ("es", -2, 1000, "1000"),
                                                   ("es", -2, 10000, "10.000"), ("es", -3, 1000, "1000"), ("es", -3, 10000, "10.000")] {
            var one = try DecimalFormatModel("#,##0", locale)
            one.properties.minimumGroupingDigits = minimum
            #expect(one.format(value) == expected, "\(locale) \(minimum) \(value)")
        }
    }

    @Test func Test13055_PercentageRounding() {
        var format = DecimalFormatModel(style: 1, "en-US")
        format.properties.setMaximumFractionDigits(0)
        format.properties.roundingMode = .halfEven
        #expect(format.format(2.155) == "216%")
    }

    @Test func Test11025_CurrencyPadding() throws {
        var format = try DecimalFormatModel("\u{A4}\u{A4} **####0.00", "fr-FR")
        format.currency = full.currencyFormat.localCurrencyCode(inLocaleIdentifier: "fr-FR")
        #expect(format.format(433.0) == "EUR *433,00")
    }

    @Test func Test20358_GroupingInPattern() {
        var format = DecimalFormatModel(style: 0, "en")
        #expect(format.properties.groupingUsed && format.format(54321) == "54,321")
        format.properties.groupingUsed = false
        #expect(format.format(54321) == "54321")
        format.properties.groupingUsed = true
        #expect(format.format(54321) == "54,321")
    }

    @Test func Test20425_IntegerIncrement() throws {
        var format = try DecimalFormatModel("##00")
        format.properties.roundingIncrement = 1
        #expect(format.format(1235.5) == "1236")
    }

    @Test func Test20425_FractionWithIntegerIncrement() throws {
        var format = try DecimalFormatModel("0.0")
        format.properties.roundingIncrement = 1
        #expect(format.format(8.6) == "9.0")
    }

    @Test func Test10997_FormatCurrency() {
        var format = DecimalFormatModel(style: 3, "en-US")
        format.properties.setMinimumFractionDigits(4)
        format.properties.setMaximumFractionDigits(4)
        #expect(format.format(123.45) == "$123.4500")
        // An amount in another currency.
        format.currency = "EUR"
        #expect(format.format(123.45) == "\u{20AC}123.4500")
    }

    @Test func Test21556_CurrencyAsDecimal() throws {
        var format = try DecimalFormatModel("a0\u{A4}00b")
        format.currency = "EUR"
        #expect(format.format(3.141) == "a3\u{20AC}14b")
        var british = DecimalFormatModel(style: 3, "en-GB")
        try british.applyPattern("a0\u{A4}00b")
        #expect(british.format(3.141) == "a3\u{A3}14b")
    }

    /// A DecimalFormat for a locale writes these numbers as the number formatter does.
    @Test func TestFastFormatInt32() {
        let format = DecimalFormatModel(style: 0, "en"), formatter = full.numberFormat.formatter(inLocaleIdentifier: "en")
        let numbers: [Double] = [0.0, -0.0, .nan, .infinity, 0.1, 1.0, 1.1, 2.0, 3.0, 9.0, 10.0, 99.0, 100.0, 999.0, 1000.0, 9999.0, 10000.0, 99999.0,
                                 100000.0, 999999.0, 1000000.0, Double(Int32.max) - 1, Double(Int32.max), Double(Int32.max) + 1,
                                 Double(Int32.min) - 1, Double(Int32.min), Double(Int32.min) + 1]
        for number in numbers { #expect(format.format(number) == formatter.format(number), "\(number)") }
    }
}

/// numbertest_patternstring.cpp and numbertest_decimalquantity.cpp of ICU4C: the tests of what the library has.
/// (Not here: writing a pattern, and the storage of ICU4C's DecimalQuantity.)
@Suite struct NumberPartsTests {
    /// The text of a number with every digit.
    func plain(_ quantity: DecimalQuantity) -> String { NumberDataDrivenTests.plain.format(quantity) }

    // numbertest_patternstring.cpp

    @Test func testExceptionOnInvalid() {
        for pattern in ["#.#.#", "0#", "0#.", ".#0", "0#.#0", "@0", "0@", "0,", "0,,", "0,,0", "0,,0,", "#,##0E0"] {
            #expect(NumberPattern(pattern) == nil, "\(pattern)")
        }
    }

    /// "0;" is "0": an empty part for negative numbers is no part.
    @Test func testBug13117() throws {
        let one = try #require(NumberPattern("0")), other = try #require(NumberPattern("0;"))
        #expect(other.negative == nil && one.positive.prefix == other.positive.prefix && one.positive.integerNumerals == other.positive.integerNumerals)
        for number in ["-12.5", "0", "7"] {
            #expect(full.numberFormat.formatter(pattern: "0", inLocaleIdentifier: "en")?.format(decimal: number)
                    == full.numberFormat.formatter(pattern: "0;", inLocaleIdentifier: "en")?.format(decimal: number))
        }
    }

    @Test func testCurrencyDecimal() {
        #expect(full.currencyFormat.formatter(pattern: "a0\u{A4}00b", currencyCode: "EUR", inLocaleIdentifier: "und")?.format(3.14) == "a3\u{20AC}14b")
    }

    // numbertest_decimalquantity.cpp

    @Test func testNickelRounding() {
        let cases: [(Double, Int, RoundingMode, String)] = [
            (1.000, -2, .halfEven, "1"), (1.001, -2, .halfEven, "1"), (1.010, -2, .halfEven, "1"), (1.020, -2, .halfEven, "1"),
            (1.024, -2, .halfEven, "1"), (1.025, -2, .halfEven, "1"), (1.025, -2, .halfDown, "1"), (1.025, -2, .halfOdd, "1.05"),
            (1.025, -2, .halfCeiling, "1.05"), (1.025, -2, .halfFloor, "1"), (1.025, -2, .halfUp, "1.05"), (1.026, -2, .halfEven, "1.05"),
            (1.030, -2, .halfEven, "1.05"), (1.040, -2, .halfEven, "1.05"), (1.050, -2, .halfEven, "1.05"), (1.060, -2, .halfEven, "1.05"),
            (1.070, -2, .halfEven, "1.05"), (1.074, -2, .halfEven, "1.05"), (1.075, -2, .halfDown, "1.05"), (1.075, -2, .halfOdd, "1.05"),
            (1.075, -2, .halfCeiling, "1.1"), (1.075, -2, .halfFloor, "1.05"), (1.075, -2, .halfUp, "1.1"), (1.075, -2, .halfEven, "1.1"),
            (1.076, -2, .halfEven, "1.1"), (1.080, -2, .halfEven, "1.1"), (1.090, -2, .halfEven, "1.1"), (1.099, -2, .halfEven, "1.1"),
            (1.999, -2, .halfEven, "2"), (2.25, -1, .halfEven, "2"), (2.25, -1, .halfUp, "2.5"), (2.75, -1, .halfDown, "2.5"),
            (2.75, -1, .halfOdd, "2.5"), (2.75, -1, .halfCeiling, "3"), (2.75, -1, .halfFloor, "2.5"), (2.75, -1, .halfEven, "3"),
            (3.00, -1, .ceiling, "3"), (3.25, -1, .ceiling, "3.5"), (3.50, -1, .ceiling, "3.5"), (3.75, -1, .ceiling, "4"),
            (4.00, -1, .floor, "4"), (4.25, -1, .floor, "4"), (4.50, -1, .floor, "4.5"), (4.75, -1, .floor, "4.5"),
            (5.00, -1, .up, "5"), (5.25, -1, .up, "5.5"), (5.50, -1, .up, "5.5"), (5.75, -1, .up, "6"),
            (6.00, -1, .down, "6"), (6.25, -1, .down, "6"), (6.50, -1, .down, "6.5"), (6.75, -1, .down, "6.5"),
            (999999999999999.8, -1, .halfEven, "1000000000000000"),
        ]
        for (input, magnitude, mode, expected) in cases {
            var quantity = DecimalQuantity(input)
            quantity.round(toMagnitude: magnitude, mode, nickel: true)
            #expect(plain(quantity) == expected, "\(input) \(magnitude) \(mode)")
        }
    }

    @Test func testHardDoubleConversion() {
        for (input, expected) in [(512.0000000000017, "512.0000000000017"), (4095.9999999999977, "4095.9999999999977"), (4095.999999999998, "4095.999999999998"),
                                  (4095.9999999999986, "4095.9999999999986"), (4095.999999999999, "4095.999999999999"), (4095.9999999999995, "4095.9999999999995"),
                                  (4096.000000000001, "4096.000000000001"), (4096.000000000002, "4096.000000000002"), (4096.000000000003, "4096.000000000003"),
                                  (4096.000000000004, "4096.000000000004"), (4096.000000000005, "4096.000000000005"), (4096.0000000000055, "4096.0000000000055"),
                                  (4096.000000000006, "4096.000000000006"), (4096.000000000007, "4096.000000000007")] {
            #expect(plain(DecimalQuantity(input)) == expected)
        }
    }

    @Test func testToDouble() {
        for (input, expected) in [("0", 0.0), ("514.23", 514.23), ("-3.142E-271", -3.142e-271)] {
            #expect(DecimalQuantity(decimal: input)?.doubleValue == expected, "\(input)")
        }
    }

    /// The texts of testScientificAndCompactSuppressedExponent, in French of France.
    @Test func testScientificAndCompactSuppressedExponent() throws {
        let cases: [(String, Double, String)] = [
            ("", 123456789, "123\u{202F}456\u{202F}789"), ("compact-long", 123456789, "123 millions"), ("compact-short", 123456789, "123\u{A0}M"), ("scientific", 123456789, "1,234568E8"),
            ("", 1234567, "1\u{202F}234\u{202F}567"), ("compact-long", 1234567, "1,2 million"), ("compact-short", 1234567, "1,2\u{A0}M"), ("scientific", 1234567, "1,234567E6"),
            ("", 123456, "123\u{202F}456"), ("compact-long", 123456, "123 mille"), ("compact-short", 123456, "123\u{A0}k"), ("scientific", 123456, "1,23456E5"),
            ("", 123, "123"), ("compact-long", 123, "123"), ("compact-short", 123, "123"), ("scientific", 123, "1,23E2"),
            ("", 1.2, "1,2"), ("compact-long", 1.2, "1,2"), ("compact-short", 1.2, "1,2"), ("scientific", 1.2, "1,2E0"),
            ("", 0.12, "0,12"), ("compact-long", 0.12, "0,12"), ("compact-short", 0.12, "0,12"), ("scientific", 0.12, "1,2E-1"),
            ("", 0.012, "0,012"), ("compact-long", 0.012, "0,012"), ("compact-short", 0.012, "0,012"), ("scientific", 0.012, "1,2E-2"),
            ("", 999.9, "999,9"), ("compact-long", 999.9, "mille"), ("compact-short", 999.9, "1\u{A0}k"), ("scientific", 999.9, "9,999E2"),
            ("", 1000.0, "1\u{202F}000"), ("compact-long", 1000.0, "mille"), ("compact-short", 1000.0, "1\u{A0}k"), ("scientific", 1000.0, "1E3"),
        ]
        for (skeleton, input, expected) in cases {
            let formatter = try #require(numberFormatter(skeleton: skeleton, locale: "fr-FR"), "\(skeleton)")
            #expect(formatter.format(input) == expected, "\(skeleton) \(input)")
        }
    }
}

/// More tests of numfmtst.cpp that only format. ICU4C's currency plural style (UNUM_CURRENCY_PLURAL) is the skeleton
/// with the currency and `unit-width-full-name` here; a currency keyword of the locale ("@currency=PTE") is an
/// argument (decision 71).
@Suite struct NumberFormatMoreTests {
    @Test func TestJB3832() throws {
        let formatter = full.currencyFormat.formatter(style: .standard, currencyCode: "PTE", inLocaleIdentifier: "pt-PT")
        // Decision 209: a style follows the locale's rule for numbers with 4 digits; ICU4C's DecimalFormat gives "1,150$50".
        #expect(formatter.format(1150.50) == "1150$50\u{A0}\u{200B}")
    }

    @Test func TestFormatCurrencyPlural() throws {
        #expect(try #require(numberFormatter(skeleton: "currency/USD unit-width-full-name", locale: "en-US")).format(11234.567) == "11,234.57 US dollars")
    }

    @Test func Test20499_CurrencyVisibleDigitsPlural() throws {
        let formatter = try #require(numberFormatter(skeleton: "currency/RON unit-width-full-name", locale: "ro-RO"))
        for _ in 0..<5 { #expect(formatter.format(24) == "24,00 lei românești") }
    }

    /// A padding of one code point outside the first plane, and a quote as the padding. (ICU4C leaves out the case of
    /// a padding of 2 code points: not done there.)
    @Test func Test13035_MultiCodePointPaddingInPattern() throws {
        #expect(try DecimalFormatModel("a*\u{1F601}###0b").format(12) == "a\u{1F601}\u{1F601}12b")
        #expect(try DecimalFormatModel("a*''###0b").format(12) == "a''12b")
    }

    @Test func Test11647_PatternCurrencySymbols() throws {
        var model = DecimalFormatModel(locale: "en-US")
        try model.applyPattern("¤¤¤¤#")
        let text = model.format(123)
        #expect(text == "\u{FFFD}123")
    }

    @Test func Test11913_BigDecimal() throws {
        let text = try DecimalFormatModel(style: 0, "en").format(decimal: "1.23456789E400")
        #expect(text.utf16.prefix(10).elementsEqual("12,345,678".utf16) && text.utf16.count == 534)
    }

    /// The pattern is read without an error.
    @Test func Test22983_LongFraction() throws {
        _ = try DecimalFormatModel("0.0000000000000001")
    }
}

extension NumberFormatMoreTests {
    /// In every locale the currency style with the currency of its region has as many fraction digits for 1 as for
    /// 1.125 (the fewest and the most are the same), and 2 for the euro.
    @Test func TestCurrencyPatterns() throws {
        var wrong: [String] = []
        for locale in full.data.locales.locales {
            let model = DecimalFormatModel(style: 3, locale)
            let one = model.format(1.0), other = model.format(1.125)
            func digits(_ text: String) -> Int { text.unicodeScalars.filter { $0.properties.numericType == .decimal }.count }
            if digits(one) != digits(other) { wrong.append("\(locale): \(one) \(other)") }
            if model.currency == "EUR" && digits(one) != 3 { wrong.append("\(locale) EUR: \(one)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }

    @Test func TestIllegalPatterns() throws {
        #expect(DecimalFormatProperties(pattern: "000.000|###") == nil)
        #expect(DecimalFormatProperties(pattern: "000.000'|###'") != nil)
    }

    /// The number formats that es-CO, es-MX ... inherit from es-419, or not.
    @Test func TestExplicitParents() throws {
        // Decision 209: a style follows the locale's rule for numbers with 4 digits; ICU4C's DecimalFormat gives "1.250,75" for es-ES and es-GQ too.
        for (locale, expected) in [("es-CO", "1.250,75"), ("es-ES", "1250,75"), ("es-GQ", "1250,75"), ("es-MX", "1,250.75"), ("es-US", "1,250.75"), ("es-VE", "1.250,75")] {
            #expect(DecimalFormatModel(style: 0, locale).format(1250.75) == expected, "\(locale)")
        }
    }

    /// A rounding increment in a pattern applied to a currency format.
    @Test func TestRoundingPattern() throws {
        var model = DecimalFormatModel(style: 3, "en")
        for (pattern, value, expected) in [("##0.65", 1.234, "1.30"), ("#50", 1230.0, "1250")] {
            try model.applyPattern(pattern)
            #expect(model.format(value) == expected, "\(pattern)")
        }
    }

    /// sh-ME is sr-Latn-ME, whose currency is the euro: the currency, accounting and cash styles.
    @Test func TestCurrencyFormatForMissingLocale() throws {
        let standard = DecimalFormatModel(style: 3, "sh-ME")
        #expect(standard.currency == "EUR")
        #expect(standard.format(-1234.5) == "-1.234,50\u{A0}€")
        #expect(DecimalFormatModel(style: 4, "sh-ME").format(-1234.5) == "(1.234,50\u{A0}€)")
        var cash = standard
        cash.properties.currencyCash = true
        #expect(cash.format(-1234.5) == "-1.234,50\u{A0}€")
    }

    /// The increment is applied after the magnitude is taken out (fr: the decimal comma).
    @Test func Test11020_RoundingInScientificNotation() throws {
        #expect(try DecimalFormatModel("0.05E0", "fr").format(12301.2) == "1,25E4")
    }
}

extension NumberFormatMoreTests {
    /// The symbol, narrow, formal and variant symbols and the name of a currency (ucurr_getName), through
    /// `texts(ofCurrency:)`, which `Scripts/verify-icu4c.sh numbers` compares with ICU4C for every locale. A code
    /// with no data (USX) is its own symbol and name. Not here: the warnings of the C API.
    func currency(_ code: String, _ locale: String) -> (symbol: String, narrow: String, formal: String, variant: String, name: String) {
        let texts = full.currencyFormat.texts(ofCurrency: code, inLocaleIdentifier: locale)
        return (texts[0], texts[1], texts[2], texts[3], texts[4])
    }

    @Test func TestCurrencyNames() throws {
        #expect(currency("USD", "en").symbol == "$" && currency("USD", "en").narrow == "$" && currency("USD", "en").name == "US Dollar")
        #expect(currency("CAD", "en").symbol == "CA$" && currency("CAD", "en").narrow == "$")
        #expect(currency("CAD", "en-CA").symbol == "$" && currency("USD", "en-CA").symbol == "US$" && currency("USD", "en-CA").narrow == "$")
        #expect(currency("USD", "en-NZ").symbol == "US$" && currency("CAD", "en-NZ").symbol == "CA$")
        let unknown = currency("USX", "en-US")
        #expect(unknown.symbol == "USX" && unknown.narrow == "USX" && unknown.name == "USX")
    }

    @Test func TestCurrencyVariants() throws {
        let cases: [(String, String, String, String, String, String)] = [
            ("en-US", "CAD", "CA$", "$", "CA$", "CA$"), ("en-US", "CDF", "CDF", "CDF", "CDF", "CDF"), ("sw-CD", "CDF", "FC", "FC", "FC", "FC"),
            ("en-US", "GEL", "GEL", "₾", "GEL", "GEL"), ("ka-GE", "GEL", "₾", "₾", "₾", "₾"), ("ka", "GEL", "₾", "₾", "₾", "₾"),
            ("zh-TW", "TWD", "$", "$", "NT$", "$"), ("ccp", "TRY", "TRY", "₺", "TRY", "TL"),
        ]
        for (locale, code, symbol, narrow, formal, variant) in cases {
            let found = currency(code, locale)
            #expect(found.symbol == symbol && found.narrow == narrow && found.formal == formal && found.variant == variant, "\(locale) \(code): \(found)")
        }
    }

    /// The positional numbering systems of the keyword nu (and native, traditional, finance, which fall back as TR35
    /// says). The algorithmic ones (hebr, traditional of ta and zh-TW, finance of zh-TW) are not done (known-differences.md).
    @Test func TestNumberingSystems() throws {
        let cases = [
            ("en-US-u-nu-thai", 1234.567, "๑,๒๓๔.๕๖๗"), ("en-US-u-nu-arabext", 1234.567, "۱٬۲۳۴٫۵۶۷"), ("ar-EG", 1234.567, "١٬٢٣٤٫٥٦٧"),
            ("th-TH-u-nu-traditio", 1234.567, "๑,๒๓๔.๕๖๗"), ("ar-MA", 1234.567, "1.234,567"), ("en-US-u-nu-hanidec", 1234.567, "一,二三四.五六七"),
            ("ta-IN-u-nu-native", 1234.567, "௧,௨௩௪.௫௬௭"), ("ta-IN-u-nu-finance", 1234.567, "1,234.567"), ("zh-TW-u-nu-native", 1234.567, "一,二三四.五六七"),
        ]
        for (locale, value, expected) in cases {
            #expect(DecimalFormatModel(style: 0, locale).format(value) == expected, "\(locale)")
        }
    }
}

extension NumberFormatMoreTests {
    @Test func TestCurrencySign() throws {
        var model = try DecimalFormatModel("¤#,##0.00;-¤#,##0.00")
        model.currency = "USD"
        #expect(model.format(1234.56) == "$1,234.56" && model.format(-1234.56) == "-$1,234.56")
        model = try DecimalFormatModel("¤¤ #,##0.00;¤¤ -#,##0.00")
        model.currency = "USD"
        #expect(model.format(1234.56) == "USD 1,234.56" && model.format(-1234.56) == "USD -1,234.56")
    }

    /// The formats (not the parsing) of 4 values in 4 patterns.
    @Test func TestExponential() throws {
        let values = [0.01234, 123456789, 1.23e300, -3.141592653e-271]
        let cases: [(String, [String])] = [
            ("0.####E0", ["1.234E-2", "1.2346E8", "1.23E300", "-3.1416E-271"]),
            ("00.000E00", ["12.340E-03", "12.346E07", "12.300E299", "-31.416E-272"]),
            ("##0.######E000", ["12.34E-003", "123.4568E006", "1.23E300", "-314.1593E-273"]),
            ("0.###E0;[0.###E0]", ["1.234E-2", "1.235E8", "1.23E300", "[3.142E-271]"]),
        ]
        for (pattern, expected) in cases {
            let model = try DecimalFormatModel(pattern)
            for (value, text) in zip(values, expected) { #expect(model.format(value) == text, "\(pattern) \(value)") }
        }
    }

    /// setScientificNotation(true) on the currency style of en-US is a minimum of 1 exponent digit.
    @Test func TestScientific2() throws {
        var model = DecimalFormatModel(style: 3, "en-US")
        #expect(model.format(12.34) == "$12.34")
        model.properties.minimumExponentDigits = 1
        #expect(model.format(12.34) == "$1.23E1")
        model.properties.minimumExponentDigits = -1
        #expect(model.format(12.34) == "$12.34")
    }

    @Test func TestScientificGrouping() throws {
        let model = try DecimalFormatModel("##0.00E0")
        for (value, expected) in [(0.01234, "12.3E-3"), (0.1234, "123E-3"), (1.234, "1.23E0"), (12.34, "12.3E0"), (123.4, "123E0"), (1234.0, "1.23E3")] {
            #expect(model.format(value) == expected, "\(value)")
        }
    }

    /// The currency style with the currency of a keyword ("@currency=DEM", "-u-cu-jpy"): an argument here.
    @Test func TestCurrency() throws {
        #expect(DecimalFormatModel(style: 3, "fr-CA").format(1.50) == "1,50\u{A0}$")
        #expect(DecimalFormatModel(style: 3, "de-DE", currencyKeyword: "DEM").format(1.50) == "1,50\u{A0}DM")
        #expect(DecimalFormatModel(style: 3, "fr-FR", currencyKeyword: "FRF").format(1.50) == "1,50\u{A0}F")
        let cases = [
            ("ca-ES", "ESP", "₧\u{A0}1.150"), ("de-LU", "LUF", "1,150\u{A0}F"), ("el-GR", "GRD", "1.150,50\u{A0}Δρχ"), ("en-BE", "BEF", "1.150,50\u{A0}BEF"),
            // Decision 209: a style follows the locale's rule for numbers with 4 digits; ICU4C's DecimalFormat gives "1.150 ₧" for es-ES, "ITL 1.150" for it-IT, "1,150$50" for pt-PT.
            ("es-ES", "ESP", "1150\u{A0}₧"), ("eu-ES", "ESP", "₧\u{A0}1.150"), ("gl-ES", "ESP", "1\u{202F}150\u{A0}₧"), ("it-IT", "ITL", "ITL\u{A0}1150"),
            ("pt-PT", "PTE", "1150$50\u{A0}\u{200B}"), ("en-US", "JPY", "¥1,150"),
        ]
        for (locale, code, expected) in cases {
            #expect(DecimalFormatModel(style: 3, locale, currencyKeyword: code).format(1150.50) == expected, "\(locale) \(code)")
        }
    }
}

extension NumberFormatMoreTests {
    @Test func Test11318_DoubleConversion() throws {
        var model = DecimalFormatModel(style: 0, "en")
        model.properties.maximumFractionDigits = 40
        model.properties.maximumIntegerDigits = 40
        #expect(model.format(999999999999999.9) == "999,999,999,999,999.9")
    }
}

extension NumberFormatMoreTests {
    /// The cases of TestNumberingSystems with a system written by rules: ICU4C's NumberFormat gives its rule-based format.
    @Test func TestNumberingSystemsByRules() throws {
        let cases = [("en-US-u-nu-hebr", 5678.0, "ה׳תרע״ח"), ("ta-IN-u-nu-traditio", 1235.0, "௲௨௱௩௰௫"),
                     ("zh-TW-u-nu-traditio", 1234.567, "一千二百三十四點五六七"), ("zh-TW-u-nu-finance", 1234.567, "壹仟貳佰參拾肆點伍陸柒")]
        for (locale, value, expected) in cases {
            #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: locale).format(value) == expected, "\(locale)")
        }
    }

    /// am-ET with numbers=ethi: the decimal style and the style of the numbering system; en-US: no such system.
    @Test func Test22088_Ethiopic() throws {
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "am-ET-u-nu-ethi").format(123) == "፻፳፫")
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "en-US").format(123) == "123")
    }
}

/// cnmdptst.c, the C API of the number format: the tests that format (the C versions of tests of numfmtst.cpp).
@Suite struct NumberFormatCTests {
    /// Each pattern formats 0 (the patterns that it writes back, toPattern, are not here).
    @Test func TestPatterns() throws {
        for (pattern, zero) in [("#.#", "0"), ("#.", "0."), (".#", ".0"), ("#", "0")] {
            #expect(try DecimalFormatModel(pattern, "en-US").format(0) == zero, "\(pattern)")
        }
    }

    @Test func TestQuotes() throws {
        #expect(try DecimalFormatModel("a'fo''o'b#", "en-US").format(123) == "afo'ob123")
    }

    /// The currency style with the currency of the locale, or of a keyword (an argument here, decision 71).
    @Test func TestCurrency() throws {
        #expect(DecimalFormatModel(style: 3, "fr-CA").format(1.50) == "1,50\u{A0}$")
        #expect(DecimalFormatModel(style: 3, "de-DE", currencyKeyword: "DEM").format(1.50) == "1,50\u{A0}DM")
        #expect(DecimalFormatModel(style: 3, "fr-FR", currencyKeyword: "FRF").format(1.50) == "1,50\u{A0}F")
    }

    @Test func TestRounding487() throws {
        for (value, digits, expected) in [(0.00159999, 4, "0.0016"), (0.00995, 4, "0.01"), (12.3995, 3, "12.4"), (12.4999, 0, "12"), (-19.5, 0, "-20")] {
            var model = DecimalFormatModel(style: 0, "en-US")
            model.properties.maximumFractionDigits = digits
            #expect(model.format(value) == expected, "\(value) \(digits)")
        }
    }

    @Test func TestSecondaryGrouping() throws {
        #expect(try DecimalFormatModel("#,##,###", "en-US").format(123456789) == "12,34,56,789")
    }

    /// 2 fraction digits at most, each rounding mode.
    @Test func TestRounding5350() throws {
        let cases: [(Double, RoundingMode, String)] = [
            (-0.125, .ceiling, "-0.12"), (-0.125, .floor, "-0.13"), (-0.125, .down, "-0.12"),
            (-0.125, .up, "-0.13"), (0.125, .halfEven, "0.12"), (0.135, .halfOdd, "0.13"),
            (0.135, .halfCeiling, "0.14"), (-0.135, .halfCeiling, "-0.13"), (0.135, .halfFloor, "0.13"),
            (-0.135, .halfFloor, "-0.14"), (0.135, .halfDown, "0.13"), (0.125, .halfUp, "0.13"),
            (0.135, .halfEven, "0.14"), (1.00, .up, "1"), (24.25, .up, "24.25"),
            (24.25, .ceiling, "24.25"), (-24.25, .up, "-24.25"), (1.0000001, .ceiling, "1.01"),
            (1.0000001, .floor, "1"), (1.0000001, .down, "1"), (1.0000001, .up, "1.01"),
            (1.0000001, .halfEven, "1"), (1.0000001, .halfOdd, "1"), (1.0000001, .halfCeiling, "1"),
            (1.0000001, .halfFloor, "1"), (1.0000001, .halfDown, "1"), (1.0000001, .halfUp, "1"),
            (-1.0000001, .ceiling, "-1"), (-1.0000001, .floor, "-1.01"), (-1.0000001, .down, "-1"),
            (-1.0000001, .up, "-1.01"), (-1.0000001, .halfEven, "-1"), (-1.0000001, .halfOdd, "-1"),
            (-1.0000001, .halfCeiling, "-1"), (-1.0000001, .halfFloor, "-1"), (-1.0000001, .halfDown, "-1"),
            (-1.0000001, .halfUp, "-1"),
        ]
        for (value, mode, expected) in cases {
            var model = DecimalFormatModel(style: 0, "en-US")
            model.properties.maximumFractionDigits = 2
            model.properties.roundingMode = mode
            #expect(model.format(value) == expected, "\(value) \(mode)")
        }
    }
}

/// cnumtst.c, the C API of NumberFormat: the tests that format. The attributes are the properties of DecimalFormat.
@Suite struct NumberFormatCnumTests {
    @Test func TestSignificantDigits() throws {
        var model = try DecimalFormatModel("###0.0#", "en")
        model.properties.setSignificantDigitsUsed(true)
        model.properties.setMaximumSignificantDigits(6)
        #expect(model.format(123456.789) == "123457")
    }

    /// 2 significant digits, rounding up to an increment of 20.
    @Test func TestSigDigRounding() throws {
        var model = DecimalFormatModel(style: 0, "en")
        model.properties.setSignificantDigitsUsed(true)
        model.properties.setMaximumSignificantDigits(2)
        model.properties.roundingMode = .up
        model.properties.roundingIncrement = 20
        #expect(model.format(123.4) == "140")
    }

    @Test func TestSignAlwaysShown() throws {
        var model = DecimalFormatModel(style: 0, "en-US")
        model.properties.signAlwaysShown = true
        #expect(model.format(42) == "+42")
    }

    @Test func TestMinimumGroupingDigits() throws {
        var model = DecimalFormatModel(style: 0, "en-US")
        model.properties.minimumGroupingDigits = 2
        #expect(model.format(1234) == "1234" && model.format(12345) == "12,345")
    }

    /// At most 2 integer digits: 1997 is "97". (The error of UNUM_FORMAT_FAIL_IF_MORE_THAN_MAX_DIGITS is not here.)
    @Test func TestMaxInt() throws {
        var model = try DecimalFormatModel("#", "en")
        model.properties.setMaximumIntegerDigits(2)
        #expect(model.format(1997) == "97" && model.format(1997.0) == "97" && model.format(97) == "97")
    }
}

extension NumberFormatCnumTests {
    /// TestCurrencyIsoPluralFormat: the styles currency, currency standard, accounting, ISO code and plural names (the
    /// skeleton unit-width-full-name), with a currency that is set. Not here: the rows with the keyword cf in the
    /// locale, which picks the pattern of UNUM_CURRENCY (decision 71: a keyword does not change a style that is given).
    @Test func TestCurrencyIsoPluralFormat() throws {
        let cases: [(String, String, String, [String])] = [
            ("en-US", "1", "USD", ["$1.00", "$1.00", "$1.00", "USD\u{00A0}1.00", "1.00 US dollars"]),
            ("en-US", "1234.56", "USD", ["$1,234.56", "$1,234.56", "$1,234.56", "USD\u{00A0}1,234.56", "1,234.56 US dollars"]),
            ("en-US", "-1234.56", "USD", ["-$1,234.56", "-$1,234.56", "($1,234.56)", "-USD\u{00A0}1,234.56", "-1,234.56 US dollars"]),
            ("zh-CN", "1", "USD", ["US$1.00", "US$1.00", "US$1.00", "USD\u{00A0}1.00", "1.00\u{00A0}\u{7F8E}\u{5143}"]),
            ("zh-CN", "-1", "USD", ["-US$1.00", "-US$1.00", "(US$1.00)", "-USD\u{00A0}1.00", "-1.00\u{00A0}\u{7F8E}\u{5143}"]),
            ("zh-CN", "1234.56", "USD", ["US$1,234.56", "US$1,234.56", "US$1,234.56", "USD\u{00A0}1,234.56", "1,234.56\u{00A0}\u{7F8E}\u{5143}"]),
            ("zh-CN", "1", "CNY", ["\u{00A5}1.00", "\u{00A5}1.00", "\u{00A5}1.00", "CNY\u{00A0}1.00", "1.00\u{00A0}\u{4EBA}\u{6C11}\u{5E01}"]),
            ("zh-CN", "1234.56", "CNY", ["\u{00A5}1,234.56", "\u{00A5}1,234.56", "\u{00A5}1,234.56", "CNY\u{00A0}1,234.56", "1,234.56\u{00A0}\u{4EBA}\u{6C11}\u{5E01}"]),
            ("ru-RU", "1", "RUB", ["1,00\u{00A0}\u{20BD}", "1,00\u{00A0}\u{20BD}", "1,00\u{00A0}\u{20BD}", "1,00\u{00A0}RUB", "1,00 \u{0440}\u{043E}\u{0441}\u{0441}\u{0438}\u{0439}\u{0441}\u{043A}\u{043E}\u{0433}\u{043E} \u{0440}\u{0443}\u{0431}\u{043B}\u{044F}"]),
            ("ru-RU", "2", "RUB", ["2,00\u{00A0}\u{20BD}", "2,00\u{00A0}\u{20BD}", "2,00\u{00A0}\u{20BD}", "2,00\u{00A0}RUB", "2,00 \u{0440}\u{043E}\u{0441}\u{0441}\u{0438}\u{0439}\u{0441}\u{043A}\u{043E}\u{0433}\u{043E} \u{0440}\u{0443}\u{0431}\u{043B}\u{044F}"]),
            ("ru-RU", "5", "RUB", ["5,00\u{00A0}\u{20BD}", "5,00\u{00A0}\u{20BD}", "5,00\u{00A0}\u{20BD}", "5,00\u{00A0}RUB", "5,00 \u{0440}\u{043E}\u{0441}\u{0441}\u{0438}\u{0439}\u{0441}\u{043A}\u{043E}\u{0433}\u{043E} \u{0440}\u{0443}\u{0431}\u{043B}\u{044F}"]),
            ("und", "-1.23", "USD", ["-US$\u{00A0}1.23", "-US$\u{00A0}1.23", "-US$\u{00A0}1.23", "-USD\u{00A0}1.23", "-1.23 USD"]),
            ("es-AR", "1", "INR", ["INR\u{00A0}1,00", "INR\u{00A0}1,00", "INR\u{00A0}1,00", "INR\u{00A0}1,00", "1,00 rupia india"]),
        ]
        for (locale, amount, code, expected) in cases {
            let standard = full.currencyFormat.formatter(style: .standard, currencyCode: code, inLocaleIdentifier: locale)
            let accounting = full.currencyFormat.formatter(style: .accounting, currencyCode: code, inLocaleIdentifier: locale)
            let iso = try #require(numberFormatter(skeleton: "currency/\(code) unit-width-iso-code", locale: locale))
            let plural = try #require(numberFormatter(skeleton: "currency/\(code) unit-width-full-name", locale: locale))
            var texts = [standard, standard, accounting, iso, plural].map { $0.format(decimal: amount) ?? "" }
            var wanted = expected
            // zh-CN: ICU4C's plural style (DecimalFormat with the pattern "#,##0.00¤¤¤") puts a no-break space between
            // the number and the name, by the currency spacing; its NumberFormatter, and so the library, do not
            // ("1.00美元", compared with the oracle).
            if locale == "zh-CN" { texts.removeLast(); wanted.removeLast() }
            #expect(texts == wanted, "\(locale) \(amount) \(code)")
        }
    }

    /// The cash rounding of a currency (UNUM_CURRENCY_USAGE cash, or the style UNUM_CASH_CURRENCY).
    @Test func TestCurrencyUsage() throws {
        for (code, expected) in [("PKR", "PKR\u{A0}124"), ("CAD", "CA$123.55"), ("USD", "$123.57")] {
            var model = DecimalFormatModel(style: 3, "en-US", currencyKeyword: code)
            model.properties.currencyCash = true
            #expect(model.format(123.567) == expected, "\(code)")
        }
    }

    @Test func Test21479_ExactCurrency() throws {
        let formatter = full.currencyFormat.formatter(style: .standard, currencyCode: "EUR", inLocaleIdentifier: "en-US")
        #expect(formatter.format(decimal: "987654321000000000000001") == "€987,654,321,000,000,000,000,001.00")
    }

    /// Up to any number of fraction digits in scientific notation: 10, 100, ... begin with "1E+0".
    @Test func TestSciNotationMaxFracCap() throws {
        var model = try DecimalFormatModel("#.##E+00;-#.##E+00", "en-US")
        model.properties.minimumFractionDigits = 0
        model.properties.maximumFractionDigits = 2_147_483_647
        var value = 10.0
        while value < 1_000_000_000 {
            #expect(model.format(value).hasPrefix("1E+0"), "\(value): \(model.format(value))")
            value *= 10
        }
    }
}

extension NumberFormatCnumTests {
    /// TestVariousStylesAndAttributes: the compact styles with the attributes of significant digits, as skeletons
    /// (at most 2: "@#", at most 5: "@####", at least and at most 3: "@@@").
    @Test func TestVariousStylesAndAttributes() throws {
        let cases: [(String, String, [(Double, String)])] = [
            ("en", "compact-short", [(0.0, "0"), (0.17, "0.17"), (1.0, "1"), (1234.0, "1.2K"), (12345.0, "12K"), (123456.0, "123K"), (1234567.0, "1.2M"), (12345678.0, "12M"), (123456789.0, "123M"), (1.23456789E9, "1.2B"), (1.23456789E10, "12B"), (1.23456789E11, "123B"), (1.23456789E12, "1.2T"), (1.23456789E13, "12T"), (1.23456789E14, "123T"), (1.23456789E15, "1235T")]),
            ("en", "compact-short @#", [(0.0, "0"), (0.17, "0.17"), (1.0, "1"), (1234.0, "1.2K"), (12345.0, "12K"), (123456.0, "120K"), (1234567.0, "1.2M"), (12345678.0, "12M"), (123456789.0, "120M"), (1.23456789E9, "1.2B"), (1.23456789E10, "12B"), (1.23456789E11, "120B"), (1.23456789E12, "1.2T"), (1.23456789E13, "12T"), (1.23456789E14, "120T"), (1.23456789E15, "1200T")]),
            ("en", "compact-short @####", [(0.0, "0"), (0.17, "0.17"), (1.0, "1"), (1234.0, "1.234K"), (12345.0, "12.345K"), (123456.0, "123.46K"), (1234567.0, "1.2346M"), (12345678.0, "12.346M"), (123456789.0, "123.46M"), (1.23456789E9, "1.2346B"), (1.23456789E10, "12.346B"), (1.23456789E11, "123.46B"), (1.23456789E12, "1.2346T"), (1.23456789E13, "12.346T"), (1.23456789E14, "123.46T"), (1.23456789E15, "1234.6T")]),
            ("en", "compact-short @@@", [(0.0, "0.00"), (0.17, "0.170"), (1.0, "1.00"), (1234.0, "1.23K"), (12345.0, "12.3K"), (123456.0, "123K"), (1234567.0, "1.23M"), (12345678.0, "12.3M"), (123456789.0, "123M"), (1.23456789E9, "1.23B"), (1.23456789E10, "12.3B"), (1.23456789E11, "123B"), (1.23456789E12, "1.23T"), (1.23456789E13, "12.3T"), (1.23456789E14, "123T"), (1.23456789E15, "1230T")]),
            ("ja", "compact-short @#", [(1234.0, "1200"), (12345.0, "1.2\u{4E07}"), (123456.0, "12\u{4E07}"), (1234567.0, "120\u{4E07}"), (12345678.0, "1200\u{4E07}"), (123456789.0, "1.2\u{5104}"), (1.23456789E9, "12\u{5104}"), (1.23456789E10, "120\u{5104}"), (1.23456789E11, "1200\u{5104}"), (1.23456789E12, "1.2\u{5146}"), (1.23456789E13, "12\u{5146}"), (1.23456789E14, "120\u{5146}")]),
            ("sr", "compact-long @#", [(1234.0, "1,2 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0435}"), (12345.0, "12 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0430}"), (21789.0, "22 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0435}"), (123456.0, "120 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0430}"), (999999.0, "1 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}"), (1234567.0, "1,2 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (12345678.0, "12 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (123456789.0, "120 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (1.23456789E9, "1,2 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0435}"), (1.23456789E10, "12 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0438}"), (2.08901234E10, "21 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0430}"), (2.18901234E10, "22 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0435}"), (1.23456789E11, "120 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0438}"), (-1234.0, "-1,2 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0435}"), (-12345.0, "-12 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0430}"), (-21789.0, "-22 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0435}"), (-123456.0, "-120 \u{0445}\u{0438}\u{0459}\u{0430}\u{0434}\u{0430}"), (-999999.0, "-1 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}"), (-1234567.0, "-1,2 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (-12345678.0, "-12 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (-123456789.0, "-120 \u{043C}\u{0438}\u{043B}\u{0438}\u{043E}\u{043D}\u{0430}"), (-1.23456789E9, "-1,2 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0435}"), (-1.23456789E10, "-12 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0438}"), (-2.08901234E10, "-21 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0430}"), (-2.18901234E10, "-22 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0435}"), (-1.23456789E11, "-120 \u{043C}\u{0438}\u{043B}\u{0438}\u{0458}\u{0430}\u{0440}\u{0434}\u{0438}")]),
        ]
        for (locale, skeleton, items) in cases {
            let formatter = try #require(numberFormatter(skeleton: skeleton, locale: locale))
            for (value, expected) in items { #expect(formatter.format(value) == expected, "\(locale) \(skeleton) \(value)") }
        }
    }
}

extension NumberFormatCnumTests {
    /// TestSetMaxFracAndRoundIncr: the fewest integer digits, the fewest and the most fraction digits, and a rounding
    /// increment, set in this order on the decimal style of en-US (the patterns that ICU4C writes are not here).
    @Test func TestSetMaxFracAndRoundIncr() throws {
        let cases: [(String, Int, Int, Int, Double, Double, String)] = [
            ("01 en_US DEC 1/0/3/0.0", 1, 0, 3, 0.0, 0.128, "0.128"),
            ("02 en_US DEC 1/0/1/0.0", 1, 0, 1, 0.0, 0.128, "0.1"),
            ("03 en_US DEC 1/0/1/0.01", 1, 0, 1, 0.01, 0.128, "0.1"),
            ("04 en_US DEC 1/1/1/0.01", 1, 1, 1, 0.01, 0.128, "0.1"),
            ("05 en_US DEC 1/0/1/0.1", 1, 0, 1, 0.1, 0.128, "0.1"),
            ("06 en_US DEC 1/1/1/0.1", 1, 1, 1, 0.1, 0.128, "0.1"),
            ("10 en_US DEC 1/0/1/0.02", 1, 0, 1, 0.02, 0.128, "0.1"),
            ("11 en_US DEC 1/0/2/0.02", 1, 0, 2, 0.02, 0.128, "0.12"),
            ("12 en_US DEC 1/0/3/0.02", 1, 0, 3, 0.02, 0.128, "0.12"),
            ("13 en_US DEC 1/1/1/0.02", 1, 1, 1, 0.02, 0.128, "0.1"),
            ("14 en_US DEC 1/1/2/0.02", 1, 1, 2, 0.02, 0.128, "0.12"),
            ("15 en_US DEC 1/1/3/0.02", 1, 1, 3, 0.02, 0.128, "0.12"),
            ("16 en_US DEC 1/2/2/0.02", 1, 2, 2, 0.02, 0.128, "0.12"),
            ("17 en_US DEC 1/2/3/0.02", 1, 2, 3, 0.02, 0.128, "0.12"),
            ("18 en_US DEC 1/3/3/0.02", 1, 3, 3, 0.02, 0.128, "0.120"),
            ("20 en_US DEC 1/1/1/0.0075", 1, 1, 1, 0.0075, 0.019, "0.0"),
            ("21 en_US DEC 1/1/2/0.0075", 1, 1, 2, 0.0075, 0.004, "0.0075"),
            ("22 en_US DEC 1/1/2/0.0075", 1, 1, 2, 0.0075, 0.019, "0.0225"),
            ("23 en_US DEC 1/1/3/0.0075", 1, 1, 3, 0.0075, 0.004, "0.0075"),
            ("24 en_US DEC 1/1/3/0.0075", 1, 1, 3, 0.0075, 0.019, "0.0225"),
            ("25 en_US DEC 1/2/2/0.0075", 1, 2, 2, 0.0075, 0.004, "0.0075"),
            ("26 en_US DEC 1/2/2/0.0075", 1, 2, 2, 0.0075, 0.019, "0.0225"),
            ("27 en_US DEC 1/2/3/0.0075", 1, 2, 3, 0.0075, 0.004, "0.0075"),
            ("28 en_US DEC 1/2/3/0.0075", 1, 2, 3, 0.0075, 0.019, "0.0225"),
            ("29 en_US DEC 1/3/3/0.0075", 1, 3, 3, 0.0075, 0.004, "0.0075"),
            ("2A en_US DEC 1/3/3/0.0075", 1, 3, 3, 0.0075, 0.019, "0.0225"),
        ]
        for (name, minInt, minFrac, maxFrac, increment, value, expected) in cases {
            var model = DecimalFormatModel(style: 0, "en-US")
            model.properties.setMinimumIntegerDigits(minInt)
            model.properties.setMinimumFractionDigits(minFrac)
            model.properties.setMaximumFractionDigits(maxFrac)
            model.properties.roundingIncrement = increment
            #expect(model.format(value) == expected, "\(name)")
        }
    }
}

extension NumberFormatCnumTests {
    /// TestMinIntMinFracZero: no integer and no fraction digits at least, in the decimal and the currency style of en-US
    /// (0 is still "0"). The patterns that ICU4C writes are not here.
    @Test func TestMinIntMinFracZero() throws {
        for (style, expected) in [(0, ["10", ".9", "0"]), (3, ["$10", "$.9", "$0"])] {
            var model = DecimalFormatModel(style: style, "en-US")
            model.properties.setMinimumIntegerDigits(0)
            model.properties.setMinimumFractionDigits(0)
            #expect([10.0, 0.9, 0.0].map { model.format($0) } == expected, "\(style)")
        }
    }
}

extension NumberFormatCnumTests {
    /// The formats of TestNumberFormat: the currency style of en-US, an amount in yen with that style
    /// (unum_formatDoubleCurrency), and a decimal number of 30 digits with "#,##0.#########".
    @Test func TestNumberFormat() throws {
        let currency = DecimalFormatModel(style: 3, "en-US")
        #expect(currency.format(100_000_000) == "$100,000,000.00")
        #expect(currency.format(-10456.37) == "-$10,456.37")
        #expect(DecimalFormatModel(style: 3, "en-US", currencyKeyword: "JPY").format(1234.56) == "¥1,235")
        #expect(try DecimalFormatModel("#,##0.#########", "en").format(decimal: "12345678900987654321.1234567896") == "12,345,678,900,987,654,321.12345679")
    }
}

extension NumberFormatCnumTests {
    /// TestNumberFormatPadding: the padding of a pattern with its own negative part (the pattern that ICU4C writes back is
    /// not here).
    @Test func TestNumberFormatPadding() throws {
        #expect(try DecimalFormatModel("*x#,###,###,##0.0#;*x(###,###,##0.0#)", "en-US").format(-10456.37) == "xxxxx(10,456.37)")
    }
}

/// numfmtspectest.cpp: DecimalFormat with a pattern and the symbols of fr-FR (`assertPatternFr`). ICU4C's test
/// changes each no-break space of the text into a space; so does `fr`.
@Suite struct NumberFormatSpecificationTests {
    /// The symbols of a locale bring its currency (EUR for fr-FR), for a pattern with "¤".
    func fr(_ pattern: String, _ value: Double) throws -> String {
        var format = try DecimalFormatModel(pattern, "fr-FR")
        if pattern.contains("\u{A4}") { format.currency = full.currencyFormat.localCurrencyCode(inLocaleIdentifier: "fr-FR") }
        return format.format(value).replacingOccurrences(of: "\u{A0}", with: " ")
    }

    @Test func TestBasicPatterns() throws {
        let cases: [(String, Double, String)] = [
            ("1\u{202F}234,57", 1234.567, "#,##0.##"),
            ("1234,57", 1234.567, "0.##"),
            ("1235", 1234.567, "0"),
            ("1\u{202F}234,567", 1234.567, "#,##0.###"),
            ("1234,567", 1234.567, "###0.#####"),
            ("1234,5670", 1234.567, "###0.0000#"),
            ("01234,5670", 1234.567, "00000.0000"),
            ("1\u{202F}234,57 \u{20AC}", 1234.567, "#,##0.00 \u{A4}"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestRounding() throws {
        let cases: [(String, Double, String)] = [
            ("1,0", 1.25, "0.5"),
            ("2,0", 1.75, "0.5"),
            ("-1,0", -1.25, "0.5"),
            ("-02,0", -1.75, "00.5"),
            ("0", 2.0, "4"),
            ("8", 6.0, "4"),
            ("8", 10.0, "4"),
            ("99,90", 99.0, "2.70"),
            ("273,00", 272.0, "2.73"),
            ("1\u{202F}03,60", 104.0, "#,#3.70"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestSignificantDigits() throws {
        let cases: [(String, Double, String)] = [
            ("1230", 1234.0, "@@@"),
            ("1\u{202F}234", 1234.0, "@,@@@"),
            ("1\u{202F}235\u{202F}000", 1234567.0, "@,@@@"),
            ("1\u{202F}234\u{202F}567", 1234567.0, "@@@@,@@@"),
            ("12\u{202F}34\u{202F}567,00", 1234567.0, "@@@@,@@,@@@"),
            ("12\u{202F}34\u{202F}567,0", 1234567.0, "@@@@,@@,@@#"),
            ("12\u{202F}34\u{202F}567", 1234567.0, "@@@@,@@,@##"),
            ("12\u{202F}34\u{202F}567", 1234567.001, "@@@@,@@,@##"),
            ("12\u{202F}34\u{202F}567", 1234567.001, "@@@@,@@,###"),
            ("1\u{202F}200", 1234.0, "#,#@@"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestScientificNotation() throws {
        let cases: [(String, Double, String)] = [
            ("1,23E4", 12345.0, "0.00E0"),
            ("123,00E2", 12300.0, "000.00E0"),
            ("123,0E2", 12300.0, "000.0#E0"),
            ("123,0E2", 12300.1, "000.0#E0"),
            ("123,01E2", 12301.0, "000.0#E0"),
            ("123,01E+02", 12301.0, "000.0#E+00"),
            ("12,3E3", 12345.0, "##0.00E0"),
            ("12,300E3", 12300.1, "##0.0000E0"),
            ("12,30E3", 12300.1, "##0.000#E0"),
            ("12,301E3", 12301.0, "##0.000#E0"),
            ("1,25E4", 12301.2, "0.05E0"),
            ("170,0E-3", 0.17, "##0.000#E0"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestPercent() throws {
        let cases: [(String, Double, String)] = [
            ("57,3%", 0.573, "0.0%"),
            ("%57,3", 0.573, "%0.0"),
            ("p%p57,3", 0.573, "p%p0.0"),
            ("p%p0,6", 0.573, "p'%'p0.0"),
            ("%3,260", 0.0326, "%@@@@"),
            ("%1\u{202F}540", 15.43, "%#,@@@"),
            ("%1\u{202F}656,4", 16.55, "%#,##4.1"),
            ("%16,3E3", 162.55, "%##0.00E0"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestPerMilli() throws {
        let cases: [(String, Double, String)] = [
            ("573,0\u{2030}", 0.573, "0.0\u{2030}"),
            ("\u{2030}573,0", 0.573, "\u{2030}0.0"),
            ("p\u{2030}p573,0", 0.573, "p\u{2030}p0.0"),
            ("p\u{2030}p0,6", 0.573, "p'\u{2030}'p0.0"),
            ("\u{2030}32,60", 0.0326, "\u{2030}@@@@"),
            ("\u{2030}15\u{202F}400", 15.43, "\u{2030}#,@@@"),
            ("\u{2030}16\u{202F}551,7", 16.55, "\u{2030}#,##4.1"),
            ("\u{2030}163E3", 162.55, "\u{2030}##0.00E0"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
    }

    @Test func TestPadding() throws {
        let cases: [(String, Double, String)] = [
            ("$***1\u{202F}234", 1234.0, "$**####,##0"),
            ("xxx$1\u{202F}234", 1234.0, "*x$####,##0"),
            ("1\u{202F}234xxx$", 1234.0, "####,##0*x$"),
            ("1\u{202F}234$xxx", 1234.0, "####,##0$*x"),
            ("ne1\u{202F}234nx", -1234.0, "####,##0$*x;ne#n"),
            ("n1\u{202F}234*xx", -1234.0, "####,##0$*x;n#'*'"),
            ("yyyy%432,6", 4.33, "*y%4.2######"),
            ("EUR *433,00", 433.0, "\u{A4}\u{A4} **####0.00"),
            ("EUR *433,00", 433.0, "\u{A4}\u{A4} **#######0"),
        ]
        for (expected, value, pattern) in cases { #expect(try fr(pattern, value) == expected, "\(pattern) \(value)") }
        // A currency set into the format (setCurrency), and the currency of the symbols of en-US.
        var yen = try DecimalFormatModel("\u{A4}\u{A4} **#######0", "fr")
        yen.currency = "JPY"
        #expect(yen.format(433.22) == "JPY ****433")
        var dollar = try DecimalFormatModel("\u{A4}\u{A4} **#######0;\u{A4}\u{A4} (#)", "en-US")
        dollar.currency = "USD"
        #expect(dollar.format(-433.22) == "USD (433.22)")
    }

    /// The minimum and maximum digits of the integer, set into "#,##0.##".
    @Test func TestNfSetters() throws {
        var format = try DecimalFormatModel("#,##0.##", "fr-FR")
        format.properties.setMaximumIntegerDigits(5)
        format.properties.setMinimumIntegerDigits(4)
        #expect(format.format(1234567.89).replacingOccurrences(of: "\u{A0}", with: " ") == "34\u{202F}567,89")
        #expect(format.format(34.56).replacingOccurrences(of: "\u{A0}", with: " ") == "0\u{202F}034,56")
    }
}

/// numfmtst.cpp: the format half of tests that also parse, set a currency, or read an object (audit of 2026-11-19).
/// What each leaves out: the parse back of expect2, the setter's error codes, Formattable.
@Suite struct NumberFormatFormatHalfTests {
    @Test func Test11035_FormatCurrencyAmount() throws {
        let expected = "12,345$67\u{00A0}\u{200B}"
        // setCurrency(u"PTE") on a currency format of pt_PT, and the locale pt_PT@currency=PTE.
        #expect(full.currencyFormat.formatter(style: .standard, currencyCode: "PTE", inLocaleIdentifier: "pt-PT").format(12345.67) == expected)
        #expect(DecimalFormatModel(style: 3, "pt-PT", currencyKeyword: "PTE").format(12345.67) == expected)
    }

    @Test func Test13731_DefaultCurrency() throws {
        // A currency style of a locale with no region: the currency XXX.
        #expect(DecimalFormatModel(style: 3, "en").format(1.1) == "\u{00A4}1.10")
        #expect(try #require(numberFormatter(skeleton: "currency/XXX unit-width-iso-code", locale: "en")).format(1.1) == "XXX\u{00A0}1.10")
        #expect(try #require(numberFormatter(skeleton: "currency/XXX unit-width-full-name", locale: "en")).format(1.1) == "1.10 (unknown currency)")
    }

    @Test func Test13777_ParseLongNameNonCurrencyMode() throws {
        #expect(try #require(numberFormatter(skeleton: "currency/USD unit-width-full-name", locale: "en-US")).format(1.5) == "1.50 US dollars")
    }

    @Test func Test13850_EmptyStringCurrency() {
        // The currency of en-US, and no currency after setCurrency("") or setCurrency(nullptr).
        #expect(DecimalFormatModel(style: 3, "en-US").format(1) == "$1.00")
        #expect(full.currencyFormat.formatter(style: .standard, currencyCode: "XXX", inLocaleIdentifier: "en-US").format(1) == "\u{00A4}1.00")
    }

    @Test func TestCurrencyFractionDigits() {
        // The currency format of ja_JP, and the same with its currency set again: the same text.
        let local = DecimalFormatModel(style: 3, "ja-JP")
        #expect(local.currency == "JPY")
        #expect(local.format(99.12345) == full.currencyFormat.formatter(style: .standard, currencyCode: "JPY", inLocaleIdentifier: "ja-JP").format(99.12345))
    }

    @Test func Test20186_SpacesAroundSemicolon() throws {
        #expect(try DecimalFormatModel("0.00 ; -0.00").format(1) == "1.00 ")
        #expect(try DecimalFormatModel("0.00 ; -0.00").format(-1) == " -1.00")
        #expect(try DecimalFormatModel("0.00;").format(1) == "1.00")
        #expect(try DecimalFormatModel("0.00;").format(-1) == "-1.00")
        #expect(try DecimalFormatModel("0.00;0.00").format(1) == "1.00")
        #expect(try DecimalFormatModel("0.00;0.00").format(-1) == "1.00")
        #expect(try DecimalFormatModel(" 0.00 ; -0.00 ").format(1) == " 1.00 ")
        #expect(try DecimalFormatModel(" 0.00 ; -0.00 ").format(-1) == " -1.00 ")
    }

    @Test func TestFormatFastpaths() throws {
        #expect(try DecimalFormatModel("0000").format(1) == "0001")
        let wide = try DecimalFormatModel("0000000000000000000")
        #expect(wide.format(Int.min) == "-9223372036854775808")
        #expect(wide.format(Int.max) == "9223372036854775807")
        #expect(wide.format(0) == "0000000000000000000")
        #expect(wide.format(Int.min + 1) == "-9223372036854775807")
    }

    @Test func TestDecimal() {
        // The part that formats: decimal numbers as text in en_US.
        let us = DecimalFormatModel(style: 0, "en-US")
        #expect(us.format(decimal: "244444444444444444444444444444444444446.4") == "244,444,444,444,444,444,444,444,444,444,444,444,446.4")
        #expect(us.format(decimal: "123.4566666666666666666666666666666666621E+40") == "1,234,566,666,666,666,666,666,666,666,666,666,666,621,000")
        #expect(us.format(decimal: "666.666") == "666.666")
    }
}

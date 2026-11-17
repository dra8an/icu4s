// Number formatting: precision, rounding, grouping, signs, percent, scientific notation, numbering systems.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
import ICU4STestSupport

@Suite struct NumberFormatTests {
    func text(_ skeleton: String, _ number: String, _ locale: String = "en") throws -> String {
        let options = try #require(ICUNumberOptions(skeleton: skeleton), "\(skeleton)")
        return try #require(full.numberFormat.formatter(options, inLocaleIdentifier: locale).format(decimal: number))
    }

    @Test func theDefaults() {
        let english = full.numberFormat.formatter(inLocaleIdentifier: "en")
        // At most 6 digits after the decimal point, groups of 3.
        #expect(english.format(1234567.891) == "1,234,567.891" && english.format(0.123456789) == "0.123457" && english.format(-5) == "-5")
        #expect(english.format(Double.nan) == "NaN" && english.format(-Double.infinity) == "-∞")
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "de").format(1234567.891) == "1.234.567,891")
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "fr").format(1234567.891) == "1\u{202F}234\u{202F}567,891")
        // The groups of India; the digits of Arabic and of Bengali.
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "hi").format(1234567.891) == "12,34,567.891")
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "ar-EG").format(1234.5) == "١٬٢٣٤٫٥")
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "bn").format(-1234.5) == "-১,২৩৪.৫")
        // Spanish has no separator in a number with 4 digits before the decimal point.
        #expect(full.numberFormat.formatter(inLocaleIdentifier: "es").format(1234) == "1234" && full.numberFormat.formatter(inLocaleIdentifier: "es").format(12345) == "12.345")
    }

    @Test func rounding() throws {
        // A half goes to the even digit. The digits are those of the decimal text of the number, not of its binary value.
        #expect(try text(".0", "0.15") == "0.2" && text(".0", "0.25") == "0.2" && text(".0", "0.35") == "0.4")
        #expect(full.numberFormat.formatter(ICUNumberOptions(skeleton: ".00")!, inLocaleIdentifier: "en").format(1.005) == "1.00")
        #expect(try text(".00 rounding-mode-half-up", "1.005") == "1.01" && text(".0 rounding-mode-down", "-0.99") == "-0.9")
        #expect(try text("rounding-mode-ceiling .0", "-0.04") == "-0.0" && text("rounding-mode-floor .0", "-0.04") == "-0.1")
        // Significant digits; an increment.
        #expect(try text("@@@", "1234.5678") == "1,230" && text("@@@", "0.000123456") == "0.000123" && text("@@#", "5") == "5.0")
        #expect(try text("precision-increment/0.05", "1.225") == "1.20" && text("precision-increment/0.5", "1.275") == "1.5")
        #expect(try text("precision-increment/0.25", "1.225") == "1.25" && text("precision-increment/20", "87650") == "87,640")
        #expect(try text(".00/w", "5") == "5" && text(".00/w", "1.5") == "1.50" && text(".##/@@@r", "1.005") == "1.00" && text(".##/@@@r", "1234.5678") == "1,234.57")
    }

    @Test func signsAndWidths() throws {
        #expect(try text("sign-always", "5") == "+5" && text("sign-always", "0") == "+0" && text("sign-except-zero", "0") == "0")
        #expect(try text("sign-never", "-5") == "5" && text("sign-negative .0", "-0.04") == "0.0" && text(".0", "-0.04") == "-0.0")
        #expect(try text("integer-width/*000", "5") == "005" && text("integer-width/##00", "12345") == "2,345" && text("integer-width-trunc", "12.5") == ".5")
        #expect(try text("decimal-always", "5") == "5." && text("group-off", "1234567") == "1234567" && text("group-min2", "1234") == "1234")
        #expect(try text("group-thousands", "1234567", "hi") == "1,234,567" && text("group-on-aligned", "1234", "es") == "1.234")
    }

    @Test func percentAndScientific() throws {
        // "percent" does not multiply by 100; "scale/100" does.
        #expect(try text("percent", "0.5") == "0.5%" && text("percent scale/100", "0.256") == "25.6%" && text("%x100 .00", "0.25611") == "25.61%")
        #expect(try text("percent scale/100", "0.256", "de") == "25,6\u{A0}%" && text("permille scale/1000", "0.256") == "256‰")
        #expect(try text("scientific", "1234.5678") == "1.234568E3" && text("engineering", "12345") == "12.345E3" && text("scientific", "0.00012") == "1.2E-4")
        #expect(try text("scientific/+ee/sign-always", "1234") == "1.234E+03" && text("E0 @@", "999") == "1.0E3" && text("scientific", "0") == "0E0")
        #expect(try text("scientific", "NaN") == "NaN" && text("numbering-system/arab", "1234.5") == "١٬٢٣٤٫٥" && text("latin", "1234.5", "ar-EG") == "1,234.5")
    }

    @Test func skeletons() {
        // A skeleton with an error, or with a setting that the library does not have yet.
        for skeleton in ["nonsense", ".00 .0", "@@@/x", "precision-increment/abc", "scale/3", "compact-short", "currency/USD", "sign-always sign-never", ".0#0"] {
            #expect(ICUNumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
        #expect(ICUNumberOptions(skeleton: "")?.precision == nil && ICUNumberOptions(skeleton: "  .00   group-off ")?.precision == .fraction(min: 2, max: 2))
        #expect(ICUNumberOptions(skeleton: "precision-increment/0.050")?.precision == .increment(50, magnitude: -3, minFraction: 3))
        #expect(ICUNumberOptions(skeleton: "precision-increment/100")?.precision == .increment(1, magnitude: 2, minFraction: 0))
    }

    @Test func thePartsOfAPattern() throws {
        let pattern = try #require(NumberPattern("#,##,##0.00#;(#)"))
        #expect(pattern.positive.grouping == (3, 2, 1) && pattern.positive.integerNumerals == 1 && pattern.positive.fractionNumerals == 2 && pattern.positive.fractionHashSigns == 1)
        #expect(pattern.negative?.prefix == "(" && pattern.negative?.suffix == ")")
        let currency = try #require(NumberPattern("¤ #,##0.05 'x%'"))
        // A sign in quotes is text.
        #expect(currency.positive.hasCurrencySign && !currency.positive.hasPercentSign && currency.positive.increment?.doubleValue == 0.05)
        #expect(NumberPattern("#,#0#") == nil && NumberPattern("0.#0") == nil && NumberPattern("#,") == nil && NumberPattern("0;") != nil)
        let symbols = NumberAffixSymbols()
        #expect(pattern.affix(prefix: true, .negative, symbols) == "(" && pattern.affix(prefix: true, .positiveWithSign, symbols) == "+")
        #expect(currency.affix(prefix: false, .positive, symbols) == " x%" && currency.affix(prefix: true, .negative, symbols) == "-¤ ")
    }

    @Test func theDigitsOfANumber() {
        var value = DecimalQuantity(1234.5678)
        #expect(value.magnitude == 3 && value.precision == 8 && value.digit(0) == 4 && value.digit(-4) == 8 && value.digit(7) == 0)
        value.round(toMagnitude: -2, .halfEven)
        #expect(value.doubleValue == 1234.57)
        value.round(toIncrement: 25, magnitude: 0, .halfEven)
        #expect(value.doubleValue == 1225)
        #expect(DecimalQuantity(decimal: "1e-7")?.magnitude == -7 && DecimalQuantity(decimal: "abc") == nil && DecimalQuantity(decimal: "-0")?.isNegative == true)
        #expect(DecimalQuantity(5e-324).magnitude == -324 && DecimalQuantity(1.7976931348623157e308).magnitude == 308 && DecimalQuantity(Int.min).precision == 19)
    }

    /// ICU4C 80 for 84 skeletons and 63 numbers in 6 locales.
    @Test func againstICU4C() throws {
        var formatters: [String: ICUNumberFormatter] = [:]
        var same = 0, different = 0
        for line in golden("numbers-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if formatters[key] == nil { formatters[key] = full.numberFormat.formatter(try #require(ICUNumberOptions(skeleton: fields[1])), inLocaleIdentifier: fields[0]) }
            let formatter = formatters[key]!
            let text = fields[2].hasPrefix("d:")
                ? formatter.format(["NaN": Double.nan, "Infinity": .infinity][String(fields[2].dropFirst(2))] ?? Double(fields[2].dropFirst(2))!)
                : try #require(formatter.format(decimal: fields[2]))
            if text == fields[3] { same += 1 } else { different += 1 }
        }
        // The largest double to an increment: 3 skeletons in 6 locales (Verification/known-differences.md).
        #expect(same == 31_734 && different == 18)
    }
}

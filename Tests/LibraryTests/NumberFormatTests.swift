// Number formatting: precision, rounding, grouping, signs, percent, scientific notation, numbering systems.

import Foundation
import Testing
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import NumberRanges
@testable import NumberingSystems
import TestSupport

@Suite struct NumberFormatTests {
    func text(_ skeleton: String, _ number: String, _ locale: String = "en") throws -> String {
        let options = try #require(NumberOptions(skeleton: skeleton), "\(skeleton)")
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
        #expect(full.numberFormat.formatter(NumberOptions(skeleton: ".00")!, inLocaleIdentifier: "en").format(1.005) == "1.00")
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
        for skeleton in ["nonsense", ".00 .0", "@@@/x", "precision-increment/abc", "scale/x", "compact-short/x", "currency/us", "currency/us1", "currency", "measure-unit/meter", "measure-unit", "unit", "sign-always sign-never", ".0#0"] {
            #expect(NumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
        #expect(NumberOptions(skeleton: "")?.precision == nil && NumberOptions(skeleton: "  .00   group-off ")?.precision == .fraction(min: 2, max: 2))
        #expect(NumberOptions(skeleton: "precision-increment/0.050")?.precision == .increment(50, magnitude: -3, minFraction: 3))
        #expect(NumberOptions(skeleton: "precision-increment/100")?.precision == .increment(1, magnitude: 2, minFraction: 0))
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

    /// ICU4C 80 for 133 skeletons and 88 numbers in 3 locales.
    @Test func againstICU4C() throws {
        var formatters: [String: NumberOptionsFormatter] = [:]
        var same = 0, different = 0
        for line in golden("numbers-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if formatters[key] == nil {
                let options = try #require(NumberOptions(skeleton: fields[1]))
                var isCompact = false
                if case .compact = options.notation { isCompact = true }
                if case .currency = options.unit {
                    formatters[key] = isCompact ? full.compactCurrencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: fields[0])
                        : full.currencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: fields[0])
                } else {
                    formatters[key] = isCompact ? full.compactNumberFormat.formatter(options, inLocaleIdentifier: fields[0])
                        : full.numberFormat.formatter(options, inLocaleIdentifier: fields[0])
                }
            }
            let formatter = formatters[key]!
            let text = fields[2].hasPrefix("d:")
                ? formatter.format(["NaN": Double.nan, "Infinity": .infinity][String(fields[2].dropFirst(2))] ?? Double(fields[2].dropFirst(2))!)
                : try #require(formatter.format(decimal: fields[2]))
            if text == fields[3] { same += 1 } else { different += 1 }
        }
        // The largest double to an increment: 3 skeletons in 3 locales (Verification/known-differences.md).
        #expect(same == 35_103 && different == 9)
    }
}

@Suite struct CompactNotationTests {
    func text(_ skeleton: String, _ number: String, _ locale: String = "en") throws -> String {
        let options = try #require(NumberOptions(skeleton: skeleton), "\(skeleton)")
        return try #require(full.compactNumberFormat.formatter(options, inLocaleIdentifier: locale).format(decimal: number))
    }

    /// The values are those of ICU4C 80.
    @Test func shortAndLong() throws {
        let english = full.compactNumberFormat.formatter(inLocaleIdentifier: "en")
        // A whole number, but at least 2 digits.
        #expect(english.format(1234) == "1.2K" && english.format(12345) == "12K" && english.format(1_500_000) == "1.5M" && english.format(999) == "999")
        // 999,999 rounds to 1,000K: that is 1M.
        #expect(english.format(999_999) == "1M" && english.format(-1234) == "-1.2K" && english.format(0) == "0" && english.missing.isEmpty)
        #expect(try text("compact-long", "1234") == "1.2 thousand" && text("compact-long", "2000000") == "2 million" && text("K .00", "1234") == "1.23K")
        // German has no short form for thousands. French: "mille" alone for exactly 1000, and the plural forms.
        #expect(try text("compact-short", "1234", "de") == "1234" && text("compact-short", "1234567", "de") == "1,2\u{A0}Mio." && text("compact-long", "1234", "de") == "1,2 Tausend")
        #expect(try text("compact-long", "1000", "fr") == "mille" && text("compact-long", "1234", "fr") == "1,2 millier" && text("compact-long", "2000", "fr") == "2 mille")
        // Japanese counts in units of 10,000. Hindi in lakh and crore.
        #expect(try text("compact-short", "12345678", "ja") == "1235万" && text("compact-short", "1234567", "hi") == "12\u{A0}लाख")
        #expect(try text("compact-short sign-always", "1234") == "+1.2K" && text("compact-short numbering-system/arab", "1234") == "١٫٢K")
    }

    @Test func aFormatterWithNoCompactData() throws {
        // The value for plain numbers has no compact patterns: simple notation, and the formatter says what is missing.
        let formatter = full.numberFormat.formatter(try #require(NumberOptions(skeleton: "compact-short")), inLocaleIdentifier: "en")
        #expect(formatter.missing == ["compact notation"] && formatter.format(1234) == "1234" && formatter.format(12345) == "12,345")
        let percent = full.compactNumberFormat.formatter(try #require(NumberOptions(skeleton: "compact-short percent")), inLocaleIdentifier: "en")
        // A percentage in compact notation is written as a unit of measure: the formatter of the product Units has it.
        #expect(percent.missing == ["units"])
    }

    @Test func thePatternsOfALocale() throws {
        let table = TableReader(table: full.compactNumberFormat.compact, locales: full.compactNumberFormat.locales, kind: 8, name: "numbers/compact")
        func data(_ locale: String, long: Bool) -> CompactData? {
            CompactData(table: table, start: LocaleStart(table: table, kind: "numbers/compact", identifier: locale).start, system: "latn", long: long, currency: false)
        }
        let english = try #require(data("en", long: false))
        #expect(english.texts[3][5] == "0K" && english.texts[5][5] == "000K" && english.multipliers[3] == -3 && english.multipliers[5] == -3 && english.largestMagnitude == 14)
        #expect(english.multiplier(2) == 0 && english.multiplier(30) == -12)
        // Konkani: the long pattern for "one" is the short pattern, as CLDR's "inherit" mark says.
        let konkani = try #require(data("kok", long: true))
        #expect(konkani.texts[3][1] == "0हज" && konkani.texts[3][5] == "0 हजार")
        // Asturian has long patterns up to 10 to the power 8: a larger number has the pattern of that magnitude.
        #expect(try #require(data("ast", long: true)).largestMagnitude == 8)
    }
}

@Suite struct CurrencyFormatTests {
    func text(_ skeleton: String, _ number: String, _ locale: String = "en") throws -> String {
        let options = try #require(NumberOptions(skeleton: skeleton), "\(skeleton)")
        var isCompact = false
        if case .compact = options.notation { isCompact = true }
        let formatter = isCompact ? full.compactCurrencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale) : full.currencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
        return try #require(formatter.format(decimal: number))
    }

    /// The values are those of ICU4C 80.
    @Test func amounts() throws {
        let dollars = full.currencyFormat.formatter(currencyCode: "USD", inLocaleIdentifier: "en")
        #expect(dollars.format(1234.5) == "$1,234.50" && dollars.format(-5) == "-$5.00" && dollars.missing.isEmpty)
        #expect(full.currencyFormat.formatter(currencyCode: "EUR", inLocaleIdentifier: "de").format(1234.5) == "1.234,50\u{A0}€")
        // The digits of the currency: none for the yen, 3 for the dinar of Bahrain.
        #expect(try text("currency/JPY", "1234.5") == "¥1,234" && text("currency/BHD", "1234.5") == "BHD\u{A0}1,234.500")
        // The widths. A space after a currency that ends with a letter.
        #expect(try text("currency/USD unit-width-iso-code", "5") == "USD\u{A0}5.00" && text("currency/CAD unit-width-narrow", "5") == "$5.00" && text("currency/CAD", "5") == "CA$5.00")
        #expect(try text("currency/USD unit-width-full-name", "1") == "1.00 US dollars" && text("currency/USD unit-width-full-name precision-integer", "1") == "1 US dollar")
        #expect(try text("currency/EUR unit-width-full-name", "2.5", "fr") == "2,50 euros" && text("currency/USD unit-width-hidden", "5") == "5.00")
        // Accounting: a negative amount in parentheses.
        #expect(try text("currency/USD sign-accounting", "-5") == "($5.00)" && text("currency/USD sign-accounting", "-5", "de") == "-5,00\u{A0}$")
        // Cash: the Swiss franc to 0.05.
        #expect(try text("currency/CHF precision-currency-cash", "1.23") == "CHF\u{A0}1.25" && text("currency/CHF", "1.23") == "CHF\u{A0}1.23")
        // Compact.
        #expect(try text("currency/USD compact-short", "1234") == "$1.2K" && text("currency/EUR compact-short", "1234567", "de") == "1,2\u{A0}Mio.\u{A0}€")
        #expect(try text("currency/USD compact-short unit-width-full-name", "1234") == "1.2K US dollars")
        // A code that is no currency of the data: the 3 letters.
        #expect(try text("currency/XYZ", "5") == "XYZ\u{A0}5.00")
    }

    @Test func aCurrencyWithSeparatorsOfItsOwn() throws {
        // The Portuguese escudo has "$" as its decimal separator in Portugal, but not in Cape Verde.
        #expect(try text("currency/PTE", "1.5", "pt-PT") == "1$50\u{A0}\u{200B}" && text("currency/PTE", "1.5", "pt-CV") == "1,50\u{A0}PTE")
        // English of Europe has a pattern for the euro: "." and "," also where a number has "," and ".".
        #expect(try text("currency/EUR", "1234.5", "en-BE") == "€1,234.50" && text("currency/USD", "1234.5", "en-BE") == "1.234,50\u{A0}US$")
    }

    @Test func aFormatterWithNoCurrencyData() throws {
        let formatter = full.numberFormat.formatter(try #require(NumberOptions(skeleton: "currency/USD")), inLocaleIdentifier: "en")
        #expect(formatter.missing == ["currencies"] && formatter.format(5) == "5")
    }

    /// The symbols and the names of 43 currencies in the sample locales, from ICU4C 80.
    @Test func namesAgainstICU4C() {
        var texts: [String: [String]] = [:]
        let whats = ["symbol", "narrow", "formal", "variant", "name", "zero", "one", "two", "few", "many", "other"]
        var same = 0, different = 0
        for line in golden("currencies-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if texts[key] == nil { texts[key] = full.currencyFormat.texts(ofCurrency: fields[1], inLocaleIdentifier: fields[0]) }
            if texts[key]![whats.firstIndex(of: fields[2])!] == fields[3] { same += 1 } else { different += 1 }
        }
        #expect(same == 15_488 && different == 0)
    }
}

/// The small readers that take the place of the standard library's (decision 120): the same answers.
@Suite struct SmallReaderTests {
    /// Every numbering system of DataBuild/tables.py has its code (its place in the list, from 1); other names have none.
    @Test func numberingSystemCodes() throws {
        let source = try String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/LibraryTests/NumberFormatTests.swift", with: "DataBuild/tables.py"), encoding: .utf8)
        let start = try #require(source.range(of: "\nNUMBERING_SYSTEMS = "))
        // NUMBERING_SYSTEMS = {name: code + 1 for code, name in enumerate("""adlm ahom ...""".split())}
        let list = source[start.upperBound...]
        let open = try #require(list.range(of: "\"\"\""))
        let close = try #require(list[open.upperBound...].range(of: "\"\"\""))
        let names = list[open.upperBound..<close.lowerBound].split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        #expect(names.count > 90)
        for (index, name) in names.enumerated() { #expect(numberingSystemCode(name) == index + 1, "\(name)") }
        for name in ["", "lat", "latnx", "LATN", "xyz", " latn", "latn "] { #expect(numberingSystemCode(name) == nil, "\(name)") }
    }

    @Test func decimalIntegers() {
        for text in ["0", "7", "-7", "+7", "0042", "-0", "9223372036854775807", "-9223372036854775808", "9223372036854775808",
                     "-9223372036854775809", "", "+", "-", "1.5", "1e3", " 1", "1 ", "12a", "--1", "+-1"] {
            #expect(decimalInteger(ArraySlice(text.utf8)) == Int(text), "\(text)")
        }
    }
}

/// Found by the number monkey (Verification/number_monkey_skeletons.py, 2026-11-25), with ICU4C's results.
@Suite struct NumberMonkeyFindings {
    private func format(_ skeleton: String, _ number: String, _ locale: String) -> String? {
        numberFormatter(skeleton: skeleton, locale: locale)?.format(decimal: number)
    }

    /// Found by malformed skeletons (2026-11-25), each rejected by ICU4C 80 too: an empty option, "%x100" with another
    /// scale, a usage with a unit that is not a unit of measure (an error when the formatter is made, as ICU4C's when it
    /// formats).
    @Test func malformedSkeletons() {
        #expect(NumberOptions(skeleton: "integer-width/") == nil && NumberOptions(skeleton: "precision-increment/") == nil)
        #expect(NumberOptions(skeleton: "scale/0 %x100") == nil && NumberOptions(skeleton: "%x100") != nil)
        #expect(numberFormatter(skeleton: "% usage/road", locale: "en") == nil && numberFormatter(skeleton: ".00 usage/road", locale: "en") == nil)
        #expect(numberFormatter(skeleton: "unit/meter usage/road", locale: "en") != nil)
    }

    /// Found by the usage monkey (2026-11-25): a mass in stones beyond 64 bits trapped (an Int conversion of the clamped
    /// whole number); ICU4C's int64 overflows there ("-2 st, ..."), the library writes the right size.
    @Test func mixedUnitBeyond64Bits() throws {
        let text = try #require(format("unit/earth-mass usage/person", "1", "en-GB"))
        #expect(text == "940,460,515,871,804,400,000,000 st, 0 lb")
        // Below 2^53 as before, as ICU4C: 100 kg in stones and pounds.
        #expect(format("unit/kilogram usage/person", "100", "en-GB") == "15 st, 10 lb")
    }

    /// Found by the number pattern monkey (2026-11-25): a pattern with both a per mille and a percent sign is multiplied by
    /// 100, as ICU4C's DecimalFormat (the percent counts). ICU4C 80's texts.
    @Test func percentBeforePerMilleInAPattern() throws {
        let formatter = try #require(full.numberFormat.formatter(pattern: "‰##0€%", inLocaleIdentifier: "en"))
        #expect(formatter.format(decimal: "1") == "‰100€%")
        #expect(formatter.format(decimal: "-2.25") == "-‰225€%")
    }

    /// Found by the number monkey with another seed (2026-11-25): the plural form is chosen before integer-width cuts the
    /// digits, also in scientific notation, as ICU4C. ICU4C 80's texts (in ar the form "one" of a meter has no number).
    @Test func pluralFormBeforeIntegerWidth() {
        let skeleton = "integer-width-trunc unit-width-full-name scientific measure-unit/length-meter"
        #expect(format(skeleton, "1", "en") == "0E0 meter")
        #expect(format(skeleton, "21", "en") == ".1E1 meters")
        #expect(format(skeleton, "1", "ar") == "متر")
        #expect(format("integer-width-trunc unit-width-full-name measure-unit/length-meter", "1", "en") == "0 meter")
    }

    /// Found by the unit-usage monkey with another seed (2026-11-25): floor rounding to significant digits of a Double
    /// just below a power of ten keeps its digits. ICU4C 80 gives "90" and "0.09 cm³" (it takes the magnitude of the
    /// Double's approximate digits; an ICU4C bug, not copied, known-differences.md); these are its texts for the same
    /// digits as a decimal string.
    @Test func floorOfADoubleBelowAPowerOfTen() throws {
        let twoDigits = try #require(numberFormatter(skeleton: "@@ rounding-mode-floor", locale: "en"))
        #expect(twoDigits.format(99.99999999999999) == "99")
        #expect(twoDigits.format(0.09999999999999999) == "0.099")
        #expect(format("measure-unit/volume-cup-jp usage/default rounding-mode-floor", "0.001", "de-DE") == "0,099 cm³")
    }

    /// Found by the range monkey with other seeds (2026-11-26). The collapse "unit" needs a currency that is written
    /// (unit-width-hidden writes none); the ends compare as ICU4C's DecimalQuantity ==, also the digits each must show;
    /// rounding-mode-unnecessary with a Double that needs no rounding is no error. ICU4C 80's texts, but the last: ICU4C
    /// gives an error for 4418.6 as a double, not as a decimal (an ICU4C bug, not copied, known-differences.md).
    @Test func rangeMonkeyFindings() throws {
        let hidden = try #require(numberFormatter(skeleton: "unit-width-hidden currency/USD", locale: "en"))
        #expect(hidden.formatRange(-3.83, -3.43, collapse: .unit) == "-3.83 – -3.43")
        let cut = try #require(numberFormatter(skeleton: "decimal-always @@* integer-width-trunc", locale: "en"))
        #expect(cut.formatRange(7.2, 3729.2) == ".2–.2")
        #expect(cut.formatRange(4418.6, 4419.6, identityFallback: .singleValue) == ".6")
        let unnecessary = try #require(numberFormatter(skeleton: ".## rounding-mode-unnecessary", locale: "en"))
        #expect(unnecessary.formatRange(4418.6, 4419.6) == "4,418.6–4,419.6")
        #expect(unnecessary.format(4418.6) == "4,418.6")
        #expect(unnecessary.formatRange(3, 4) == "3–4")
    }

    /// Found by the unit monkey in every identifier (2026-11-25): pt-PT has its own power patterns with no gender, and
    /// ICU4C takes them for a feminine unit too, not pt's feminine ones. ICU4C 80's texts.
    @Test func powerOfAFeminineUnitInAChildLocale() {
        #expect(format("unit/cubic-cup-metric unit-width-full-name", "1", "pt-PT") == "1 chávena métrica cúbico")
        #expect(format("unit/square-cup-metric unit-width-full-name", "2", "pt-PT") == "2 chávenas métricas quadrados")
        #expect(format("unit/cubic-cup-metric unit-width-full-name", "1", "pt") == "1 xícara métrica cúbica")
    }

    /// Found by the currency monkey (2026-11-25): the Omani rial sign U+20C4 (Unicode 17, newer than the standard
    /// library's tables) is a currency sign, so no space goes between it and the digits (ICU4C 80: "\u{20C4}1,000").
    @Test func newCurrencySigns() {
        #expect(format("currency/OMR unit-width-variant", "1", "af")?.unicodeScalars.elementsEqual("\u{20C4}1,000".unicodeScalars) == true)
        #expect(format("currency/OMR unit-width-variant", "-2.5", "en-ID")?.unicodeScalars.elementsEqual("-\u{20C4}2,500".unicodeScalars) == true)
    }

    /// Found by the range monkey (2026-11-25), as ICU4C 80 writes them: 1001 and -1001 are not identical in sign-never
    /// (the sign counts, as in DecimalQuantity ==); a per mille sign is not collapsed with `unit` (only a currency or a
    /// percent is); a pattern with no digits ("mille") takes away the inside of a collapsed range.
    @Test func ranges() throws {
        func range(_ skeleton: String, _ locale: String, _ a: Double, _ b: Double, _ collapse: RangeCollapse, _ fallback: RangeIdentityFallback) throws -> String {
            try #require(numberFormatter(skeleton: skeleton, locale: locale)).formatRange(a, b, collapse: collapse, identityFallback: fallback)
        }
        let cases: [(String, String, Double, Double, RangeCollapse, RangeIdentityFallback, String)] = [
            ("sign-never", "en", 1001, -1001, .auto, .singleValue, "1,001\u{2013}1,001"),
            ("permille", "en", 1, 5, .unit, .range, "1\u{2030} \u{2013} 5\u{2030}"),
            ("permille", "fr", 1, 5, .auto, .range, "1\u{2013}5\u{A0}\u{2030}"),
            ("compact-long", "fr", 1001, 1001.01, .auto, .range, "mille"),
            ("compact-long", "fr", 1001, 1001.01, .none, .range, "mille \u{2013} mille"),
        ]
        for (skeleton, locale, a, b, collapse, fallback, expected) in cases {
            let text = try range(skeleton, locale, a, b, collapse, fallback)
            #expect(text.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(locale) \(skeleton) \(a) \(b): \(text)")
        }
    }

    /// The rounding mode unnecessary (ICU4C 80's output): a number is written as it is when the precision keeps all of
    /// its digits (the default: 6 after the decimal point), else no text (U_FORMAT_INEXACT_ERROR); a Double gives "".
    @Test func roundingModeUnnecessary() throws {
        #expect(format("rounding-mode-unnecessary", "1.5", "en") == "1.5")
        #expect(format("rounding-mode-unnecessary", "-166778.3703", "en") == "-166,778.3703")
        #expect(format("rounding-mode-unnecessary", "0.1234567", "en") == nil)
        #expect(format("rounding-mode-unnecessary .00", "-32.040", "en") == "-32.04")
        #expect(format("rounding-mode-unnecessary .00", "-32.045", "en") == nil)
        #expect(format("rounding-mode-unnecessary precision-increment/0.05", "1.15", "en") == "1.15")
        #expect(format("rounding-mode-unnecessary precision-increment/0.05", "1.17", "en") == nil)
        #expect(format("rounding-mode-unnecessary @@@", "1230", "en") == "1,230")
        #expect(format("rounding-mode-unnecessary @@@", "1231", "en") == nil)
        let formatter = try #require(numberFormatter(skeleton: "rounding-mode-unnecessary", locale: "en"))
        #expect(formatter.format(0.1) == "0.1" && formatter.format(0.1234567) == "")
    }

    /// A zero keeps its sign when it is scaled: ICU4C's multiplyBy leaves a zero as it is.
    @Test func zeroKeepsItsSignWhenScaled() {
        #expect(format("scale/-1", "0", "en") == "0")
        #expect(format("scale/-1", "-0", "en") == "-0")
        #expect(format("scale/-1", "1", "en") == "-1")
    }

    /// The sign is chosen before the integer width cuts the number: 1 cut to nothing is still positive.
    @Test func signBeforeIntegerWidth() {
        let skeleton = "unit-width-narrow integer-width-trunc rounding-mode-down sign-accounting-except-zero currency/USD"
        #expect(format(skeleton, "1", "en") == "+$.00")
        #expect(format(skeleton, "-1", "en") == "($.00)")
    }

    /// The plural rules are tried in ICU4C's order (by the names of the categories): French 5E-2 is "many" (e != 0..5)
    /// before "one" (i = 0,1).
    @Test func pluralRulesInICU4COrder() {
        #expect(format("decimal-auto unit-width-iso-code scientific group-off unit/kilometer", "0.05", "fr") == "5E-2\u{A0}kilomètres")
        #expect(format("decimal-auto unit-width-iso-code scientific group-off unit/kilometer", "1", "fr") == "1E0\u{A0}kilomètre")
        #expect(format("group-min2 scale/0.5 engineering currency/EUR unit-width-full-name", "1", "fr") == "500,00E-3 euros")
    }
}

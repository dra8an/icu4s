// A number formatter from a pattern or from a style of the locale (what ICU4C's DecimalFormat does).
// The values are those of ICU4C 80.

import Foundation
import Testing
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport

@Suite struct NumberStyleTests {
    func text(_ pattern: String, _ number: String, _ locale: String = "en") throws -> String {
        let formatter = try #require(full.numberFormat.formatter(pattern: pattern, inLocaleIdentifier: locale), "\(pattern)")
        return try #require(formatter.format(decimal: number))
    }

    func money(_ pattern: String, _ code: String, _ number: String, _ locale: String = "en") throws -> String {
        let formatter = try #require(full.currencyFormat.formatter(pattern: pattern, currencyCode: code, inLocaleIdentifier: locale), "\(pattern)")
        return try #require(formatter.format(decimal: number))
    }

    @Test func theStylesOfALocale() {
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "en").format(1234567.891) == "1,234,567.891")
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "hi").format(1234567.891) == "12,34,567.891")
        // The rule of Spanish for a number with 4 digits counts for a style too (decision 209; ICU4C's DecimalFormat: "1.234").
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "es").format(1234) == "1234")
        #expect(full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: "es").format(12345) == "12.345")
        #expect(full.numberFormat.formatter(style: .percent, inLocaleIdentifier: "de").format(0.125) == "12\u{A0}%")
        #expect(full.numberFormat.formatter(style: .percent, inLocaleIdentifier: "ar").format(0.5) == "50\u{200E}%\u{200E}")
        let scientific = full.numberFormat.formatter(style: .scientific, inLocaleIdentifier: "en")
        #expect(scientific.format(1234567.891) == "1.234567891E6" && scientific.format(0) == "0E0")
    }

    @Test func theCurrencyStylesOfALocale() {
        #expect(full.currencyFormat.formatter(style: .standard, currencyCode: "EUR", inLocaleIdentifier: "de-CH").format(1234.5678) == "EUR\u{A0}1'234.57")
        #expect(full.currencyFormat.formatter(style: .accounting, currencyCode: "USD", inLocaleIdentifier: "en").format(-2.5) == "($2.50)")
        #expect(full.currencyFormat.formatter(style: .standard, currencyCode: "JPY", inLocaleIdentifier: "ja").format(1234.5678) == "\u{FFE5}1,235")
        #expect(full.currencyFormat.formatter(style: .standard, currencyCode: "CHF", inLocaleIdentifier: "fr").format(-1) == "-1,00\u{A0}CHF")
    }

    @Test func theDigitsOfAPattern() throws {
        #expect(try text("00000", "123") == "00123" && text("@@@", "1234.5678") == "1230" && text(".##", "0.5") == ".5" && text("0.", "12") == "12.")
        #expect(try text("#,##,##0.00", "1234567.891", "de") == "12.34.567,89")
        // An increment.
        #expect(try text("0.05", "1.225") == "1.20" && text("#,##0.25", "9.995") == "10.00")
        // A percentage is multiplied by 100, a per mille by 1000.
        #expect(try text("0.0%", "0.125", "de") == "12,5%" && text("#,##0.00\u{2030}", "0.5") == "500.00\u{2030}")
    }

    @Test func scientificPatterns() throws {
        #expect(try text("##0.#####E0", "12345") == "12.345E3" && text("00.###E0", "12345") == "12.345E3" && text("0.0E+00", "1234567") == "1.2E+06")
        #expect(try text(".00E0", "0") == ".00E0" && text(".00E0", "12345") == ".12E5" && text("#E0", "12345") == "1.2345E4" && text("@@##E0", "12345") == "1.234E4")
    }

    @Test func theTextAroundANumber() throws {
        #expect(try text("+#;-#", "-12") == "-12" && text("#,##0.00;(#,##0.00)", "-1234.5678") == "(1,234.57)" && text("'a'0'b'", "5") == "a5b")
    }

    @Test func padding() throws {
        #expect(try text("*x#,##0.00", "12") == "xxx12.00" && text("#,##0*x", "12") == "12xxx")
        // The space between a currency and a digit does not count for the width (as in ICU4C).
        #expect(try money("*x\u{A4}#,##0.00", "EUR", "1", "de-CH") == "xxEUR\u{A0}1.00")
    }

    @Test func patternsWithACurrency() throws {
        // The digits are those of the currency, not of the pattern.
        #expect(try money("\u{A4}\u{A4} #,##0", "USD", "1234.5678") == "USD 1,234.57" && money("\u{A4}0.05", "CHF", "1.225") == "CHF\u{A0}1.22")
        // The name of the currency in the plural form of the number.
        #expect(try money("#,##0.00 \u{A4}\u{A4}\u{A4}", "JPY", "1", "fr") == "1 yen japonais" && money("#,##0.00 \u{A4}\u{A4}\u{A4}", "JPY", "2", "fr") == "2 yens japonais")
    }

    @Test func aPatternWithAnError() {
        #expect(NumberOptions(pattern: "#,##0.0#0") == nil && full.numberFormat.formatter(pattern: "0.0.0", inLocaleIdentifier: "en") == nil)
    }

    /// The largest double to an increment that does not divide it: every digit is right
    /// (the number is 17976931348623157 with 292 zeros; the next multiple of 0.015 is 0.005 above it).
    @Test func aVeryLargeNumberToAnIncrement() throws {
        let text = full.numberFormat.formatter(pattern: "#,##0.015", inLocaleIdentifier: "en")?.format(1.7976931348623157e308) ?? ""
        #expect(text.hasPrefix("179,769,313,486,231,570,000,") && text.hasSuffix(",000.005") && text.count == 415)
    }

    /// ICU4C 80 for 71 patterns and styles with 88 numbers in 6 locales.
    @Test func againstICU4C() throws {
        var formatters: [String: NumberOptionsFormatter] = [:]
        var same = 0, different = 0
        for line in golden("patterns-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let (locale, item, number) = (fields[0], fields[1], fields[2])
            let key = locale + "\t" + item
            if formatters[key] == nil {
                if item.hasPrefix("style:") {
                    let parts = item.split(separator: ":").map(String.init)
                    switch parts[1] {
                    case "decimal": formatters[key] = full.numberFormat.formatter(style: .decimal, inLocaleIdentifier: locale)
                    case "percent": formatters[key] = full.numberFormat.formatter(style: .percent, inLocaleIdentifier: locale)
                    case "scientific": formatters[key] = full.numberFormat.formatter(style: .scientific, inLocaleIdentifier: locale)
                    case "currency": formatters[key] = full.currencyFormat.formatter(style: .standard, currencyCode: parts[2], inLocaleIdentifier: locale)
                    default: formatters[key] = full.currencyFormat.formatter(style: .accounting, currencyCode: parts[2], inLocaleIdentifier: locale)
                    }
                } else if item.hasPrefix("currency:") {
                    formatters[key] = try #require(full.currencyFormat.formatter(pattern: String(item.dropFirst(13)), currencyCode: String(item.dropFirst(9).prefix(3)), inLocaleIdentifier: locale))
                } else {
                    formatters[key] = try #require(full.numberFormat.formatter(pattern: item, inLocaleIdentifier: locale), "\(item)")
                }
            }
            let formatter = formatters[key]!
            let text = number.hasPrefix("d:")
                ? formatter.format(["NaN": Double.nan, "Infinity": .infinity][String(number.dropFirst(2))] ?? Double(number.dropFirst(2))!)
                : try #require(formatter.format(decimal: number))
            if text == fields[3] { same += 1 } else { different += 1 }
        }
        // The largest double to an increment: 2 patterns in 6 locales (Verification/known-differences.md). And 75 lines of
        // the styles in es with a 4-digit number: a style follows the locale's rule, "1234" (decision 209); ICU4C's
        // DecimalFormat writes "1.234".
        #expect(same == 38_457 && different == 87, "\(same) \(different)")
    }
}

@Suite struct RegionCurrencyTests {
    /// The values are those of ICU4C 80 (ucurr_forLocale).
    @Test func theCurrencyOfARegion() {
        let money = full.currencyFormat
        #expect(money.currencyCode(ofRegion: "DE") == "EUR" && money.currencyCode(ofRegion: "jp") == "JPY" && money.currencyCode(ofRegion: "ZW") == "ZWG")
        #expect(money.currencyCode(ofRegion: "QQ") == nil && money.currencyCode(ofRegion: "419") == nil)
        #expect(money.localCurrencyCode(inLocaleIdentifier: "en-US") == "USD" && money.localCurrencyCode(inLocaleIdentifier: "zh-Hant-TW") == "TWD")
        #expect(money.localCurrencyCode(inLocaleIdentifier: "sr_Latn_RS") == "RSD")
        // A locale with no region has no currency, as in ICU4C.
        #expect(money.localCurrencyCode(inLocaleIdentifier: "en") == nil && money.localCurrencyCode(inLocaleIdentifier: "es-419") == nil)
        let code = money.localCurrencyCode(inLocaleIdentifier: "de-CH") ?? "XXX"
        #expect(money.formatter(style: .standard, currencyCode: code, inLocaleIdentifier: "de-CH").format(1234.5) == "CHF\u{A0}1'234.50")
    }
}

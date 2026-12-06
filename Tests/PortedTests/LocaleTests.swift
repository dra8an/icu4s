// loctest.cpp and cloctst.c of ICU4C: the tests of these files that format with a locale or read its data, beside the
// display names (LocaleDisplayNamesTests.swift). The other tests are about Locale itself (see
// Verification/icu4c-test-audit.tsv). Audit of 2026-11-19.

import Foundation
import Testing
import DataKit
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport

@Suite struct LocaleTestFormats {
    @Test func Test4139940() throws {
        // Monday in Hungarian has ő (U+0151), not ô.
        let text = try TestSetup.formatter("EEEE", "hu").format(secondsSince1970: TestSetup.date(1998, 4, 13), in: TestSetup.zone)
        #expect(text.contains("\u{0151}") && !text.contains("\u{00F4}"), "\(text)")
    }

    @Test func Test4143951() throws {
        // The first day of the week in Russia is Monday (1; 0 is Sunday).
        #expect(try TestSetup.formatter("e", "ru").week.firstWeekday == 1)
    }

    @Test func Test4105828() {
        for locale in ["zh", "zh-CN", "zh-TW", "zh-HK"] {
            #expect(DecimalFormatModel(style: 1, locale).format(1) == "100%", "\(locale)")
        }
    }

    @Test func TestThaiCurrencyFormat() {
        // The positive prefix is the Baht sign and the suffix is empty: the text of a positive amount.
        let text = DecimalFormatModel(style: 3, "th-TH").format(1234.5)
        #expect(text.hasPrefix("\u{0E3F}") && text.last?.isNumber == true, "\(text)")
    }

    @Test func TestEuroSupport() {
        let locales = ["ca_ES", "de_AT", "de_DE", "de_LU", "el_GR", "en_BE", "en_IE", "en_GB@currency=EUR", "en_US@currency=EUR",
                       "es_ES", "eu_ES", "fi_FI", "fr_BE", "fr_FR", "fr_LU", "ga_IE", "gl_ES", "it_IT", "nl_BE", "nl_NL", "pt_PT"]
        for locale in locales {
            let code = full.currencyFormat.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(code == "EUR", "\(locale)")
            let formatter = full.currencyFormat.formatter(style: .standard, currencyCode: code ?? "XXX", inLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(formatter.format(271828.182845).contains("\u{20AC}") && formatter.format(-271828.182845).contains("\u{20AC}"), "\(locale)")
        }
        let currency = full.currencyFormat
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_US")) == "USD")
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_US@currency=EUR")) == "EUR")
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_GB@currency=EUR")) == "EUR")
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_US_Q")) == "USD")
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_QQ")) == nil)
        #expect(currency.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_US@currency=euro")) == "USD")
    }

    @Test func TestSierraLeoneCurrency21997() {
        #expect(full.currencyFormat.localCurrencyCode(inLocaleIdentifier: LocaleForm.bcp47("en_SL")) == "SLE")
    }
}

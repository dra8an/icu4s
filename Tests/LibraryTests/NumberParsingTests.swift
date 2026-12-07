// The number parsers (overnight T21, decision 228): ICU4C's strict parse on the formatters' settings.

import Testing
import Numbers
@testable import NumberParsing
import TestSupport

private func decimal(_ locale: String, _ grouping: NumberGrouping = .auto) -> DecimalParser {
    DecimalParser(full.numberFormat.decimalFormatter(grouping: grouping, inLocaleIdentifier: locale))
}

private func percent(_ locale: String) -> PercentParser {
    PercentParser(full.numberFormat.percentFormatter(inLocaleIdentifier: locale))
}

@Suite struct NumberParsingTests {
    @Test func decimals() {
        let en = decimal("en")
        let cases: [(String, String?)] = [
            ("1,234.5", "1234.5"), ("-1,234.5", "-1234.5"), ("1234", "1234"), ("0.25", "0.25"), (".5", "0.5"),
            ("1,23", nil), ("12,34,567", nil), ("1,234,567.891", "1234567.891"), ("1.5E3", "1500"), ("1.5e-3", "0.0015"),
            ("abc", nil), ("", nil), ("1,234.", "1234"), ("NaN", nil), ("∞", nil), ("+5", nil), ("5-", nil), ("1 234", nil),
            ("１２３", "123"),
        ]
        for (text, expected) in cases {
            #expect(en.parse(text)?.description == expected, "\(text)")
        }
        #expect(decimal("de").parse("1.234,5")?.description == "1234.5")
        #expect(decimal("de").parse("1,234.5") == nil)
        #expect(decimal("fr").parse("1\u{202F}234,5")?.description == "1234.5")
        #expect(decimal("ar").parse("\u{200E}-123.4")?.description == "-123.4")
        #expect(decimal("ar-u-nu-arab").parse("\u{061C}-١٢٣٫٤")?.description == "-123.4")
        #expect(decimal("hi-IN").parse("12,34,567")?.description == "1234567")
        #expect(decimal("en", .off).parse("1,234") == nil)
        #expect(decimal("zh-u-nu-hanidec").parse("一二三")?.description == "123")
    }

    @Test func percents() {
        #expect(percent("en").parse("12%")?.description == "0.12")
        #expect(percent("en").parse("12") == nil)
        #expect(percent("de").parse("12\u{A0}%")?.description == "0.12")
        #expect(percent("en").parse("-1,234.5%")?.description == "-12.345")
    }

    /// Round trips: what the formatters write, read back.
    @Test func roundTrips() {
        let values = ["0", "1", "-1", "1234.5", "-0.001", "1234567.891", "1000000", "0.5"]
        for locale in ["en", "de", "fr", "ar", "ar-u-nu-arab", "zh-u-nu-hanidec", "hi", "ja", "ru", "es", "pt-BR", "fa", "bn", "th-u-nu-thai", "de-CH"] {
            let formatter = full.numberFormat.decimalFormatter(inLocaleIdentifier: locale)
            let parser = DecimalParser(formatter)
            for value in values {
                let number = DecimalNumber(value)!
                let text = formatter.format(number)
                #expect(parser.parse(text)?.description == number.description, "\(locale) \(value) \(text)")
            }
        }
    }
}

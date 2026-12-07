// ICU4C's tests of strict number parsing (overnight T21, decision 228): DecimalFormat parses strictly unless
// setLenient(true) is called (getOrDefault(PARSE_MODE_STRICT)). The parsers are made as the tests' DecimalFormat (a
// pattern in a locale: the formatter of NumberDataDrivenTests), and read as ICU4C does: a parse passes when it reads
// something (its position is not 0), whatever follows; lenient halves are not applicable by design (decision 219).

import Testing
@testable import Numbers
@testable import NumberParsing
@testable import CurrencyParsing
import TestSupport

/// A parser as DecimalFormat(pattern, locale) of ICU4C; `currency`: the currency of a parseCurrency (its symbol in the
/// locale), or "XXX" ("¤") for a locale with no region.
private func parser(_ pattern: String, _ locale: String = "en", currency: String? = nil) -> NumberParseRules {
    var tuple = ["pattern": pattern, "locale": locale]
    if let currency, currency != "XXX" { tuple["currency"] = currency }
    let formatter = NumberDataDrivenTests.formatter(tuple).formatter!
    var names: CurrencyParseNames? = nil
    if let code = currency {
        let symbol = code == "XXX" ? "\u{A4}" : full.currencyFormat.texts(ofCurrency: code, inLocaleIdentifier: locale)[0]
        names = CurrencyParser.names(code: code, symbol: symbol, tables: full.currencyFormat, locale: locale)
    }
    return NumberParseRules(writer: formatter.writer, currency: names)
}

/// The number that a parse reads (ICU4C's unum_parseDouble and Formattable::getDouble), 0 when it fails.
private func value(_ result: (success: Bool, end: Int, value: DecimalNumber?, special: String?, currency: String?)) -> Double {
    guard result.success, result.end > 0, let number = result.value else { return 0 }
    return Double(number.description) ?? .nan
}

@Suite struct NumberFormatParseTests {
    /// numfmtst.cpp Test13737_ParseScientificStrict: the scientific instance of en ("#E0") reads "1.2" strictly.
    @Test func Test13737_ParseScientificStrict() {
        #expect(value(parser("#E0").parse("1.2")) == 1.2)
    }

    /// numfmtst.cpp Test20073_StrictPercentParseErrorIndex: "%2%" with "0%" fails at 0, with the error index 0.
    @Test func Test20073_StrictPercentParseErrorIndex() {
        let result = parser("0%", "en-US").parse("%2%")
        #expect(!result.success && result.end == 0)
    }

    /// numfmtst.cpp Test13734_StrictFlexibleWhitespace: "+  33" with "+0" and with "+ 0" fails.
    @Test func Test13734_StrictFlexibleWhitespace() {
        for pattern in ["+0", "+ 0"] {
            // ICU4C checks the parse position (0: failed), not the error index.
            #expect(!parser(pattern).parse("+  33").success, "\(pattern)")
        }
    }

    /// numfmtst.cpp Test13733_StrictAndLenient, its strict half: parseCurrency in English with the symbols of en.
    @Test func Test13733_StrictAndLenient() {
        let cases: [(String, String, Double)] = [
            ("CA$ 12", "\u{A4} 0", 12), ("CA$12", "\u{A4}0", 12), ("CAD 12", "\u{A4}\u{A4} 0", 12), ("12 CAD", "0 \u{A4}\u{A4}", 12),
            ("12 Canadian dollars", "0 \u{A4}\u{A4}\u{A4}", 12), ("$12 ", "\u{A4}\u{A4}\u{A4}\u{A4}0", 12), ("12$", "0\u{A4}\u{A4}\u{A4}\u{A4}", 12),
            ("CA$ 12", "\u{A4}0", 0), ("CA$ 12", "0 \u{A4}\u{A4}", 0), ("CA$ 12", "0 \u{A4}\u{A4}\u{A4}", 0), ("CA$ 12", "\u{A4}\u{A4}\u{A4}\u{A4}0", 0),
            ("CA$ 12", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0), ("CA$12", "\u{A4} 0", 0), ("CA$12", "\u{A4}\u{A4} 0", 0), ("CA$12", "0 \u{A4}\u{A4}", 0),
            ("CA$12", "0 \u{A4}\u{A4}\u{A4}", 0), ("CA$12", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0), ("CAD 12", "\u{A4}0", 0), ("CAD 12", "0 \u{A4}\u{A4}", 0),
            ("CAD 12", "0 \u{A4}\u{A4}\u{A4}", 0), ("CAD 12", "\u{A4}\u{A4}\u{A4}\u{A4}0", 0), ("CAD 12", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0),
            ("12 CAD", "\u{A4} 0", 0), ("12 CAD", "\u{A4}0", 0), ("12 CAD", "\u{A4}\u{A4} 0", 0), ("12 CAD", "\u{A4}\u{A4}\u{A4}\u{A4}0", 0),
            ("12 CAD", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0), ("12 Canadian dollars", "\u{A4} 0", 0), ("12 Canadian dollars", "\u{A4}0", 0),
            ("12 Canadian dollars", "\u{A4}\u{A4} 0", 0), ("12 Canadian dollars", "\u{A4}\u{A4}\u{A4}\u{A4}0", 0),
            ("12 Canadian dollars", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0), ("$12 ", "\u{A4} 0", 0), ("$12 ", "\u{A4}\u{A4} 0", 0), ("$12 ", "0 \u{A4}\u{A4}", 0),
            ("$12 ", "0 \u{A4}\u{A4}\u{A4}", 0), ("$12 ", "0\u{A4}\u{A4}\u{A4}\u{A4}", 0), ("12$", "\u{A4} 0", 0), ("12$", "\u{A4}0", 0),
            ("12$", "\u{A4}\u{A4} 0", 0), ("12$", "0 \u{A4}\u{A4}", 0), ("12$", "0 \u{A4}\u{A4}\u{A4}", 0), ("12$", "\u{A4}\u{A4}\u{A4}\u{A4}0", 0),
        ]
        for (text, pattern, expected) in cases {
            let result = parser(pattern, "en", currency: "XXX").parse(text)
            #expect(value(result) == expected, "\(text) with \(pattern): \(result)")
        }
    }

    /// cnumtst.c TestStrictParse, its strict half: the default pattern of 4 locales (unum_parseDouble reads what it can).
    @Test func TestStrictParse() {
        let locales = ["fr-FR", "en-US", "de", "de-CH"]
        let texts = ["1.234", "1,234", "1\u{A0}234", "1 234", "1.234,567"]
        let expected: [[Double]] = [[1, 1.234, 1234, 1234, 1], [1.234, 1234, 1, 1, 1.234], [1234, 1.234, 1, 1, 1234.567], [1.234, 1, 1234, 1234, 1.234]]
        for (row, locale) in locales.enumerated() {
            let rules = NumberParseRules(writer: full.numberFormat.decimalFormatter(inLocaleIdentifier: locale).writer)
            for (column, text) in texts.enumerated() {
                #expect(value(rules.parse(text)) == expected[row][column], "\(locale) \(text)")
            }
        }
    }
}

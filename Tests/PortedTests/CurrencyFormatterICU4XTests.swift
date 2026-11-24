// ICU4X's tests of its CurrencyFormatter (components/experimental/src/dimension/currency/format.rs and
// compact_format.rs): Tests/Golden/icu4x-currency-tests.json from Verification/icu4x_currency_cases.py. Ported on
// 2026-11-24, when CurrencyFormatter was found to write "€5" where ICU4C and ICU4X write "€5.00" (ICU4X's test_en_us
// has "$123.00" for 123): these tests would have found it.
//
// icu4s's CurrencyFormatter has the symbol, the narrow symbol and the name; those cases run on it. ICU4X's other forms
// (the ISO code "USD 12,345.67", no currency "12,345.67", the accounting usage "($12,345.67)", and the compact forms
// "$12K", "12 thousand US dollars") are in icu4s's lower layer only: those cases run on it, with ICU4C's skeleton of
// the same settings.
//
// The bar is ICU4C: each case has ICU4C's text for the same settings (`icu4c`, from the oracle), and the tests expect it.
// Where ICU4X's text differs, `differsFromICU4X` pins the cases, so that a change on either side shows.

import Foundation
import Testing
import Core
import Numbers
import Currencies
import NumberSkeletons
import TestSupport

struct CurrencyFormatterICU4XTests {
    struct Case: Sendable, CustomStringConvertible {
        let test: String, kind: String, locale: String, currency: String, accounting: Bool, value: String
        /// ICU4X's text, and ICU4C's for the same settings.
        let expected: String, icu4c: String
        var description: String { "\(test) \(kind) \(locale) \(currency) \(value)" }
    }

    static let cases: [Case] = {
        let data = try! Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/icu4x-currency-tests.json"))
        return (try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]).map {
            Case(test: $0["test"] as! String, kind: $0["kind"] as! String, locale: $0["locale"] as! String,
                 currency: $0["currency"] as! String, accounting: $0["accounting"] as! Bool, value: $0["value"] as! String,
                 expected: $0["expected"] as! String, icu4c: $0["icu4c"] as! String)
        }
    }()

    static func width(_ kind: String) -> CurrencyFormatter.Width? {
        switch kind {
        case "symbol": .short
        case "symbol_narrow": .narrow
        case "name": .long
        default: nil
        }
    }

    static let applicable = cases.filter { !$0.accounting && width($0.kind) != nil }
    /// All the cases also run on the lower layer: the small formatter is built on it, and both must give ICU4C's text.
    static let lowerLayer = cases

    /// ICU4C's skeleton for the settings of ICU4X's constructor: "compact_long_name" is "compact-long
    /// unit-width-full-name", the accounting usage "sign-accounting".
    static func skeleton(_ one: Case) -> String {
        var words = ["currency/" + one.currency]
        var kind = Substring(one.kind)
        if kind.hasPrefix("compact_long_") { words.append("compact-long"); kind = kind.dropFirst(13) }
        else if kind.hasPrefix("compact_") { words.append("compact-short"); kind = kind.dropFirst(8) }
        switch kind {
        case "symbol": break
        case "symbol_narrow": words.append("unit-width-narrow")
        case "name": words.append("unit-width-full-name")
        case "code": words.append("unit-width-iso-code")
        case "no_currency": words.append("unit-width-hidden")
        default: Issue.record("an ICU4X constructor not known here: \(one.kind)")
        }
        if one.accounting { words.append("sign-accounting") }
        return words.joined(separator: " ")
    }

    /// The cases where ICU4C and ICU4X differ (26 of 121, checked 2026-11-24), by kind of difference:
    /// - the Portuguese escudo in pt-PT (9): CLDR's symbol is U+200B and its decimal separator the cifrão "$"; ICU4C
    ///   writes them ("12,345$67\u{A0}\u{200B}", "1$3 mil \u{200B}"); ICU4X drops the space and the empty symbol
    ///   (CLDR-19771), and in compact forms writes the ISO code and the locale's decimal separator ("1,3 mil PTE");
    /// - no currency (4): ICU4C keeps the space of the pattern where the symbol was ("12 345,67\u{A0}");
    /// - the accounting usage in compact forms (5): ICU4C writes "-$12K", ICU4X "($12K)";
    /// - long compact forms with a symbol or a code (8): CLDR has no long compact currency pattern, and ICU4C writes the
    ///   short one ("$12K"); ICU4X writes the long words with the symbol ("$12 thousand").
    static let differsFromICU4X = 26

    /// Where icu4s keeps ICU4X's text and not ICU4C's (Verification/known-differences.md, Number formatting): ICU4C keeps
    /// the escudo's own pattern, with its space and empty symbol, inside the long-name pattern
    /// ("12,345$67\u{A0}\u{200B} escudos portugueses"), which looks like a bug of ICU4C.
    static let notICU4C: Set<String> = ["test_pt_pt_escudo name pt-PT PTE 12345.67"]

    static func expected(_ one: Case) -> String { notICU4C.contains(one.description) ? one.expected : one.icu4c }

    @Test(arguments: applicable) func icu4xCase(_ one: Case) {
        let formatter = full.currencyFormat.currencyFormatter(currencyCode: one.currency, width: Self.width(one.kind)!,
                                                              inLocaleIdentifier: one.locale)
        let text = formatter.format(DecimalNumber(one.value)!)
        #expect(text.unicodeScalars.elementsEqual(Self.expected(one).unicodeScalars), "\(one): \(text) (ICU4C: \(one.icu4c), ICU4X: \(one.expected))")
    }

    @Test(arguments: lowerLayer) func icu4xCaseOnTheLowerLayer(_ one: Case) throws {
        let formatter = try #require(numberFormatter(skeleton: Self.skeleton(one), locale: one.locale), "\(Self.skeleton(one))")
        let text = formatter.format(decimal: one.value) ?? "nil"
        #expect(text.unicodeScalars.elementsEqual(Self.expected(one).unicodeScalars),
                "\(one) [\(Self.skeleton(one))]: \(text) (ICU4C: \(one.icu4c), ICU4X: \(one.expected))")
    }

    /// The counts, so that a change of ICU4X's tests shows.
    @Test func counts() {
        #expect(Self.cases.count == 121)
        #expect(Self.applicable.count == 48)
        let differ = Self.cases.filter { !$0.icu4c.unicodeScalars.elementsEqual($0.expected.unicodeScalars) }
        #expect(differ.count == Self.differsFromICU4X, "\(differ.map(\.description))")
    }
}

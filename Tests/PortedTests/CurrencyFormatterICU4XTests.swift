// ICU4X's tests of its CurrencyFormatter (components/experimental/src/dimension/currency/format.rs), on icu4s's
// CurrencyFormatter: Tests/Golden/icu4x-currency-tests.json from Verification/icu4x_currency_cases.py. Ported on
// 2026-11-24, when CurrencyFormatter was found to write "€5" where ICU4C and ICU4X write "€5.00" (ICU4X's test_en_us
// has "$123.00" for 123): these tests would have found it.
//
// Not applicable (counted below, by what they need): ICU4X's `try_new_code` (the ISO code beside the number,
// "USD 12,345.67"), `try_new_no_currency` (the number with the currency's digits and no currency) and the accounting
// usage ("($12,345.67)"): icu4s's CurrencyFormatter has the symbol, the narrow symbol and the name. The lower layer
// (`NumberOptions`: `currencyWidth = .isoCode`, `.hidden`, sign display accounting) has them.

import Foundation
import Testing
import Core
import Numbers
import Currencies
import TestSupport

struct CurrencyFormatterICU4XTests {
    struct Case: Sendable, CustomStringConvertible {
        let test: String, kind: String, locale: String, currency: String, accounting: Bool, value: String, expected: String
        var description: String { "\(test) \(kind) \(locale) \(currency) \(value)" }
    }

    static let cases: [Case] = {
        let data = try! Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/icu4x-currency-tests.json"))
        return (try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]).map {
            Case(test: $0["test"] as! String, kind: $0["kind"] as! String, locale: $0["locale"] as! String,
                 currency: $0["currency"] as! String, accounting: $0["accounting"] as! Bool, value: $0["value"] as! String,
                 expected: $0["expected"] as! String)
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

    /// Where icu4s follows ICU4C, not ICU4X (the bar is ICU4C 80): the Portuguese escudo in pt-PT has the symbol U+200B
    /// in CLDR (the cifrão "$" is its decimal separator), and the locale's pattern has a no-break space before the
    /// symbol. ICU4X drops that space for an empty symbol (CLDR-19771); ICU4C writes it, as icu4s does (checked
    /// 2026-11-24 with Verification/oracle/icu_formatters.cpp: "12,345$67\u{A0}\u{200B}").
    static let icu4c: [String: String] = [
        "test_pt_pt_escudo symbol pt-PT PTE 12345.67": "12,345$67\u{A0}\u{200B}",
        "test_pt_pt_escudo symbol_narrow pt-PT PTE 12345.67": "12,345$67\u{A0}\u{200B}",
    ]

    @Test(arguments: applicable) func icu4xCase(_ one: Case) {
        let formatter = full.currencyFormat.currencyFormatter(currencyCode: one.currency, width: Self.width(one.kind)!,
                                                              inLocaleIdentifier: one.locale)
        let text = formatter.format(DecimalNumber(one.value)!)
        let expected = Self.icu4c[one.description] ?? one.expected
        #expect(text.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(one): \(text) (expected: \(expected))")
    }

    /// The cases that need what icu4s's CurrencyFormatter does not have, by name, so that a change of ICU4X's tests shows.
    @Test func notApplicable() {
        let left = Self.cases.filter { $0.accounting || Self.width($0.kind) == nil }
        #expect(Self.cases.count == 66)
        #expect(left.count == 20, "\(left.map(\.description))")
        #expect(Set(left.map { $0.accounting ? "accounting" : $0.kind }) == ["accounting", "code", "no_currency"])
        #expect(Self.icu4c.keys.allSatisfy { key in Self.applicable.contains { $0.description == key } })
    }
}

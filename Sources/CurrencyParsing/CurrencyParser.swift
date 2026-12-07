// The parser of CurrencyFormatter (overnight T21, decisions 219, 228): ICU4C's DecimalFormat::parseCurrency in strict
// mode, which reads the formatter's currency and every currency of the locale's data. A module of its own: an app that
// only formats amounts carries none of it.

import CData
import Core
import Currencies
import NumberParsing
import Numbers

/// Reads an amount of money as `CurrencyFormatter` writes it: "1.234,50 €" in German is 1234.5 and "EUR". Strict, as
/// `DecimalParser`; the currency may be the formatter's (its symbol or its ISO code) or any currency of the locale's
/// data, by its symbol, its ISO code or its name ("1.234,50 US-Dollar"), as ICU4C reads it.
public struct CurrencyParser: Sendable {
    package let rules: NumberParseRules

    @usableFromInline
    package init(_ formatter: CurrencyFormatter, code: String, tables: CurrencyFormat, locale: String) {
        rules = NumberParseRules(writer: formatter.writer, currency: CurrencyParser.names(code: code, symbol: nil, tables: tables, locale: locale))
    }

    /// The currencies that a parser of `code` reads in a locale: the currency by its symbol (`symbol`, or the
    /// locale's) and its code, and the currencies of the locale and its parents (ICU4C: the Currencies and
    /// CurrencyPlurals tables on the way). The currency table is read here (its keys: 1 + the 3 letters in base 26,
    /// then 0 the symbols, 1 the name, 2 the plural names, and the item; DataBuild/kind_currencies.py), so that an app
    /// that only formats amounts carries none of this.
    package static func names(code given: String, symbol: String?, tables: CurrencyFormat, locale: String) -> CurrencyParseNames {
        let code = given.uppercased()
        let table = TableReader(table: tables.currencies, locales: tables.locales, kind: 9, name: "currencies")
        let start = LocaleStart(table: table, kind: "currencies", identifier: locale).start
        func text(_ number: Int, _ set: Int, _ item: Int) -> String? {
            table.find(from: start, key: number << 16 | set << 8 | item).map { table.string($0.reference) }
        }
        var numbers = Set<Int>()
        var level = start
        while let at = level {
            if let entries = table.entries(at) {
                for entry in entries {
                    let key = table.key(entry)
                    if key >> 16 > 0 && (key >> 8) & 0xFF <= 2 { numbers.insert(key >> 16) }
                }
            }
            level = table.parent(at)
        }
        func letters(_ number: Int) -> String {
            String([(number - 1) / 676, (number - 1) / 26 % 26, (number - 1) % 26].map { Character(Unicode.Scalar(UInt8(65 + $0))) })
        }
        let currencies = numbers.sorted().map { number -> (code: String, symbol: String?, name: String?, plurals: [String]) in
            let symbol = text(number, 0, 0), displayName = text(number, 1, 0)
            // A currency with a symbol and no name has its code as its name, as ICU4C's data (root: "EUR").
            let name = displayName ?? (symbol != nil ? letters(number) : nil)
            let inTable = symbol != nil || displayName != nil
            return (letters(number), inTable ? symbol ?? letters(number) : nil, name, (0..<6).compactMap { text(number, 2, $0) })
        }
        let bytes = Array(code.utf8)
        let number = bytes.count == 3 && bytes.allSatisfy({ $0 >= 65 && $0 <= 90 })
            ? 1 + (Int(bytes[0]) - 65) * 676 + (Int(bytes[1]) - 65) * 26 + (Int(bytes[2]) - 65) : 0
        let own = symbol ?? (number > 0 ? text(number, 0, 0) : nil) ?? code
        return CurrencyParseNames(code: code, symbol: own, currencies: currencies)
    }

    /// The amount and the currency (its ISO code) of the whole text, or nil if the text is not an amount of the
    /// formatter's form.
    public func parse(_ text: String) -> (amount: DecimalNumber, currency: String)? {
        guard let (number, code) = rules.parseWholeCurrency(text) else { return nil }
        return (number, code)
    }
}

extension CurrencyParser {
    /// A parser of amounts in a currency by its 3 letters ("EUR"), in a locale known only at run time ("de-AT").
    @_alwaysEmitIntoClient
    public init(currency: String, locale: String) {
        self.init(CurrencyFormatter(currency: currency, locale: locale), code: currency, tables: CurrencyFormat.tables, locale: locale)
    }

    /// A parser of amounts in a currency by its 3 letters ("EUR"), in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(currency: String, locale: LocaleIdentifier) {
        self.init(CurrencyFormatter(currency: currency, locale: locale), code: currency, tables: CurrencyFormat.tables,
                  locale: String(cString: locale.identifier))
    }
}

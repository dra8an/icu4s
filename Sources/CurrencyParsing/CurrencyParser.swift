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
    package init(_ formatter: CurrencyFormatter, tables: CurrencyFormat, locale: String) {
        let own = formatter.currency
        rules = NumberParseRules(writer: formatter.writer,
                                 currency: CurrencyParser.names(code: own.code, symbol: own.symbol(.short), tables: tables, locale: locale))
    }

    /// The currencies that a parser of `code` reads in a locale: the currency by `symbol` and its code, and the
    /// currencies of the locale and its parents (ICU4C: the Currencies and CurrencyPlurals tables on the way).
    package static func names(code: String, symbol: String, tables: CurrencyFormat, locale: String) -> CurrencyParseNames {
        let table = TableReader(table: tables.currencies, locales: tables.locales, kind: 9, name: "currencies")
        let start = LocaleStart(table: table, kind: "currencies", identifier: locale).start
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
        let currencies = numbers.sorted().map { number -> (code: String, symbol: String?, name: String?, plurals: [String]) in
            let letters = [(number - 1) / 676, (number - 1) / 26 % 26, (number - 1) % 26].map { Character(Unicode.Scalar(UInt8(65 + $0))) }
            let data = CurrencyData(table: table, start: start, code: String(letters))
            let inTable = data.symbols[0] != nil || data.displayName != nil
            // A currency with a symbol and no name has its code as its name, as ICU4C's data (root: "EUR").
            let name = data.displayName ?? (data.symbols[0] != nil ? data.code : nil)
            return (data.code, inTable ? data.symbols[0] ?? data.code : nil, name, data.pluralNames.compactMap { $0 })
        }
        return CurrencyParseNames(code: code, symbol: symbol, currencies: currencies)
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
        self.init(CurrencyFormatter(currency: currency, locale: locale), tables: CurrencyFormat.tables, locale: locale)
    }

    /// A parser of amounts in a currency by its 3 letters ("EUR"), in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(currency: String, locale: LocaleIdentifier) {
        self.init(CurrencyFormatter(currency: currency, locale: locale), tables: CurrencyFormat.tables,
                  locale: String(cString: locale.identifier))
    }
}

// Amounts of money: the symbols, the names and the digits of a currency in a locale.
// The kind "currencies" (see DataBuild/kind_currencies.py). The rules are those of ICU4C
// (common/ucurr.cpp, i18n/number_currencysymbols.cpp, i18n/number_longnames.cpp).

import CData
import ICU4S

extension CurrencyFormat: @unchecked @retroactive Sendable {}
extension CompactCurrencyFormat: @unchecked @retroactive Sendable {}

/// What a locale has for one currency.
struct CurrencyData: Sendable {
    /// The 3 letters of the currency.
    let code: String
    /// The symbol, the narrow symbol, the formal symbol, the variant symbol. nil where the locale has none.
    let symbols: [String?]
    let displayName: String?
    /// The name with a number, for each plural form.
    let pluralNames: [String?]
    /// The pattern that joins a number and a name, for each plural form.
    let unitPatterns: [String?]
    let ownPattern: String?
    let ownDecimal: String?
    let ownGroup: String?
    /// The digits after the decimal point, and what the last digit is rounded to (0 or 1: no such rule); then the same for cash.
    let digits: [Int]

    /// The number of a currency in a key: 1 + its 3 letters as a number in base 26. 0 for a text that is not 3 letters.
    static func number(_ code: String) -> Int {
        let bytes = Array(code.utf8)
        guard bytes.count == 3, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) else { return 0 }
        return 1 + (Int(bytes[0]) - 65) * 676 + (Int(bytes[1]) - 65) * 26 + (Int(bytes[2]) - 65)
    }

    init(table: TableReader, start: Int?, code given: String) {
        code = given.uppercased()
        let number = CurrencyData.number(code)
        func text(_ currency: Int, _ set: Int, _ item: Int = 0) -> String? {
            table.find(from: start, key: currency << 16 | set << 8 | item).map { table.string($0.reference) }
        }
        let known = number != 0
        symbols = (0..<4).map { known ? text(number, 0, $0) : nil }
        displayName = known ? text(number, 1) : nil
        pluralNames = (0..<6).map { known ? text(number, 2, $0) : nil }
        unitPatterns = (0..<6).map { text(0, 4, $0) }
        // An empty text: a locale on the way says "nothing of its own".
        func own(_ item: Int) -> String? { known ? text(number, 3, item).flatMap { $0.isEmpty ? nil : $0 } : nil }
        ownPattern = own(0)
        ownDecimal = own(1)
        ownGroup = own(2)
        let parts = ((known ? text(number, 5) : nil) ?? text(0, 5) ?? "2,0,2,0").split(separator: ",").map { Int($0) ?? 0 }
        digits = parts.count == 4 ? parts : [2, 0, 2, 0]
    }

    /// The text for the currency sign of a pattern. A locale with no symbol of a kind has the plain symbol; with none, the 3 letters.
    func symbol(_ width: NumberOptions.CurrencyWidth) -> String {
        switch width {
        case .narrow: return symbols[1] ?? symbols[0] ?? code
        case .formal: return symbols[2] ?? symbols[0] ?? code
        case .variant: return symbols[3] ?? symbols[0] ?? code
        case .isoCode: return code
        case .short, .fullName, .hidden: return symbols[0] ?? code
        }
    }

    /// The name for a plural form: of the form, or else of "other", or else the name with no number, or else the 3 letters.
    func name(_ category: PluralCategory) -> String {
        pluralNames[PluralCategory.allCases.firstIndex(of: category) ?? 5] ?? pluralNames[5] ?? displayName ?? code
    }

    func unitPattern(_ category: PluralCategory) -> String? {
        unitPatterns[PluralCategory.allCases.firstIndex(of: category) ?? 5] ?? unitPatterns[5]
    }

    /// The precision of the currency: its digits, or an increment (the Swiss franc in cash: 0.05).
    func precision(cash: Bool) -> NumberPrecision {
        let places = digits[cash ? 2 : 0], rounding = digits[cash ? 3 : 1]
        guard rounding >= 2 else { return .fraction(min: places, max: places) }
        // As ICU4C: the increment as a number, 5 / 100 = 0.05, and then its digits. (So 50 / 100 is 0.5, with one digit.)
        var value = Double(rounding)
        for _ in 0..<places { value /= 10 }
        let quantity = DecimalQuantity(value)
        var mantissa: UInt64 = 0
        let lowest = quantity.magnitude - quantity.precision + 1
        for power in stride(from: quantity.magnitude, through: lowest, by: -1) { mantissa = mantissa * 10 + UInt64(quantity.digit(power)) }
        return .increment(mantissa, magnitude: lowest, minFraction: max(0, -lowest))
    }
}

extension CurrencyFormat {
    // A currency is a value that the code names (`.eur`): the tool sees it and ships the names of this currency.
    // The functions with `currencyCode:` take the 3 letters at run time; then the configuration of the app lists
    // the currencies to ship.

    /// A formatter of amounts in a currency that the code names, in a locale that the code names.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency that the code names, in a locale that is known only at run time.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, identifier)
    }

    /// A formatter of amounts in a currency that is known only at run time ("EUR").
    /// `currencyCode`: nil when the settings already have a currency.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(currencyCode, options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency and a locale that are known only at run time.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(currencyCode, options, identifier)
    }

    func resolve(_ currency: String?, _ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if let currency { options.unit = .currency(currency) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"),
                                  currencies: TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies"))
    }
}

extension CurrencyFormat {
    /// The currency of a region: "EUR" for "DE". nil for a region that the data does not have.
    /// (An app with a list of locales has the regions of these locales.)
    public func currencyCode(ofRegion region: String) -> String? {
        let bytes = Array(region.uppercased().utf8)
        guard bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) else { return nil }
        let number = (Int(bytes[0]) - 65) * 26 + (Int(bytes[1]) - 65)
        let table = TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies")
        return table.find(from: LocaleStart(table: table, kind: "currencies", identifier: "und").start, key: (6 + (number >> 8)) << 8 | number & 255)
            .map { table.string($0.reference) }
    }

    /// The currency of a locale, as ICU4C's ucurr_forLocale: the keyword currency ("en_US@currency=EUR",
    /// "en-US-u-cu-eur") when it is 3 letters; else the currency of the region of the keyword rg; else of the region of
    /// the locale: "USD" for "en-US". nil for a locale with no region ("en"), as in ICU4C.
    /// To format amounts in it: `formatter(currencyCode:inLocaleIdentifier:)`.
    public func localCurrencyCode(inLocaleIdentifier identifier: String) -> String? {
        let keywords = LocaleKeywords(identifier)
        if let code = keywords["cu"], code.utf8.count == 3, code.utf8.allSatisfy({ ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 }) {
            return code.uppercased()
        }
        // The keyword rg: a subdivision that starts with the region ("gbzzzz"), as ICU4C's GetRegionFromKey.
        if let rg = keywords["rg"], (3...6).contains(rg.utf8.count), rg.utf8.prefix(2).allSatisfy({ ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 }),
           let code = currencyCode(ofRegion: String(rg.prefix(2))) {
            return code
        }
        // The region: a part of 2 letters after the language.
        let parts = keywords.base.split(whereSeparator: { $0 == "-" || $0 == "_" }).dropFirst()
        guard let region = parts.first(where: { $0.utf8.count == 2 && $0.utf8.allSatisfy { ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 } }) else { return nil }
        return currencyCode(ofRegion: String(region))
    }

    /// The name of a currency in a locale: "US Dollar" for "USD" (in any case of letters). nil for a currency that
    /// has no name there.
    public func displayName(ofCurrencyCode code: String, inLocaleIdentifier locale: String) -> String? {
        let table = TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies")
        return CurrencyData(table: table, start: LocaleStart(table: table, kind: "currencies", identifier: locale).start, code: code).displayName
    }

    /// The symbols and the names of a currency in a locale: the symbol, the narrow, formal and variant symbols,
    /// the name, and the name with a number for each plural form (zero, one, two, few, many, other).
    /// For the comparison with ICU4C.
    package func texts(ofCurrency code: String, inLocaleIdentifier locale: String) -> [String] {
        let table = TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies")
        let data = CurrencyData(table: table, start: LocaleStart(table: table, kind: "currencies", identifier: locale).start, code: code)
        return [data.symbol(.short), data.symbol(.narrow), data.symbol(.formal), data.symbol(.variant), data.displayName ?? data.code]
            + PluralCategory.allCases.map(data.name)
    }
}

extension CompactCurrencyFormat {
    /// A formatter of amounts in compact notation ("$1.2K"), in a currency and a locale that the code names.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in compact notation, in a currency that the code names and a locale that is known only at run time.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, identifier)
    }

    /// A formatter of amounts in compact notation, in a currency that is known only at run time ("EUR").
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(currencyCode, options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in compact notation, in a currency and a locale that are known only at run time.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(currencyCode, options, identifier)
    }

    func resolve(_ currency: String?, _ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if let currency { options.unit = .currency(currency) }
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  compact: TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact"),
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"),
                                  currencies: TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies"))
    }
}

/// Writes an amount of money: "€1,234.50", "1.234,50 €", or with the name "1,234.50 euros". The number is written as it
/// is: the caller rounds it to the digits of the currency. ICU4X's CurrencyFormatter (short and narrow) and
/// LongCurrencyFormatter (long), decision 109.
public struct CurrencyFormatter: Sendable {
    public enum Width: Sendable, Hashable {
        /// The symbol of the locale: "$", "US$". The default.
        case short
        /// The shortest symbol: "$" for every dollar.
        case narrow
        /// The name, in the plural form of the number: "1.00 US dollars".
        case long
    }

    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter) { storage = NumberFormatterBox(base) }

    public func format(_ number: DecimalNumber) -> String { base.format(number) }
}

extension CurrencyFormat {
    /// A formatter of amounts in a currency that the code names (`.eur`).
    public func currencyFormatter(currency: CurrencyIdentifier, width: CurrencyFormatter.Width = .short, in locale: LocaleIdentifier) -> CurrencyFormatter {
        CurrencyFormatter(base: resolve(String(cString: currency.code), currencyOptions(width), String(cString: locale.identifier)))
    }

    public func currencyFormatter(currency: CurrencyIdentifier, width: CurrencyFormatter.Width = .short, inLocaleIdentifier identifier: String) -> CurrencyFormatter {
        CurrencyFormatter(base: resolve(String(cString: currency.code), currencyOptions(width), identifier))
    }

    /// A formatter of amounts in a currency that is known only at run time ("EUR").
    public func currencyFormatter(currencyCode: String, width: CurrencyFormatter.Width = .short, in locale: LocaleIdentifier) -> CurrencyFormatter {
        CurrencyFormatter(base: resolve(currencyCode, currencyOptions(width), String(cString: locale.identifier)))
    }

    public func currencyFormatter(currencyCode: String, width: CurrencyFormatter.Width = .short, inLocaleIdentifier identifier: String) -> CurrencyFormatter {
        CurrencyFormatter(base: resolve(currencyCode, currencyOptions(width), identifier))
    }

    func currencyOptions(_ width: CurrencyFormatter.Width) -> NumberOptions {
        var options = NumberOptions()
        options.precision = .unlimited
        options.currencyWidth = width == .short ? .short : width == .narrow ? .narrow : .fullName
        return options
    }
}

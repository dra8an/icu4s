// Amounts of money: the symbols, the names and the digits of a currency in a locale.
// The kind "currencies" (see DataBuild/kind_currencies.py). The rules are those of ICU4C
// (common/ucurr.cpp, i18n/number_currencysymbols.cpp, i18n/number_longnames.cpp).

import CData
import Core
import Plurals
import Numbers
import NumberingSystems

extension CurrencyFormat: @unchecked @retroactive Sendable {}

/// What a locale has for one currency (package: the currency parser reads the currencies of the data).
package struct CurrencyData: CurrencyFacts {
    /// The 3 letters of the currency.
    package let code: String
    /// The symbol, the narrow symbol, the formal symbol, the variant symbol. nil where the locale has none.
    package let symbols: [String?]
    package let displayName: String?
    /// The name with a number, for each plural form.
    package let pluralNames: [String?]
    /// The pattern that joins a number and a name, for each plural form.
    package let unitPatterns: [String?]
    package let ownPattern: String?
    package let ownDecimal: String?
    package let ownGroup: String?
    /// The digits after the decimal point, and what the last digit is rounded to (0 or 1: no such rule); then the same for cash.
    package let digits: [Int]

    /// The number of a currency in a key: 1 + its 3 letters as a number in base 26. 0 for a text that is not 3 letters.
    package static func number(_ code: String) -> Int {
        let bytes = Array(code.utf8)
        guard bytes.count == 3, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) else { return 0 }
        return 1 + (Int(bytes[0]) - 65) * 676 + (Int(bytes[1]) - 65) * 26 + (Int(bytes[2]) - 65)
    }

    package init(table: TableReader, start: Int?, code given: String) {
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
    package func symbol(_ width: CurrencyWidth) -> String {
        switch width {
        case .narrow: return symbols[1] ?? symbols[0] ?? code
        case .formal: return symbols[2] ?? symbols[0] ?? code
        case .variant: return symbols[3] ?? symbols[0] ?? code
        case .isoCode: return code
        case .short, .fullName, .hidden: return symbols[0] ?? code
        }
    }

    /// The name for a plural form: of the form, or else of "other", or else the name with no number, or else the 3 letters.
    package func name(_ category: PluralCategory) -> String {
        pluralNames[category.formIndex] ?? pluralNames[5] ?? displayName ?? code
    }

    /// The pattern of the name with a number for each plural form: the locale's pattern for a number and a name ("{0} {1}")
    /// with the name of the form.
    package var namePatterns: [String?] {
        PluralCategory.allCases.map { form in unitPattern(form).map { $0.replacing("{1}", with: name(form)) } }
    }

    package func unitPattern(_ category: PluralCategory) -> String? {
        unitPatterns[category.formIndex] ?? unitPatterns[5]
    }

    /// The precision of the currency: its digits, or an increment (the Swiss franc in cash: 0.05).
    package func precision(cash: Bool) -> NumberPrecision {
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

/// The facts of a currency in a locale for a formatter (its `currency` maker), by the code of the currency.
package func currencyFacts(_ table: TableReader, locale: String) -> (String) -> (any CurrencyFacts)? {
    { code in CurrencyData(table: table, start: LocaleStart(table: table, kind: "currencies", identifier: locale).start, code: code) }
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
        let parts = keywords.base.split(separator: "-").dropFirst()
        guard let region = parts.first(where: { $0.utf8.count == 2 && $0.utf8.allSatisfy { ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 } }) else { return nil }
        return currencyCode(ofRegion: String(region))
    }

    /// The name of a currency in a locale: "US Dollar" for "USD" (in any case of letters). A currency that the locale
    /// (or its parents, root included) has with a symbol and no name: its code in capital letters, as ICU4C's data has
    /// it ("EUR" in root). nil for a currency that the locale does not have at all.
    public func displayName(ofCurrencyCode code: String, inLocaleIdentifier locale: String) -> String? {
        let table = TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies")
        let currency = CurrencyData(table: table, start: LocaleStart(table: table, kind: "currencies", identifier: locale).start, code: code)
        return currency.displayName ?? (currency.symbols[0] != nil ? currency.code : nil)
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


// Decision 117.
// Decision 109.
/// Writes an amount of money: "€1,234.50", "1.234,50 €", or with the name "1,234.50 euros". The number is rounded to the
/// digits of the currency and padded with zeros (5 is "€5.00", ¥1500.4 is "¥1,500"), half to even, as ICU4C's
/// NumberFormatter and ICU4X's CurrencyFormatter (short and narrow) and LongCurrencyFormatter (long).
public struct CurrencyFormatter: Sendable {
    /// How the currency is written.
    public enum Width: Sendable, Hashable {
        /// The symbol of the locale: "$", "US$". The default.
        case short
        /// The shortest symbol: "$" for every dollar.
        case narrow
        /// The name, in the plural form of the number: "1.00 US dollars".
        case long
    }

    package let writer: NumberWriter
    package let currency: CurrencyData
    let width: Width
    let pluralRules: CompiledPluralRules?
    package let pluralRanges: String

    /// The text of an amount: "€1,234.50"; the number rounded to the currency's digits.
    public func format(_ number: DecimalNumber) -> String { writer.text(pieces(number.quantity, approximately: false)) }

    package func pieces(_ input: DecimalQuantity, approximately: Bool) -> NumberPieces {
        var value = input
        // The digits of the currency (CLDR's currencyData: 2 for EUR, 0 for JPY, 3 for BHD), rounded half to even and
        // padded with zeros, as ICU4C's NumberFormatter and ICU4X's CurrencyFormatter do: 5 is "€5.00", 1234.567
        // "€1,234.57" (found 2026-11-24: it wrote the number as it was, "€5").
        applyPrecision(currency.precision(cash: false), to: &value, mode: .halfEven, hideTrailingZerosIfWhole: false)
        value.minInteger = max(value.minInteger, 1)
        var pieces = writer.pieces(value, approximately: approximately)
        // The name of the currency, in the plural form of the number, with the locale's pattern for a number and a name.
        if width == .long {
            pieces.outer = currency.namePatterns
            let category = value.isNaN || value.isInfinite ? .other : pluralRules?.category(value.pluralOperands()) ?? .other
            pieces.outerCategory = category.formIndex
        }
        return pieces
    }

    package func assemble(_ pieces: NumberPieces) -> String { writer.assemble(pieces) }
}

extension CurrencyFormat {
    /// A formatter of amounts in a currency that the code names (`.eur`).
    @usableFromInline
    package func currencyFormatter(currency: CurrencyIdentifier, width: CurrencyFormatter.Width = .short, in locale: LocaleIdentifier) -> CurrencyFormatter {
        currencyFormatter(String(cString: currency.code), width, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency that the code names, in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func currencyFormatter(currency: CurrencyIdentifier, width: CurrencyFormatter.Width = .short, inLocaleIdentifier identifier: String) -> CurrencyFormatter {
        currencyFormatter(String(cString: currency.code), width, identifier)
    }

    /// A formatter of amounts in a currency that is known only at run time ("EUR").
    @usableFromInline
    package func currencyFormatter(currencyCode: String, width: CurrencyFormatter.Width = .short, in locale: LocaleIdentifier) -> CurrencyFormatter {
        currencyFormatter(currencyCode, width, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency known only at run time, in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func currencyFormatter(currencyCode: String, width: CurrencyFormatter.Width = .short, inLocaleIdentifier identifier: String) -> CurrencyFormatter {
        currencyFormatter(currencyCode, width, identifier)
    }

    func currencyFormatter(_ code: String, _ width: CurrencyFormatter.Width, _ locale: String) -> CurrencyFormatter {
        let table = TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies")
        let currency = CurrencyData(table: table, start: LocaleStart(table: table, kind: "currencies", identifier: locale).start, code: code)
        // The pattern of a currency, or with the name of the currency the pattern of a number (as the lower layer).
        var request = NumberWriterRequest()
        request.patternItem = width == .long ? 0 : 3
        request.currency = currency
        request.currencyWidth = width == .short ? .short : width == .narrow ? .narrow : .fullName
        let writer = NumberWriter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, request)
        let plurals = pluralRulesAndRanges(TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"), locale: locale)
        return CurrencyFormatter(writer: writer, currency: currency, width: width, pluralRules: plurals.rules, pluralRanges: plurals.ranges)
    }
}

extension CurrencyFormatter {
    /// A currency by its 3 letters ("EUR"), known at run time or not.
    @_alwaysEmitIntoClient
    public init(currency: String, width: Width = .short, locale: String) {
        self = CurrencyFormat.tables.currencyFormatter(currencyCode: currency, width: width, inLocaleIdentifier: locale)
    }

    /// A currency by its 3 letters ("EUR") in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(currency: String, width: Width = .short, locale: LocaleIdentifier) {
        self = CurrencyFormat.tables.currencyFormatter(currencyCode: currency, width: width, in: locale)
    }


    /// A currency that the code names (`.eur`): the data tool then ships exactly it.
    @_alwaysEmitIntoClient
    public init(currency: CurrencyIdentifier, width: Width = .short, locale: String) {
        self = CurrencyFormat.tables.currencyFormatter(currency: currency, width: width, inLocaleIdentifier: locale)
    }

    /// A currency and a locale that the code names (`.eur`, `.de`): the data tool ships exactly their data.
    @_alwaysEmitIntoClient
    public init(currency: CurrencyIdentifier, width: Width = .short, locale: LocaleIdentifier) {
        self = CurrencyFormat.tables.currencyFormatter(currency: currency, width: width, in: locale)
    }

}

extension CurrencyFormatter {
    /// Whether the data has all that the full data has for the locale and the currency; a currency that the data does
    /// not have is written with its code.
    package var isComplete: Bool { writer.isComplete }
}

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension CurrencyFormatter {
    /// The text of a whole number: 5 is "€5.00" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 1234.5 is "€1,234.50" in English.
    /// Use a ``DecimalNumber`` to choose the digits. Not a number and the infinities are written as ICU4C writes them
    /// ("NaN", "∞").
    @_alwaysEmitIntoClient
    public func format(_ value: Double) -> String {
        if let number = DecimalNumber(value) { return format(number) }
        return format(nonFinite: value)
    }

    /// The text of a Double that is not a number or infinite, as the formatter writes a number.
    @usableFromInline
    func format(nonFinite value: Double) -> String { format(DecimalNumber(quantity: DecimalQuantity(value))) }
}

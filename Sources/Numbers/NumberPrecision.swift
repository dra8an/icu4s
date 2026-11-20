// The precision, the grouping and the currency width that the formatters share, and what the formatters ask of the
// modules CompactNumbers and Currencies. The lower layer's settings (NumberOptions) are in the module NumberSkeletons.

import CData
import ICU4S

extension NumberFormat: @unchecked @retroactive Sendable {}

/// How many digits a number has after rounding. The names are those of ICU4C.
public enum NumberPrecision: Sendable, Equatable {
    /// No rounding: every digit of the number.
    case unlimited
    /// Digits after the decimal point: at least `min`, at most `max` (nil: no limit).
    case fraction(min: Int, max: Int?)
    /// Significant digits: at least `min`, at most `max` (nil: no limit).
    case significant(min: Int, max: Int?)
    /// Both limits. `relaxed`: the limit that keeps more digits wins. Otherwise the one that keeps fewer.
    /// `retainTrailingZeros`: the zeros that either limit asks for stay.
    case fractionAndSignificant(minFraction: Int, maxFraction: Int?, minSignificant: Int, maxSignificant: Int?, relaxed: Bool, retainTrailingZeros: Bool)
    /// A multiple of an increment: 5 at the magnitude -2 is 0.05. `minFraction`: digits after the decimal point.
    case increment(UInt64, magnitude: Int, minFraction: Int)
    /// The digits and the rounding of the currency: 2 digits for most, none for the yen. `cash`: as it is paid
    /// in cash (the Swiss franc to 0.05). Only for a formatter with a currency.
    case currency(cash: Bool)

    public static let integer = NumberPrecision.fraction(min: 0, max: 0)
}

/// Where a number has group separators. The names are those of ICU4C.
public enum NumberGrouping: Sendable {
    case off
    /// As the locale has it, but not in a number with only 4 digits before the decimal point (and 5 in some locales).
    case min2
    /// As the locale has it. The default.
    case auto
    /// Always, in the groups of the locale.
    case onAligned
    /// Always, in groups of 3.
    case thousands
}

/// How a currency is written. The names are those of ICU4C's unit width.
public enum CurrencyWidth: Sendable {
    /// The symbol of the locale for the currency: "$", "US$". The default.
    case short
    /// The shortest symbol: "$" for every dollar.
    case narrow
    /// The 3 letters: "USD".
    case isoCode
    /// The name: "3.00 US dollars".
    case fullName
    case formal
    case variant
    /// No symbol and no name: only the number, with the digits of the currency.
    case hidden
}

/// What the formatter needs of a currency in a locale: its symbols, names, digits (the module Currencies reads them).
package protocol CurrencyFacts: Sendable {
    var code: String { get }
    var ownPattern: String? { get }
    var ownDecimal: String? { get }
    var ownGroup: String? { get }
    /// The digits after the decimal point and the rounding of the last one; then the same for cash.
    var digits: [Int] { get }
    func symbol(_ width: CurrencyWidth) -> String
    func name(_ category: PluralCategory) -> String
    func unitPattern(_ category: PluralCategory) -> String?
    func precision(cash: Bool) -> NumberPrecision
    /// The patterns of the currency's name with a number, for each plural form (in the order of PluralCategory): "{0} euros".
    var namePatterns: [String?] { get }
}

/// Compact notation (the module CompactNumbers): CompactHandler of ICU4C.
package protocol CompactFacts: Sendable {
    /// Moves the number for its magnitude and rounds it with `round` (again when the rounding gives one digit more); the
    /// pattern for it (nil: none, the formatter's own), and whether that pattern has no place for the number.
    func apply(_ value: inout DecimalQuantity, round: (inout DecimalQuantity) -> Void, rules: CompiledPluralRules?) -> (pattern: NumberPattern?, omitsNumber: Bool)
}

// The settings of the lower layer's number formatter (NumberOptionsFormatter, in the module NumberSkeletons), and what
// the core asks of the modules CompactNumbers and Currencies. The settings are in the core: the relative dates and the
// units take them too.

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

/// The settings of a number formatter. The defaults are those of ICU4C's NumberFormatter.
public struct NumberOptions: Sendable {
    public enum Notation: Sendable, Equatable {
        case simple
        /// "1.234E3". `engineering`: the exponent is a multiple of 3.
        case scientific(engineering: Bool = false, minExponentDigits: Int = 1, exponentSign: SignDisplay = .auto)
        /// "1.2K", or with `long` "1.2 thousand". Only a formatter of `CompactNumberFormat` has the data for it.
        case compact(long: Bool = false)
    }

    public enum Unit: Sendable, Equatable {
        case none
        /// The percent sign of the locale. The number is not multiplied by 100: see `scale`.
        case percent
        case permille
        /// An amount of money, with the 3 letters of the currency ("EUR"). Only a formatter of `CurrencyFormat` has
        /// the data for it.
        case currency(String)
        /// A unit of measure, as CLDR names it: "meter", "kilometer-per-hour"; or with its category: "length-meter".
        /// Only a formatter of `UnitFormat`
        /// (the product Units) has the data for it.
        case measure(String)
    }

    /// With a unit of measure: the unit that it is divided by ("second" for meters per second).
    public var perUnit: String?
    /// With a unit of measure: what the number is for ("road", "person-height"). The number is converted to the unit
    /// that the region of the locale prefers for it. Only a formatter of `ConvertedUnitFormat` has the data for it.
    public var usage: String?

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

    public var notation = Notation.simple
    public var unit = Unit.none
    /// How the currency is written. (In a number skeleton this is the unit width; for a percentage, only the
    /// full name differs, and the library does not have it yet.)
    public var currencyWidth = CurrencyWidth.short
    /// nil: at most 6 digits after the decimal point. In compact notation: a whole number, but at least 2 digits ("1.2K", "12K").
    /// For a currency: the digits of the currency.
    public var precision: NumberPrecision?
    /// True: no decimal point and no zeros after it when the rounded number is whole.
    public var hideTrailingZerosIfWhole = false
    public var roundingMode = RoundingMode.halfEven
    /// nil: `auto`. In compact notation: `min2`.
    public var grouping: NumberGrouping?
    /// With `grouping` nil: the groups of the locale's pattern and at least 1 digit before a group separator, as a
    /// DecimalFormat of ICU4C groups (MeasureFormat formats with one); no groups when the pattern has none.
    package var groupingAsDecimalFormat = false
    /// The formatter loads the plural rules of the locale (for a caller that chooses a text by the plural form of the
    /// number, as relative dates do), also with no unit, currency or compact notation.
    package var selectsPluralForms = false
    /// The digits before the decimal point: at least this many (with zeros), and at most this many (nil: no limit).
    public var minIntegerDigits = 1
    public var maxIntegerDigits: Int?
    public var sign = SignDisplay.auto
    /// True: a decimal point also after a whole number.
    public var decimalSeparatorAlways = false
    /// The number is multiplied by 10 to this power before it is formatted (2 for a percentage of a fraction).
    public var scalePowerOfTen = 0
    /// The number is also multiplied by this factor, a number in decimal notation ("0.5", "1024"). nil: no factor.
    public var scaleFactor: String?
    /// The numbering system, for example "arab". nil: the default system of the locale.
    public var numberingSystem: String?

    // What a pattern sets, beside the settings above (the module NumberSkeletons reads patterns: NumberStyle.swift).
    /// What the module NumberSkeletons keeps for a formatter that is made from a pattern: the properties of ICU4C's
    /// DecimalFormat. They become settings when the formatter is made (the digits of a currency are known only then),
    /// by `resolver`. The core does not read them.
    package var formatState: (any Sendable)?
    /// Turns `formatState` or `patternStyle` into settings, when the formatter is made (set by NumberSkeletons).
    package var resolver: (@Sendable (inout NumberOptions, NumberOptionsContext) -> Void)?
    /// The pattern of a formatter that is made from a pattern or a style: its affixes take the place of the locale's.
    package var affixPattern: NumberPattern?
    /// A style of the locale: the item of its pattern in the data (0 decimal, 1 percent, 2 scientific, 3 currency, 4 accounting).
    package var patternStyle: Int?
    /// The group sizes of a pattern (-1: none), and the least number of digits before the first separator
    /// (-2: that of the locale; -3: that of the locale, but at least 2). nil: those of the locale.
    package var patternGrouping: (primary: Int, secondary: Int, minimum: Int)?
    /// Padding to a width: the text of one character, and where (0 before the prefix, 1 after it, 2 before the suffix, 3 after it).
    package var padding: (width: Int, text: String, position: Int)?
    /// Scientific notation of a pattern: the digits before the decimal point ("##0.0E0": 3), and whether the
    /// pattern asks for all of them ("00.0E0").
    package var scientificInterval: Int?
    package var requireMinInteger = false

    public init() {}
}

/// What a resolver of NumberOptions (a DecimalFormat pattern or a style of the locale, from the module NumberSkeletons)
/// reads when the formatter is made.
package struct NumberOptionsContext {
    /// A pattern of the locale and its numbering system: 0 decimal, 1 percent, 2 scientific, 3 currency, 4 accounting
    /// (3 and 4: the currency's own pattern when it has one).
    package let localePattern: (Int) -> String?
    /// The digits of the currency after the decimal point, for cash or not (2 without a currency).
    package let currencyDigits: (Bool) -> Int
    /// The settings have a currency.
    package let hasCurrency: Bool

    package init(localePattern: @escaping (Int) -> String?, currencyDigits: @escaping (Bool) -> Int, hasCurrency: Bool) {
        (self.localePattern, self.currencyDigits, self.hasCurrency) = (localePattern, currencyDigits, hasCurrency)
    }
}

/// What the formatter needs of a currency in a locale: its symbols, names, digits (the module Currencies reads them).
package protocol CurrencyFacts: Sendable {
    var code: String { get }
    var ownPattern: String? { get }
    var ownDecimal: String? { get }
    var ownGroup: String? { get }
    /// The digits after the decimal point and the rounding of the last one; then the same for cash.
    var digits: [Int] { get }
    func symbol(_ width: NumberOptions.CurrencyWidth) -> String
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

/// A formatter of numbers in one locale.
extension NumberOptions {
    /// Is the unit written with the unit patterns of the locale? A unit of measure; and a percentage or a per mille
    /// with its name or in compact notation (as in ICU4C).
    package var isUnitOfMeasure: Bool {
        switch unit {
        case .measure: return true
        case .percent, .permille:
            if case .compact = notation { return true }
            return currencyWidth == .fullName
        case .none, .currency: return false
        }
    }
}

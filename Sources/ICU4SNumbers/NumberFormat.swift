// Number formatting: a number as text in a locale, with the patterns, the symbols and the digits of
// the kind "numbers". The steps are those of the number formatter of ICU4C (i18n/number_formatimpl.cpp,
// number_rounding.cpp, number_grouping.cpp, number_scientific.cpp), so that the text is the same.

import CICU4SData
import ICU4S

extension ICUNumberFormat: @unchecked @retroactive Sendable {}

/// How many digits a number has after rounding. The names are those of ICU4C.
public enum ICUNumberPrecision: Sendable, Equatable {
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

    public static let integer = ICUNumberPrecision.fraction(min: 0, max: 0)
}

/// Where a number has group separators. The names are those of ICU4C.
public enum ICUNumberGrouping: Sendable {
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
public struct ICUNumberOptions: Sendable {
    public enum Notation: Sendable, Equatable {
        case simple
        /// "1.234E3". `engineering`: the exponent is a multiple of 3.
        case scientific(engineering: Bool = false, minExponentDigits: Int = 1, exponentSign: ICUSignDisplay = .auto)
        /// "1.2K", or with `long` "1.2 thousand". Only a formatter of `ICUCompactNumberFormat` has the data for it.
        case compact(long: Bool = false)
    }

    public enum Unit: Sendable, Equatable {
        case none
        /// The percent sign of the locale. The number is not multiplied by 100: see `scale`.
        case percent
        case permille
        /// An amount of money, with the 3 letters of the currency ("EUR"). Only a formatter of `ICUCurrencyFormat` has
        /// the data for it.
        case currency(String)
        /// A unit of measure, as CLDR names it: "meter", "kilometer-per-hour"; or with its category: "length-meter".
        /// Only a formatter of `ICUUnitFormat`
        /// (the product ICU4SUnits) has the data for it.
        case measure(String)
    }

    /// With a unit of measure: the unit that it is divided by ("second" for meters per second).
    public var perUnit: String?
    /// With a unit of measure: what the number is for ("road", "person-height"). The number is converted to the unit
    /// that the region of the locale prefers for it. Only a formatter of `ICUConvertedUnitFormat` has the data for it.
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
    public var precision: ICUNumberPrecision?
    /// True: no decimal point and no zeros after it when the rounded number is whole.
    public var hideTrailingZerosIfWhole = false
    public var roundingMode = ICURoundingMode.halfEven
    /// nil: `auto`. In compact notation: `min2`.
    public var grouping: ICUNumberGrouping?
    /// With `grouping` nil: the groups of the locale's pattern and at least 1 digit before a group separator, as a
    /// DecimalFormat of ICU4C groups (MeasureFormat formats with one); no groups when the pattern has none.
    package var groupingAsDecimalFormat = false
    /// The formatter loads the plural rules of the locale (for a caller that chooses a text by the plural form of the
    /// number, as relative dates do), also with no unit, currency or compact notation.
    package var selectsPluralForms = false
    /// The digits before the decimal point: at least this many (with zeros), and at most this many (nil: no limit).
    public var minIntegerDigits = 1
    public var maxIntegerDigits: Int?
    public var sign = ICUSignDisplay.auto
    /// True: a decimal point also after a whole number.
    public var decimalSeparatorAlways = false
    /// The number is multiplied by 10 to this power before it is formatted (2 for a percentage of a fraction).
    public var scalePowerOfTen = 0
    /// The number is also multiplied by this factor, a number in decimal notation ("0.5", "1024"). nil: no factor.
    public var scaleFactor: String?
    /// The numbering system, for example "arab". nil: the default system of the locale.
    public var numberingSystem: String?

    // What a pattern sets, beside the settings above (see NumberStyle.swift).
    /// The properties of a formatter that is made from a pattern, as those of ICU4C's DecimalFormat. They become
    /// settings when the formatter is made: the digits of a currency are known only then.
    var decimalFormat: DecimalFormatProperties?
    /// The pattern of a formatter that is made from a pattern or a style: its affixes take the place of the locale's.
    var affixPattern: NumberPattern?
    /// A style of the locale: the item of its pattern in the data (0 decimal, 1 percent, 2 scientific, 3 currency, 4 accounting).
    var patternStyle: Int?
    /// The group sizes of a pattern (-1: none), and the least number of digits before the first separator
    /// (-2: that of the locale; -3: that of the locale, but at least 2). nil: those of the locale.
    var patternGrouping: (primary: Int, secondary: Int, minimum: Int)?
    /// Padding to a width: the text of one character, and where (0 before the prefix, 1 after it, 2 before the suffix, 3 after it).
    var padding: (width: Int, text: String, position: Int)?
    /// Scientific notation of a pattern: the digits before the decimal point ("##0.0E0": 3), and whether the
    /// pattern asks for all of them ("00.0E0").
    var scientificInterval: Int?
    var requireMinInteger = false

    public init() {}
}

/// A formatter of numbers in one locale.
extension ICUNumberOptions {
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

public struct ICUNumberFormatter: Sendable {
    public let options: ICUNumberOptions
    /// The locale that the caller asked for, in canonical form.
    public let requestedLocale: String
    /// True when the data has all that the full data has for the locale.
    public let isComplete: Bool
    /// The numbering system of the digits, for example "latn".
    public let numberingSystem: String

    let digits: [String]
    let symbols: [String]           // by the item numbers of the table (see DataBuild/tables.py)
    let affixSymbols: NumberAffixSymbols
    let pattern: NumberPattern
    let groupingPrimary: Int
    let groupingSecondary: Int
    let minGrouping: Int
    /// For compact notation: the patterns, and the plural rules that choose among them.
    let compact: CompactData?
    let pluralRules: PluralRuleSet?
    /// For an amount of money: the symbols, the names and the digits of the currency.
    let currency: CurrencyData?
    /// What the formatter cannot do, because its data does not have it: "compact notation" for a formatter
    /// that is not from `ICUCompactNumberFormat`. Such a formatter writes the number in simple notation.
    public package(set) var missing: [String]
    /// For a unit of measure: the pattern for each plural form ("{0} meters"), from the product ICU4SUnits.
    package var unitPatterns: [String?]?
    /// For a unit that is converted before it is written (a mixed unit, the unit of a region for a usage), from the
    /// product ICU4SUnits: it takes the number, and gives the number to write, the pattern of the unit or units
    /// around it ("5 ft, {0} in"), and a precision when the unit has one of its own.
    package var unitConversion: (@Sendable (Double, ICUNumberFormatter) -> (value: Double, pattern: String?, precision: ICUNumberPrecision?))?
    /// The pattern around the number, and the precision, that a conversion gave for one number.
    var convertedPattern: String?
    var convertedPrecision: ICUNumberPrecision?
    /// For a range of numbers: the pattern of the locale ("{0}–{1}"), and its plural ranges (3 digits for each pair of
    /// plural forms: start, end, result; see DataBuild/kind_plurals.py).
    let rangePattern: String
    var pluralRanges = ""

    package init(numbers: NumbersTable, locale: String, options given: ICUNumberOptions, compact compactTable: TableReader? = nil, plurals: TableReader? = nil,
                 currencies: TableReader? = nil) {
        var options = given
        var currency: CurrencyData?
        if case .currency(let code) = options.unit, let currencies {
            currency = CurrencyData(table: currencies, start: LocaleStart(table: currencies, kind: "currencies", identifier: locale).start, code: code)
        }
        self.currency = currency
        let place = LocaleStart(table: numbers.table, kind: "numbers", identifier: locale)
        requestedLocale = place.requested
        isComplete = place.isComplete
        let system = options.numberingSystem ?? numbers.system(keyword: LocaleKeywords(locale)["nu"], from: place.start)
        let found = numbers.digits(of: system, from: place.start)
        numberingSystem = found.digits == nil && system != "latn" ? "latn" : system     // a system with no digits: those of ASCII
        // A style of the locale: its pattern gives the settings (the digits, the groups, the notation).
        if let item = options.patternStyle {
            let text = (item >= 3 ? currency?.ownPattern : nil) ?? numbers.pattern(item, system: numberingSystem, from: place.start)
            if let pattern = text.flatMap(NumberPattern.init) {
                // The pattern of a currency style says nothing about the digits: the currency does.
                var properties = DecimalFormatProperties()
                properties.apply(pattern, ignoreRounding: item >= 3 ? .always : .ifCurrency)
                options.decimalFormat = properties
            }
        }
        if let properties = options.decimalFormat {
            var hasCurrency = false
            if case .currency = options.unit { hasCurrency = true }
            options.resolve(properties, hasCurrency: hasCurrency) { cash in currency.map { $0.digits[cash ? 2 : 0] } ?? 2 }
        }
        self.options = options
        digits = found.digits ?? (0...9).map(String.init)
        let defaults = [".", ",", ";", "%", "+", "-", "~", "E", "\u{D7}", "\u{2030}", "\u{221E}", "NaN", ":", ".", ","]
        var symbols = defaults
        for item in 0..<defaults.count {
            if let text = numbers.symbol(item, system: numberingSystem, from: place.start) { symbols[item] = text }
        }
        // The decimal and group separators for currencies are those for numbers when the locale has none.
        for (item, other) in [(13, 0), (14, 1)] where numbers.symbol(item, system: numberingSystem, from: place.start) == nil {
            symbols[item] = symbols[other]
        }
        // A few currencies have separators of their own in a locale.
        if let currency {
            if let decimal = currency.ownDecimal { symbols[13] = decimal }
            if let group = currency.ownGroup { symbols[14] = group }
        }
        self.symbols = symbols
        var affixSymbols = NumberAffixSymbols(minus: symbols[5], plus: symbols[4], percent: symbols[3], perMille: symbols[9], approximately: symbols[6])
        if let currency {
            affixSymbols.currency = [currency.symbol(options.currencyWidth), currency.code, currency.name(.other), "\u{FFFD}", currency.symbol(.narrow)]
        }
        self.affixSymbols = affixSymbols
        // The pattern gives the places of the signs and the sizes of the groups: the pattern of the currency itself, or
        // the pattern for the kind of number. A currency with its name has the pattern of a plain number
        // (but a pattern of the currency itself also then, as in ICU4C).
        var item = 0
        switch options.unit {
        case .none, .measure: item = 0
        // A percentage with its name, or in compact notation, is a unit of measure (as in ICU4C).
        case .percent, .permille: item = options.isUnitOfMeasure ? 0 : 1
        case .currency: item = currency == nil || options.currencyWidth == .fullName ? 0 : options.sign.isAccounting ? 4 : 3
        }
        let text = currency?.ownPattern ?? numbers.pattern(item, system: numberingSystem, from: place.start)
            ?? (item == 0 ? "#,##0.###" : item == 1 ? "#,##0%" : "\u{A4}\u{A0}#,##0.00")
        pattern = options.affixPattern ?? NumberPattern(text) ?? NumberPattern("#,##0.###")!
        // Grouper::setLocaleData of ICU4C.
        let localeMinimum = Int(numbers.minimumGrouping(from: place.start) ?? "1") ?? 1
        var primary = pattern.positive.grouping.primary, secondary = pattern.positive.grouping.secondary
        if secondary == -1 { primary = options.grouping == .onAligned ? 3 : -1 }
        if pattern.positive.grouping.tertiary == -1 { secondary = primary }
        var isCompact = false
        if case .compact = options.notation { isCompact = true }
        if let sizes = options.patternGrouping, options.grouping == nil {
            // The groups of a pattern. The locale's rule for numbers with 4 digits does not count, if it is not asked for.
            let minimum = sizes.minimum == -2 ? localeMinimum : sizes.minimum == -3 ? max(2, localeMinimum) : max(1, sizes.minimum)
            (groupingPrimary, groupingSecondary, minGrouping) = (sizes.primary, sizes.secondary, minimum)
        } else if options.groupingAsDecimalFormat && options.grouping == nil {
            (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, 1)
        } else {
        switch options.grouping ?? (isCompact ? .min2 : .auto) {
        case .off: (groupingPrimary, groupingSecondary, minGrouping) = (-1, -1, 1)
        case .auto: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, localeMinimum)
        case .min2: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, max(2, localeMinimum))
        case .onAligned: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, 1)
        case .thousands: (groupingPrimary, groupingSecondary, minGrouping) = (3, 3, 1)
        }
        }
        // Compact notation.
        var compact: CompactData?, pluralRules: PluralRuleSet?
        if case .compact(let long) = options.notation, let compactTable {
            let start = LocaleStart(table: compactTable, kind: "numbers/compact", identifier: locale).start
            // An amount of money has compact patterns of its own ("$0K"), but not with the name of the currency.
            compact = CompactData(table: compactTable, start: start, system: numberingSystem, long: long,
                                  currency: currency != nil && options.currencyWidth != .fullName)
        }
        if let plurals, compact != nil || currency != nil || options.isUnitOfMeasure || options.selectsPluralForms {
            let start = LocaleStart(table: plurals, kind: "plurals", identifier: locale).start
            let text = plurals.find(from: start, key: 0).map { plurals.string($0.reference) }
            pluralRules = PluralRuleSet(text ?? "")
            pluralRanges = plurals.find(from: start, key: 2).map { plurals.string($0.reference) } ?? ""
        }
        // The pattern of a range: of the numbering system, else of latn (NumberRangeDataSink of ICU4C).
        rangePattern = [numberingSystem, "latn"].lazy.compactMap { system in
            numberingSystemCodes[system].flatMap { numbers.table.find(from: place.start, key: $0 << 24 | 5 << 16).map { numbers.table.string($0.reference) } }
        }.first ?? "{0}\u{2013}{1}"
        self.compact = compact
        self.pluralRules = pluralRules
        var missing: [String] = []
        if isCompact && compact == nil { missing.append("compact notation") }
        // A unit of measure: the product ICU4SUnits gives the patterns, and takes this away.
        if options.isUnitOfMeasure { missing.append("units") }
        if case .currency = options.unit, currency == nil { missing.append("currencies") }
        self.missing = missing
    }

    public func format(_ value: Double) -> String { format(DecimalQuantity(value)) }
    public func format(_ value: Int) -> String { format(DecimalQuantity(value)) }

    /// A number in decimal notation, with every digit of it: "1234567890.0123456789". nil when the text is not a number.
    public func format(decimal text: String) -> String? { DecimalQuantity(decimal: text).map(format) }

    // ------------------------------------------------------------ rounding

    /// RoundingImpl::apply of ICU4C.
    func round(_ value: inout DecimalQuantity) {
        if value.isNaN || value.isInfinite { return }
        let mode = options.roundingMode
        let noLimit = Int.min
        func fractionMagnitude(_ max: Int?) -> Int { max.map { -$0 } ?? noLimit }
        func significantMagnitude(_ max: Int?) -> Int { max.map { (value.isZeroish ? 0 : value.magnitude) - $0 + 1 } ?? noLimit }
        func displayFraction(_ min: Int) -> Int { min == 0 ? Int.max : -min }
        func displaySignificant(_ min: Int) -> Int { (value.isZeroish ? 0 : value.magnitude) - min + 1 }
        var minFraction = 0
        var precision = convertedPrecision ?? options.precision ?? .fraction(min: 0, max: 6)
        if options.precision == nil && convertedPrecision == nil {
            if compact != nil {
                precision = .fractionAndSignificant(minFraction: 0, maxFraction: 0, minSignificant: 1, maxSignificant: 2, relaxed: true, retainTrailingZeros: true)
            } else if currency != nil {
                precision = .currency(cash: false)
            }
        }
        if case .currency(let cash) = precision { precision = currency?.precision(cash: cash) ?? .fraction(min: 2, max: 2) }
        switch precision {
        case .unlimited:
            break
        case .fraction(let min, let max):
            value.round(toMagnitude: fractionMagnitude(max), mode)
            minFraction = Swift.max(0, -displayFraction(min))
        case .significant(let min, let max):
            value.round(toMagnitude: significantMagnitude(max), mode)
            minFraction = Swift.max(0, -displaySignificant(min))
            if value.isZeroish && min > 0 { value.minInteger = Swift.max(value.minInteger, 1) }
        case .fractionAndSignificant(let minFrac, let maxFrac, let minSig, let maxSig, let relaxed, let retain):
            let byFraction = fractionMagnitude(maxFrac)
            var bySignificant = significantMagnitude(maxSig)
            let magnitude = relaxed ? Swift.min(byFraction, bySignificant) : Swift.max(byFraction, bySignificant)
            if !value.isZeroish {
                let upper = value.magnitude
                value.round(toMagnitude: magnitude, mode)
                if !value.isZeroish && value.magnitude != upper && byFraction == bySignificant { bySignificant += 1 }
            }
            let displayByFraction = displayFraction(minFrac), displayBySignificant = displaySignificant(minSig)
            let display: Int
            if retain {
                display = Swift.min(displayByFraction, displayBySignificant)
            } else if relaxed {
                display = bySignificant <= byFraction ? displayBySignificant : displayByFraction
            } else {
                display = bySignificant <= byFraction ? displayByFraction : displayBySignificant
            }
            minFraction = Swift.max(0, -display)
        case .currency:
            break
        case .increment(let increment, let magnitude, let min):
            if increment == 1 {
                value.round(toMagnitude: magnitude, mode)
            } else if increment == 5 {
                value.round(toMagnitude: magnitude, mode, nickel: true)
            } else {
                value.round(toIncrement: increment, magnitude: magnitude, mode)
            }
            minFraction = min
        }
        // With "hide trailing zeros if whole", the zeros stay only when the number has a fraction.
        if !options.hideTrailingZerosIfWhole || value.lowerDisplayMagnitudeOfDigits < 0 { value.minFraction = minFraction }
    }

    // ------------------------------------------------------------ the text

    /// A number as the formatter rounds it, for a conversion that needs it before the number is written.
    package func rounded(_ value: Double, precision: ICUNumberPrecision?) -> Double {
        var copy = self
        copy.convertedPrecision = precision
        var quantity = DecimalQuantity(value)
        copy.round(&quantity)
        return quantity.doubleValue
    }

    /// The plural form of a number as the formatter rounds it; "other" for a number that is not finite.
    package func pluralCategory(ofRounded value: Double, precision: ICUNumberPrecision?) -> ICUPluralCategory {
        if value.isNaN || value.isInfinite { return .other }
        var copy = self
        copy.convertedPrecision = precision
        var quantity = DecimalQuantity(value)
        copy.round(&quantity)
        return pluralRules?.category(quantity.pluralOperands()) ?? .other
    }

    /// The plural form of a whole number.
    package func pluralCategory(of value: Int) -> ICUPluralCategory {
        pluralRules?.category(DecimalQuantity(value).pluralOperands()) ?? .other
    }

    func format(_ input: DecimalQuantity) -> String {
        if let unitConversion {
            let converted = unitConversion(input.doubleValue, self)
            var plain = self
            plain.unitConversion = nil
            plain.unitPatterns = nil
            plain.convertedPattern = converted.pattern
            plain.convertedPrecision = converted.precision
            return plain.format(DecimalQuantity(converted.value))
        }
        return assemble(pieces(input))
    }

    /// The pieces of one formatted number, as ICU4C's NumberFormatterImpl has them before it joins them: the digits, the
    /// exponent (the inner modifier), the prefix and the suffix of the pattern (the middle one), the pattern of a unit or
    /// a currency name (the outer one). `approximately`: with the approximately sign ("~5").
    func pieces(_ input: DecimalQuantity, approximately: Bool = false) -> NumberPieces {
        if let unitConversion {
            let converted = unitConversion(input.doubleValue, self)
            var plain = self
            plain.unitConversion = nil
            plain.unitPatterns = nil
            plain.convertedPattern = converted.pattern
            plain.convertedPrecision = converted.precision
            return plain.pieces(DecimalQuantity(converted.value), approximately: approximately)
        }
        var value = input
        if !value.isNaN && !value.isInfinite {
            value.adjustMagnitude(options.scalePowerOfTen)
            if let factor = options.scaleFactor.flatMap(DecimalQuantity.init(decimal:)) { value.multiply(by: factor) }
        }
        var exponentText = ""
        var pattern = self.pattern
        var omitsNumber = false
        // The name of a currency depends on the plural form of the number as it is rounded, before a compact notation moves it.
        var nameOperands: PluralOperands?
        if (currency != nil && options.currencyWidth == .fullName) || unitPatterns != nil, options.notation == .simple || compact != nil {
            var copy = value
            round(&copy)
            nameOperands = copy.pluralOperands()
        }
        // A pattern with the name of the currency in it ("#,##0.00 ¤¤¤"): the name in the plural form of the rounded number.
        var affixSymbols = self.affixSymbols
        if let currency, [pattern.positive.prefix, pattern.positive.suffix, pattern.negative?.prefix ?? "", pattern.negative?.suffix ?? ""]
            .contains(where: { $0.contains("\u{A4}\u{A4}\u{A4}") }) {
            var copy = value
            round(&copy)
            let category = copy.isNaN || copy.isInfinite ? .other : pluralRules?.category(copy.pluralOperands()) ?? .other
            affixSymbols.currency[2] = currency.name(category)
        }
        switch options.notation {
        case .simple:
            round(&value)
        case .compact:
            // CompactHandler of ICU4C: the number is moved by the zeros of the pattern for its magnitude ("00K": by 3),
            // then rounded; when the rounding gives one digit more (999,999 is 1,000K), moved again for the next magnitude.
            guard let compact, !value.isNaN, !value.isInfinite else { round(&value); break }
            var magnitude = 0, compactExponent = 0
            defer { value.exponent = compactExponent }
            if value.isZeroish {
                round(&value)
            } else {
                let before = value.magnitude
                var chosen = compact.multiplier(before)
                value.adjustMagnitude(chosen)
                round(&value)
                if !value.isZeroish && value.magnitude != before + chosen {
                    let other = compact.multiplier(before + 1)
                    if other != chosen {
                        value.adjustMagnitude(other - chosen)
                        round(&value)
                        chosen = other
                    }
                }
                magnitude = (value.isZeroish ? 0 : value.magnitude) - chosen
                compactExponent = -chosen
            }
            value.exponent = 0
            if let text = compact.pattern(magnitude, value, pluralRules), let parsed = compact.parsed[text] {
                pattern = parsed
                // A pattern with no place for the number ("mille" for exactly 1000 in French): the text alone.
                omitsNumber = parsed.positive.integerTotal == 0
            }
        case .scientific(let engineering, let minExponentDigits, let exponentSign):
            // ScientificHandler of ICU4C: the number is moved so that it has one digit before the decimal point
            // (1 to 3 digits with "engineering"), then rounded; when the rounding gives one digit more, moved again.
            var exponent = 0
            if value.isNaN || value.isInfinite {
                break
            } else if value.isZeroish {
                // A pattern like "00.000E0" with the value 0: "00.000E0" (and ".00E0": ".00E0", with no digit before the decimal point).
                if options.requireMinInteger, case .significant(let minSignificant, _)? = options.precision {
                    value.minFraction = max(0, minSignificant - (options.scientificInterval ?? 1))
                } else {
                    round(&value)
                }
            } else {
                let interval = options.scientificInterval ?? (engineering ? 3 : 1)
                func multiplier(_ magnitude: Int) -> Int {
                    let shown = options.requireMinInteger ? interval : interval <= 1 ? 1 : ((magnitude % interval + interval) % interval) + 1
                    return shown - magnitude - 1
                }
                let magnitude = value.magnitude
                var chosen = multiplier(magnitude)
                value.adjustMagnitude(chosen)
                round(&value)
                if !value.isZeroish && value.magnitude != magnitude + chosen {
                    let other = multiplier(magnitude + 1)
                    if other != chosen {
                        value.adjustMagnitude(other - chosen)
                        round(&value)
                        chosen = other
                    }
                }
                exponent = -chosen
            }
            // A number that is not finite has no exponent.
            if value.isNaN || value.isInfinite { break }
            value.exponent = exponent
            exponentText = symbols[7]
            if exponent < 0 && exponentSign != .never { exponentText += symbols[5] } else if exponent >= 0 && exponentSign == .always { exponentText += symbols[4] }
            var left = abs(exponent), written: [String] = []
            while written.count < minExponentDigits || left > 0 {
                written.append(digits[left % 10])
                left /= 10
            }
            exponentText += written.reversed().joined()
        }
        // The width of the whole part.
        value.minInteger = max(value.minInteger, options.minIntegerDigits)
        if let maximum = options.maxIntegerDigits { value.applyMaxInteger(maximum) }

        var number = ""
        if value.isInfinite {
            number = symbols[10]
        } else if value.isNaN {
            number = symbols[11]
        } else {
            let upper = value.upperDisplayMagnitude
            var magnitude = upper
            while magnitude >= 0 {
                number += digits[Int(value.digit(magnitude))]
                // A group separator after the digit at `magnitude`.
                if magnitude > 0 && groupsAt(magnitude, upper) { number += symbols[currency != nil ? 14 : 1] }
                magnitude -= 1
            }
            let lower = value.lowerDisplayMagnitude
            if lower < 0 || options.decimalSeparatorAlways {
                // A pattern can have the currency sign in the place of the decimal separator.
                number += pattern.positive.hasCurrencyDecimal ? affixSymbols.currency[0] : symbols[currency != nil ? 13 : 0]
            }
            magnitude = -1
            while magnitude >= lower {
                number += digits[Int(value.digit(magnitude))]
                magnitude -= 1
            }
            if number.isEmpty { number = digits[0] }
        }
        // "Not a number" counts as zero for the sign, as in ICU4C.
        let sign = NumberPattern.signType(options.sign, negative: value.isNegative && !value.isNaN, zero: value.isZeroish && !value.isInfinite)
        let perMille = options.unit == .permille
        let hidden = currency != nil && options.currencyWidth == .hidden
        let prefix = pattern.affixText(prefix: true, sign, approximately: approximately, perMilleReplacesPercent: perMille, dropCurrencySigns: hidden, affixSymbols)
        let suffix = pattern.affixText(prefix: false, sign, approximately: approximately, perMilleReplacesPercent: perMille, dropCurrencySigns: hidden, affixSymbols)
        var pieces = NumberPieces()
        (pieces.number, pieces.exponent, pieces.exponentValue) = (number, exponentText, exponentText.isEmpty ? nil : value.exponent)
        if omitsNumber { (pieces.number, pieces.exponent) = ("", "") }
        (pieces.prefix, pieces.suffix) = (prefix.text, suffix.text)
        (pieces.prefixEndsWithCurrency, pieces.suffixStartsWithCurrency) = (prefix.endsWithCurrency, suffix.startsWithCurrency)
        pieces.hasCurrency = prefix.hasCurrency || suffix.hasCurrency
        pieces.hasPercent = prefix.hasPercent || suffix.hasPercent
        pieces.quantity = value
        // The name of the currency, with the pattern of the locale for a number and a name: "{0} {1}"; or the pattern of
        // a unit of measure ("{0} meters"); for each plural form, and the form of this number.
        let category = value.isNaN || value.isInfinite ? .other : pluralRules?.category(nameOperands ?? value.pluralOperands()) ?? .other
        pieces.outerCategory = ICUPluralCategory.allCases.firstIndex(of: category) ?? 5
        if let currency, options.currencyWidth == .fullName {
            pieces.outer = ICUPluralCategory.allCases.map { form in currency.unitPattern(form).map { $0.replacing("{1}", with: currency.name(form)) } }
        }
        if let convertedPattern { pieces.outer = Array(repeating: convertedPattern, count: 6) }
        if let unitPatterns { pieces.outer = (0..<6).map { unitPatterns[$0] ?? unitPatterns[5] } }
        return pieces
    }

    /// One number from its pieces, with padding to a width (Padder::padAndApply of ICU4C) when `padded`.
    func assemble(_ pieces: NumberPieces, padded: Bool = true) -> String {
        var number = pieces.number + pieces.exponent
        let joining = pieces.outerPattern
        // Padding to a width: the width counts the number and what is around it, but not the space between a currency
        // and a digit. Padding next to the number goes in before that space is looked for.
        var before = "", after = ""
        if padded, let padding = options.padding {
            let around = pieces.prefix.unicodeScalars.count + pieces.suffix.unicodeScalars.count
                + (joining.map { icuSimpleFormat($0, [""]).unicodeScalars.count } ?? 0)
            let needed = padding.width - around - number.unicodeScalars.count
            if needed > 0 {
                let pad = String(repeating: padding.text, count: needed)
                switch padding.position {
                case 0: before = pad
                case 1: number = pad + number
                case 2: number += pad
                default: after = pad
                }
            }
        }
        var text = withAffixes(pieces, number)
        if let joining { text = icuSimpleFormat(joining, [text]) }
        return before + text + after
    }

    /// The prefix and the suffix around a text, with a space between a currency and a digit when the currency does not
    /// end with a symbol: "USD 12", but "$12" (CurrencySpacingEnabledModifier of ICU4C; the rule of root in CLDR, which
    /// no locale changes).
    func affixes(_ pieces: NumberPieces, _ inner: String) -> (prefix: String, suffix: String) {
        var prefix = pieces.prefix, suffix = pieces.suffix
        if currency != nil, !inner.isEmpty {
            if pieces.prefixEndsWithCurrency, let last = prefix.unicodeScalars.last, ICUNumberFormatter.isNoSymbolOrSpace(last),
               let first = inner.unicodeScalars.first, first.properties.generalCategory == .decimalNumber {
                prefix += "\u{A0}"
            }
            if pieces.suffixStartsWithCurrency, let first = suffix.unicodeScalars.first, ICUNumberFormatter.isNoSymbolOrSpace(first),
               let last = inner.unicodeScalars.last, last.properties.generalCategory == .decimalNumber {
                suffix = "\u{A0}" + suffix
            }
        }
        return (prefix, suffix)
    }

    func withAffixes(_ pieces: NumberPieces, _ inner: String) -> String {
        let (prefix, suffix) = affixes(pieces, inner)
        return prefix + inner + suffix
    }

    /// The set "not a symbol and not a separator" of CLDR's rule for the space after a currency.
    static func isNoSymbolOrSpace(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol, .spaceSeparator, .lineSeparator, .paragraphSeparator: return false
        default: return true
        }
    }

    /// Grouper::groupAtPosition of ICU4C: a separator at the left of the digit at a power of 10.
    private func groupsAt(_ position: Int, _ upperDisplayMagnitude: Int) -> Bool {
        if groupingPrimary == -1 || groupingPrimary == 0 { return false }
        let beyond = position - groupingPrimary
        return beyond >= 0 && beyond % groupingSecondary == 0 && upperDisplayMagnitude - groupingPrimary + 1 >= minGrouping
    }
}

extension DecimalQuantity {
    /// The lowest power of 10 that has a digit: below 0 when the number has a fraction.
    var lowerDisplayMagnitudeOfDigits: Int { isZeroish ? 0 : magnitude - precision + 1 }
}

extension NumbersTable {
    /// A pattern of the locale for a numbering system (see DataBuild/tables.py: the set 3). When no locale of the
    /// chain has it, root says where else to look (the set 4): the pattern of "latn", or the currency pattern.
    func pattern(_ item: Int, system: String, from start: Int?) -> String? {
        guard var code = numberingSystemCodes[system], let root = table.locales.locale("und".utf8) else { return nil }
        var item = item
        for _ in 0..<4 {
            if let found = table.find(from: start, key: code << 24 | 3 << 16 | item) { return table.string(found.reference) }
            guard let reference = table.reference(locale: root, key: code << 24 | 4 << 16 | item) else { return nil }
            let parts = table.string(reference).split(separator: "/")
            guard parts.count == 2, let nextCode = numberingSystemCodes[String(parts[0])], let nextItem = Int(parts[1]) else { return nil }
            (code, item) = (nextCode, nextItem)
        }
        return nil
    }

    /// The fewest digits before the first group separator that a number must have to get separators at all.
    func minimumGrouping(from start: Int?) -> String? {
        table.find(from: start, key: 4).map { table.string($0.reference) }
    }
}

extension ICUNumberFormat {
    // The public functions call `resolve`, which is internal, so the object files of an app show which of
    // them the app uses (see the same note in DateFormat.swift).

    /// A formatter of numbers in a locale that the code names.
    public func formatter(_ options: ICUNumberOptions = ICUNumberOptions(), in locale: ICULocale) -> ICUNumberFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in a locale that is known only at run time.
    public func formatter(_ options: ICUNumberOptions = ICUNumberOptions(), inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        resolve(options, identifier)
    }

    func resolve(_ options: ICUNumberOptions, _ locale: String) -> ICUNumberFormatter {
        let table = TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")
        return ICUNumberFormatter(numbers: NumbersTable(table: table), locale: locale, options: options)
    }
}

/// The pieces of one formatted number (see `ICUNumberFormatter.pieces`).
struct NumberPieces {
    var number = "", exponent = ""
    var exponentValue: Int?
    var prefix = "", suffix = ""
    var prefixEndsWithCurrency = false, suffixStartsWithCurrency = false
    /// The affixes have a currency, a percent or per mille sign (the fields that the collapse "unit" looks for).
    var hasCurrency = false, hasPercent = false
    /// The number as it was rounded, for the comparison of 2 numbers.
    var quantity = DecimalQuantity(0)
    /// The pattern of a unit or of a currency name for each plural form (in the order of ICUPluralCategory), and the
    /// form of this number. nil: none.
    var outer: [String?]?
    var outerCategory = 5

    var outerPattern: String? { outer.flatMap { $0[outerCategory] } }
}

/// How a range of numbers writes what both ends have (UNumberRangeCollapse of ICU4C): `auto` the unit and the
/// currency, and an affix of more than one character; `none` nothing; `unit` the unit, the currency and the percent
/// sign; `all` also the exponent and the compact suffix.
public enum ICURangeCollapse: Sendable { case auto, none, unit, all }

/// What a range of 2 equal numbers gives (UNumberRangeIdentityFallback of ICU4C): `singleValue` "5"; `approximatelyOrSingleValue`
/// "~5" when they were equal only after rounding, else "5"; `approximately` "~5"; `range` "5–5".
public enum ICURangeIdentityFallback: Sendable { case singleValue, approximatelyOrSingleValue, approximately, range }

extension ICUNumberFormatter {
    /// A range of 2 numbers: "3–5", "$3–5", "3–5 meters", "~5" (NumberRangeFormatter of ICU4C, with this formatter for
    /// both numbers).
    public func formatRange(_ first: Double, _ second: Double, collapse: ICURangeCollapse = .auto,
                            identityFallback: ICURangeIdentityFallback = .approximately) -> String {
        formatRange(DecimalQuantity(first), DecimalQuantity(second), equalBeforeRounding: first == second, collapse: collapse, identityFallback: identityFallback)
    }

    /// A range of 2 numbers written in decimal notation ("1.5", "1e21"). nil for a text that is not a number.
    public func formatRange(decimal first: String, decimal second: String, collapse: ICURangeCollapse = .auto,
                            identityFallback: ICURangeIdentityFallback = .approximately) -> String? {
        guard let a = DecimalQuantity(decimal: first), let b = DecimalQuantity(decimal: second) else { return nil }
        return formatRange(a, b, equalBeforeRounding: a.doubleValue == b.doubleValue && first == second, collapse: collapse, identityFallback: identityFallback)
    }

    /// NumberRangeFormatterImpl::format of ICU4C.
    func formatRange(_ first: DecimalQuantity, _ second: DecimalQuantity, equalBeforeRounding: Bool, collapse: ICURangeCollapse,
                     identityFallback: ICURangeIdentityFallback) -> String {
        let a = pieces(first), b = pieces(second)
        // Different modifiers: a range.
        let innerSame = a.exponentValue == b.exponentValue && a.exponent.isEmpty == b.exponent.isEmpty
        let middleSame = a.prefix == b.prefix && a.suffix == b.suffix
        let outerSame = (a.outer == nil) == (b.outer == nil)
        if !innerSame || !middleSame || !outerSame { return range(a, b, collapse) }
        // equal before rounding, equal after rounding, or not equal.
        let equality = equalBeforeRounding ? 2 : a.number == b.number && a.exponent == b.exponent ? 1 : 0
        switch (identityFallback, equality) {
        case (.range, _), (.approximately, 0), (.approximatelyOrSingleValue, 0), (.singleValue, 0):
            return range(a, b, collapse)
        case (.approximately, _), (.approximatelyOrSingleValue, 1):
            return assemble(pieces(first, approximately: true))
        default:
            return assemble(a)
        }
    }

    /// NumberRangeFormatterImpl::formatRange of ICU4C: the 2 numbers in the range pattern; what both have is written
    /// once around the range, as `collapse` says.
    func range(_ a: NumberPieces, _ b: NumberPieces, _ collapse: ICURangeCollapse) -> String {
        var collapseOuter = false, collapseMiddle = false, collapseInner = false
        if collapse != .none {
            collapseOuter = (a.outer == nil) == (b.outer == nil)
            if collapseOuter {
                collapseMiddle = a.prefix == b.prefix && a.suffix == b.suffix
                if collapseMiddle {
                    if collapse == .unit {
                        if !a.hasCurrency && !a.hasPercent { collapseMiddle = false }
                    } else if collapse == .auto {
                        if (a.prefix + a.suffix).unicodeScalars.count <= 1 { collapseMiddle = false }
                    }
                    if collapseMiddle && collapse == .all {
                        collapseInner = a.exponentValue == b.exponentValue && a.exponent.isEmpty == b.exponent.isEmpty
                    }
                }
            }
        }
        // The range pattern: the text before {0}, between the 2, after {1} (SimpleModifier::formatTwoArgPattern).
        let marked = icuSimpleFormat(rangePattern, ["\u{F0000}", "\u{F0001}"])
        let parts = marked.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\u{F0000}" || $0 == "\u{F0001}" }).map(String.init)
        let rangePrefix = parts.first ?? "", rangeSuffix = parts.count > 2 ? parts[2] : ""
        var infix = parts.count > 1 ? parts[1] : ""
        // A space on both sides of the infix when something is written twice.
        let repeats = (!collapseInner && !a.exponent.isEmpty) || (!collapseMiddle && !(a.prefix + a.suffix).isEmpty) || (!collapseOuter && a.outerPattern != nil)
        if repeats {
            if let first = infix.unicodeScalars.first, !ICUNumberFormatter.isPatternWhiteSpace(first) { infix = " " + infix }
            if let last = infix.unicodeScalars.last, !ICUNumberFormatter.isPatternWhiteSpace(last) { infix += " " }
        }
        // The modifiers from the inside out: the exponent, the affixes, the unit or currency name. One that is not
        // collapsed goes around each number. One that is collapsed goes around both, as ICU4C applies it: its prefix
        // after the range prefix and the prefixes of the collapsed ones before it, its suffix at the very end.
        var one = a.number, two = b.number
        var left = rangePrefix
        var block: String?
        func collapsed(_ prefix: String, _ suffix: String) {
            let inside = block ?? one + infix + two + rangeSuffix
            left += prefix
            block = inside + suffix
        }
        // The exponent.
        if collapseInner { collapsed("", a.exponent) } else { one += a.exponent; two += b.exponent }
        // The affixes, with the space between a currency and a digit.
        if collapseMiddle {
            let inside = block ?? one + infix + two + rangeSuffix
            let around = affixes(a, inside)
            collapsed(around.prefix, around.suffix)
        } else {
            one = withAffixes(a, one)
            two = withAffixes(b, two)
        }
        // The unit or the currency name; when collapsed, in the plural form of the range (StandardPluralRanges::resolve).
        func split(_ pattern: String) -> (String, String) {
            let marked = icuSimpleFormat(pattern, ["\u{F0000}"])
            let halves = marked.split(separator: "\u{F0000}", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            return (halves[0], halves.count > 1 ? halves[1] : "")
        }
        if collapseOuter {
            if let outer = a.outer, let pattern = outer[pluralRange(a.outerCategory, b.outerCategory)] ?? outer[5] {
                let (prefix, suffix) = split(pattern)
                collapsed(prefix, suffix)
            }
        } else {
            if let pattern = a.outerPattern { one = icuSimpleFormat(pattern, [one]) }
            if let pattern = b.outerPattern { two = icuSimpleFormat(pattern, [two]) }
        }
        return left + (block ?? one + infix + two + rangeSuffix)
    }

    /// The plural form of a range from the forms of its 2 ends; "other" for a pair that the language does not have.
    func pluralRange(_ first: Int, _ second: Int) -> Int {
        let digits = Array(pluralRanges.utf8)
        var index = 0
        while index + 2 < digits.count {
            if Int(digits[index]) - 48 == first && Int(digits[index + 1]) - 48 == second { return Int(digits[index + 2]) - 48 }
            index += 3
        }
        return 5
    }

    /// Pattern_White_Space of Unicode (PatternProps::isWhiteSpace of ICU4C).
    static func isPatternWhiteSpace(_ scalar: Unicode.Scalar) -> Bool {
        [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x85, 0x200E, 0x200F, 0x2028, 0x2029].contains(scalar.value)
    }
}

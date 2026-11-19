// A number formatter from a pattern ("#,##0.00", "0.###E0", "00.00%") or from a style of the locale
// (decimal, percent, scientific, currency). This is what ICU4C's DecimalFormat does: the pattern gives
// the digits, the groups, the notation and the text around the number.
// The rules are those of ICU4C (i18n/number_patternstring.cpp: patternInfoToProperties, and
// i18n/number_mapper.cpp: oldToNew), also where they are odd, because the text must be the same.

import CICU4SData
import ICU4S

/// The styles of a locale for a number. The decimal style has at most 3 digits after the decimal point in most
/// locales (the default settings of `ICUNumberOptions` have 6); the percent style multiplies by 100.
public enum ICUNumberStyle: Int, Sendable {
    case decimal = 0, percent = 1, scientific = 2
}

/// The styles of a locale for an amount of money.
public enum ICUCurrencyStyle: Int, Sendable {
    /// "$1,234.50", "-$5.00".
    case standard = 3
    /// "($5.00)" for a negative amount, where the locale has such a form.
    case accounting = 4
}

/// The properties of ICU4C's `DecimalFormat` (i18n/number_decimfmtprops.h): what a pattern says, and what the
/// setters of `DecimalFormat` change after it. -1 and nil: not set.
struct DecimalFormatProperties: Sendable {
    /// The use of the currency (`setCurrencyUsage`): cash or not.
    var currencyCash: Bool?
    var decimalSeparatorAlwaysShown = false
    var exponentSignAlwaysShown = false
    var currencyAsDecimal = false
    var formatWidth = -1
    var groupingSize = -1
    var groupingUsed = true
    var magnitudeMultiplier = 0
    var maximumFractionDigits = -1
    var maximumIntegerDigits = -1
    var maximumSignificantDigits = -1
    var minimumExponentDigits = -1
    var minimumFractionDigits = -1
    /// -2: that of the locale; -3: that of the locale, but at least 2.
    var minimumGroupingDigits = -1
    var minimumIntegerDigits = -1
    var minimumSignificantDigits = -1
    var multiplier = 1
    /// A power of 10 to multiply by, beside the multiplier (`setMultiplierScale`).
    var multiplierScale = 0
    /// The text around the number as the setters give it (plain text), and as the pattern gives it (with quotes and signs).
    var negativePrefix: String?
    var negativePrefixPattern: String?
    var negativeSuffix: String?
    var negativeSuffixPattern: String?
    var padPosition: Int?
    var padString: String?
    var positivePrefix: String?
    var positivePrefixPattern: String?
    var positiveSuffix: String?
    var positiveSuffixPattern: String?
    var roundingIncrement = 0.0
    var roundingMode: ICURoundingMode?
    var secondaryGroupingSize = -1
    var signAlwaysShown = false

    /// When the digits of a pattern do not count: the currency gives them.
    enum IgnoreRounding { case never, ifCurrency, always }

    init() {}

    /// nil for a pattern with an error.
    init?(pattern: String, ignoreRounding: IgnoreRounding = .ifCurrency) {
        // An empty pattern gives the default properties, as in ICU4C (parseToExistingPropertiesImpl).
        if pattern.isEmpty { return }
        guard let parsed = NumberPattern(pattern) else { return nil }
        apply(parsed, ignoreRounding: ignoreRounding)
    }

    /// PatternParser::patternInfoToProperties of ICU4C.
    mutating func apply(_ pattern: NumberPattern, ignoreRounding rule: IgnoreRounding) {
        let positive = pattern.positive
        let ignoreRounding = rule == .always || (rule == .ifCurrency && positive.hasCurrencySign)
        if positive.grouping.secondary != -1 {
            (groupingSize, groupingUsed) = (positive.grouping.primary, true)
        } else {
            (groupingSize, groupingUsed) = (-1, false)
        }
        secondaryGroupingSize = positive.grouping.tertiary != -1 ? positive.grouping.secondary : -1
        // At least one digit: before the decimal point, or after it for a pattern like ".##".
        let minInt: Int, minFrac: Int
        if positive.integerTotal == 0 && positive.fractionTotal > 0 {
            (minInt, minFrac) = (0, max(1, positive.fractionNumerals))
        } else if positive.integerNumerals == 0 && positive.fractionNumerals == 0 {
            (minInt, minFrac) = (1, 0)
        } else {
            (minInt, minFrac) = (positive.integerNumerals, positive.fractionNumerals)
        }
        (minimumFractionDigits, maximumFractionDigits, roundingIncrement) = (-1, -1, 0)
        (minimumSignificantDigits, maximumSignificantDigits) = (-1, -1)
        if positive.integerAtSigns > 0 {
            minimumSignificantDigits = positive.integerAtSigns
            maximumSignificantDigits = positive.integerAtSigns + positive.integerTrailingHashSigns
        } else if !ignoreRounding {
            (minimumFractionDigits, maximumFractionDigits) = (minFrac, positive.fractionTotal)
            if let increment = positive.increment, !increment.isZeroish { roundingIncrement = increment.doubleValue }
        }
        decimalSeparatorAlwaysShown = positive.hasDecimal && positive.fractionTotal == 0
        currencyAsDecimal = positive.hasCurrencyDecimal
        if positive.exponentZeros > 0 {
            exponentSignAlwaysShown = positive.exponentHasPlusSign
            minimumExponentDigits = positive.exponentZeros
            if positive.integerAtSigns == 0 {
                (minimumIntegerDigits, maximumIntegerDigits) = (positive.integerNumerals, positive.integerTotal)
            } else {
                (minimumIntegerDigits, maximumIntegerDigits) = (1, -1)
            }
        } else {
            exponentSignAlwaysShown = false
            minimumExponentDigits = -1
            (minimumIntegerDigits, maximumIntegerDigits) = (minInt, -1)
        }
        // Padding: the width is the length of the pattern, with what is around the number.
        if let location = positive.paddingLocation {
            formatWidth = positive.widthExceptAffixes + NumberPattern.estimateLength(positive.prefix) + NumberPattern.estimateLength(positive.suffix)
            let raw = positive.paddingText, length = raw.unicodeScalars.count
            if length == 2 {
                padString = raw.unicodeScalars.first == "'" ? "'" : raw
            } else if length > 2 {
                padString = String(String.UnicodeScalarView(raw.unicodeScalars.dropFirst().dropLast()))
            } else {
                padString = raw
            }
            padPosition = location
        } else {
            (formatWidth, padString, padPosition) = (-1, nil, nil)
        }
        (positivePrefixPattern, positiveSuffixPattern) = (positive.prefix, positive.suffix)
        (negativePrefixPattern, negativeSuffixPattern) = (pattern.negative?.prefix, pattern.negative?.suffix)
        // A percentage is multiplied by 100.
        magnitudeMultiplier = positive.hasPerMilleSign ? 3 : positive.hasPercentSign ? 2 : 0
    }

    // The setters of DecimalFormat (i18n/decimfmt.cpp): of a least and a most that do not agree, the last one set counts.

    mutating func setMinimumIntegerDigits(_ value: Int) {
        if maximumIntegerDigits >= 0 && maximumIntegerDigits < value { maximumIntegerDigits = value }
        minimumIntegerDigits = value
    }

    mutating func setMaximumIntegerDigits(_ value: Int) {
        if minimumIntegerDigits >= 0 && minimumIntegerDigits > value { minimumIntegerDigits = value }
        maximumIntegerDigits = value
    }

    mutating func setMinimumFractionDigits(_ value: Int) {
        if maximumFractionDigits >= 0 && maximumFractionDigits < value { maximumFractionDigits = value }
        minimumFractionDigits = value
    }

    mutating func setMaximumFractionDigits(_ given: Int) {
        let value = min(given, 999)
        if minimumFractionDigits >= 0 && minimumFractionDigits > value { minimumFractionDigits = value }
        maximumFractionDigits = value
    }

    mutating func setSignificantDigitsUsed(_ used: Bool) {
        // Nothing to do when they are used already, or not used already.
        if used == (minimumSignificantDigits != -1 || maximumSignificantDigits != -1) { return }
        (minimumSignificantDigits, maximumSignificantDigits) = used ? (1, 6) : (-1, -1)
    }

    mutating func setMinimumSignificantDigits(_ value: Int) {
        if maximumSignificantDigits >= 0 && maximumSignificantDigits < value { maximumSignificantDigits = value }
        minimumSignificantDigits = value
    }

    mutating func setMaximumSignificantDigits(_ value: Int) {
        if minimumSignificantDigits >= 0 && minimumSignificantDigits > value { minimumSignificantDigits = value }
        maximumSignificantDigits = value
    }

    /// A multiplier that is a power of 10 moves the digits; another one multiplies.
    mutating func setMultiplier(_ given: Int) {
        let multiplier = given == 0 ? 1 : given
        var delta = 0, value = multiplier
        while value != 1 {
            delta += 1
            let next = value / 10
            if next * 10 != value { delta = -1; break }
            value = next
        }
        (magnitudeMultiplier, self.multiplier) = delta != -1 ? (delta, 1) : (0, multiplier)
    }

    mutating func setPadCharacter(_ text: String) {
        padString = text.unicodeScalars.first.map { String($0) }
    }

    mutating func setScientificNotation(_ used: Bool) {
        minimumExponentDigits = used ? 1 : -1
    }
}

extension NumberPattern {
    init(positive: Part, negative: Part?) {
        self.positive = positive
        self.negative = negative
    }

    /// The length of the text around a number, without its quotes (AffixUtils::estimateLength of ICU4C).
    static func estimateLength(_ affix: String) -> Int {
        var count = 0
        let scalars = Array(affix.unicodeScalars)
        var index = 0
        while index < scalars.count {
            if scalars[index] == "'" {
                if index + 1 < scalars.count, scalars[index + 1] == "'" { count += 1; index += 1 }
            } else {
                count += 1
            }
            index += 1
        }
        return count
    }

    /// Plain text as the text around a number in a pattern: the signs in quotes (AffixUtils::escape of ICU4C).
    static func escapeAffix(_ text: String) -> String {
        var out = String.UnicodeScalarView(), quoted = false
        for scalar in text.unicodeScalars {
            switch scalar {
            case "'":
                out.append(contentsOf: "''".unicodeScalars)
            case "-", "+", "%", "\u{2030}", "\u{A4}":
                if !quoted { out.append("'"); quoted = true }
                out.append(scalar)
            default:
                if quoted { out.append("'"); quoted = false }
                out.append(scalar)
            }
        }
        if quoted { out.append("'") }
        return String(out)
    }

    /// One half of a pattern with only the text around the number: the signs that are in it, outside of quotes.
    static func affixPart(prefix: String, suffix: String) -> Part {
        var part = Part()
        (part.prefix, part.suffix) = (prefix, suffix)
        for text in [prefix, suffix] {
            var quoted = false
            for scalar in text.unicodeScalars {
                if scalar == "'" { quoted.toggle(); continue }
                if quoted { continue }
                switch scalar {
                case "-": part.hasMinusSign = true
                case "+": part.hasPlusSign = true
                case "%": part.hasPercentSign = true
                case "\u{2030}": part.hasPerMilleSign = true
                case "\u{A4}": part.hasCurrencySign = true
                default: break
                }
            }
        }
        return part
    }
}

extension ICUNumberOptions {
    /// The settings that a number pattern gives. nil for a pattern with an error.
    ///
    /// The pattern decides the digits, the groups, the notation, the padding and the text around the number
    /// when the formatter is made; `roundingMode`, `numberingSystem`, `currencyWidth`, and a `grouping` or a `sign`
    /// that is set, still count.
    public init?(pattern text: String) {
        guard let properties = DecimalFormatProperties(pattern: text) else { return nil }
        self.init()
        decimalFormat = properties
    }

    /// Takes the settings of the properties of a DecimalFormat (NumberPropertyMapper::oldToNew of ICU4C).
    /// `hasCurrency`: the formatter has a currency. `currencyDigits`: the digits of that currency, for cash or not.
    mutating func resolve(_ properties: DecimalFormatProperties, hasCurrency: Bool, currencyDigits: (Bool) -> Int) {
        // The text around the number: what a setter gave, else what the pattern gave.
        let positivePattern = properties.positivePrefixPattern, positiveSuffixPattern = properties.positiveSuffixPattern
        let positivePrefix = properties.positivePrefix.map(NumberPattern.escapeAffix) ?? positivePattern ?? ""
        let positiveSuffix = properties.positiveSuffix.map(NumberPattern.escapeAffix) ?? positiveSuffixPattern ?? ""
        // With no part for negative numbers: "-" before the prefix of the pattern (not before a prefix that a setter gave).
        let negativePrefix = properties.negativePrefix.map(NumberPattern.escapeAffix) ?? properties.negativePrefixPattern ?? ("-" + (positivePattern ?? ""))
        let negativeSuffix = properties.negativeSuffix.map(NumberPattern.escapeAffix) ?? properties.negativeSuffixPattern ?? (positiveSuffixPattern ?? "")
        let hasNegativePart = negativeSuffix != positiveSuffix || negativePrefix.unicodeScalars.first != "-"
            || String(String.UnicodeScalarView(negativePrefix.unicodeScalars.dropFirst())) != positivePrefix
        var positive = NumberPattern.affixPart(prefix: positivePrefix, suffix: positiveSuffix)
        positive.hasCurrencyDecimal = properties.currencyAsDecimal
        affixPattern = NumberPattern(positive: positive, negative: hasNegativePart ? NumberPattern.affixPart(prefix: negativePrefix, suffix: negativeSuffix) : nil)
        // Is it a pattern for money? What the pattern says counts, not what a setter gave.
        let isCurrencyPattern = [positivePattern, positiveSuffixPattern, properties.negativePrefixPattern, properties.negativeSuffixPattern]
            .contains { $0.map { NumberPattern.affixPart(prefix: $0, suffix: "").hasCurrencySign } ?? false }
        let useCurrency = hasCurrency || properties.currencyCash != nil || isCurrencyPattern

        var maxInt = properties.maximumIntegerDigits, minInt = properties.minimumIntegerDigits
        var maxFrac = properties.maximumFractionDigits, minFrac = properties.minimumFractionDigits
        var minSig = properties.minimumSignificantDigits, maxSig = properties.maximumSignificantDigits
        let explicitFraction = minFrac != -1 || maxFrac != -1
        let explicitSignificant = minSig != -1 || maxSig != -1
        // For money, the digits that are not set are those of the currency.
        if useCurrency && (minFrac == -1 || maxFrac == -1) {
            let digits = currencyDigits(properties.currencyCash ?? false)
            if minFrac == -1 && maxFrac == -1 {
                (minFrac, maxFrac) = (digits, digits)
            } else if minFrac == -1 {
                minFrac = min(maxFrac, digits)
            } else {
                maxFrac = max(minFrac, digits)
            }
        }
        // Of a least and a most that do not agree, the least counts.
        let limit = 999
        if minInt == 0 && maxFrac != 0 {
            minFrac = (minFrac < 0 || (minFrac == 0 && maxInt == 0)) ? 1 : minFrac
            maxFrac = maxFrac < 0 ? -1 : max(maxFrac, minFrac)
            minInt = 0
            maxInt = maxInt < 0 ? -1 : maxInt > limit ? -1 : maxInt
        } else {
            minFrac = max(minFrac, 0)
            maxFrac = maxFrac < 0 ? -1 : max(maxFrac, minFrac)
            minInt = minInt <= 0 ? 1 : minInt > limit ? 1 : minInt
            maxInt = maxInt < 0 ? -1 : maxInt < minInt ? minInt : maxInt > limit ? -1 : maxInt
        }
        var chosen: ICUNumberPrecision?
        if let cash = properties.currencyCash {
            chosen = .currency(cash: cash)
        } else if properties.roundingIncrement != 0 {
            // An increment that is not larger than half of the last digit rounds nothing.
            var doubled = properties.roundingIncrement * 2, places = 0
            while places <= maxFrac && doubled <= 1 { places += 1; doubled *= 10 }
            if maxFrac >= 0 && places > maxFrac {
                chosen = .fraction(min: minFrac, max: maxFrac)
            } else if properties.roundingIncrement > 0 {
                let increment = DecimalQuantity(properties.roundingIncrement)
                var mantissa: UInt64 = 0
                let lowest = increment.magnitude - increment.precision + 1
                for power in stride(from: increment.magnitude, through: lowest, by: -1) { mantissa = mantissa &* 10 &+ UInt64(increment.digit(power)) }
                chosen = .increment(mantissa, magnitude: lowest, minFraction: minFrac)
            }
        } else if explicitSignificant {
            minSig = minSig < 1 ? 1 : min(minSig, limit)
            maxSig = maxSig < 0 ? limit : maxSig < minSig ? minSig : min(maxSig, limit)
            chosen = .significant(min: minSig, max: maxSig)
        } else if explicitFraction {
            chosen = .fraction(min: minFrac, max: maxFrac < 0 ? nil : maxFrac)
        } else if useCurrency {
            chosen = .currency(cash: false)
        }
        if let chosen {
            precision = chosen
            if let mode = properties.roundingMode { roundingMode = mode }
        }
        minIntegerDigits = minInt
        maxIntegerDigits = maxInt < 0 ? nil : maxInt
        // The groups (Grouper::forProperties of ICU4C).
        if properties.groupingUsed {
            let first = properties.groupingSize, second = properties.secondaryGroupingSize
            let primary = first > 0 ? first : second > 0 ? second : first
            patternGrouping = (primary, second > 0 ? second : primary, properties.minimumGroupingDigits)
        } else {
            patternGrouping = (-1, -1, 1)
        }
        if properties.formatWidth > 0 {
            padding = (properties.formatWidth, properties.padString?.unicodeScalars.first.map { String($0) } ?? " ", properties.padPosition ?? 0)
        } else {
            padding = nil
        }
        decimalSeparatorAlways = properties.decimalSeparatorAlwaysShown
        if properties.signAlwaysShown { sign = .always }
        // Scientific notation.
        if properties.minimumExponentDigits != -1 {
            if maxInt > 8 {
                maxInt = minInt
                (minIntegerDigits, maxIntegerDigits) = (minInt, maxInt)
            } else if maxInt > minInt && minInt > 1 {
                minInt = 1
                (minIntegerDigits, maxIntegerDigits) = (minInt, maxInt)
            }
            let interval = maxInt < 0 ? -1 : maxInt
            notation = .scientific(engineering: false, minExponentDigits: properties.minimumExponentDigits,
                                   exponentSign: properties.exponentSignAlwaysShown ? .always : .auto)
            scientificInterval = interval
            requireMinInteger = interval == minInt
            if case .fraction? = chosen {
                // The digits of a number in scientific notation are significant digits; what the pattern says counts here.
                var low = properties.minimumIntegerDigits
                let high = properties.maximumIntegerDigits
                let least = properties.minimumFractionDigits, most = properties.maximumFractionDigits
                if low == 0 && most == 0 {
                    precision = .unlimited
                } else if low == 0 && least == 0 {
                    precision = .significant(min: 1, max: most + 1)
                } else {
                    let maxSignificant = low + most
                    if high > low && low > 1 { low = 1 }
                    precision = .significant(min: low + least, max: maxSignificant)
                }
            }
        }
        // The multiplier.
        scalePowerOfTen = properties.magnitudeMultiplier + properties.multiplierScale
        scaleFactor = properties.multiplier != 1 ? String(properties.multiplier) : nil
    }
}

extension ICUNumberFormat {
    /// A formatter for a style of a locale that the code names.
    public func formatter(style: ICUNumberStyle, in locale: ICULocale) -> ICUNumberFormatter {
        var options = ICUNumberOptions()
        options.patternStyle = style.rawValue
        return resolve(options, String(cString: locale.identifier))
    }

    /// A formatter for a style of a locale that is known only at run time.
    public func formatter(style: ICUNumberStyle, inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        var options = ICUNumberOptions()
        options.patternStyle = style.rawValue
        return resolve(options, identifier)
    }

    /// A formatter for a number pattern ("#,##0.00"), with the symbols of a locale that the code names. nil for a pattern with an error.
    public func formatter(pattern: String, in locale: ICULocale) -> ICUNumberFormatter? {
        ICUNumberOptions(pattern: pattern).map { resolve($0, String(cString: locale.identifier)) }
    }

    /// A formatter for a number pattern, with the symbols of a locale that is known only at run time.
    public func formatter(pattern: String, inLocaleIdentifier identifier: String) -> ICUNumberFormatter? {
        ICUNumberOptions(pattern: pattern).map { resolve($0, identifier) }
    }
}

extension ICUCurrencyFormat {
    /// A formatter for a currency style of a locale, with a currency and a locale that the code names.
    public func formatter(style: ICUCurrencyStyle, currency: ICUCurrencyIdentifier, in locale: ICULocale) -> ICUNumberFormatter {
        var options = ICUNumberOptions()
        options.patternStyle = style.rawValue
        return resolve(String(cString: currency.code), options, String(cString: locale.identifier))
    }

    /// A formatter for a currency style of a locale, with a currency and a locale that are known only at run time.
    public func formatter(style: ICUCurrencyStyle, currencyCode: String, inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        var options = ICUNumberOptions()
        options.patternStyle = style.rawValue
        return resolve(currencyCode, options, identifier)
    }

    /// A formatter for a pattern with a currency sign ("¤ #,##0.00"), with a currency and a locale that are known only at run time.
    public func formatter(pattern: String, currencyCode: String, inLocaleIdentifier identifier: String) -> ICUNumberFormatter? {
        ICUNumberOptions(pattern: pattern).map { resolve(currencyCode, $0, identifier) }
    }
}

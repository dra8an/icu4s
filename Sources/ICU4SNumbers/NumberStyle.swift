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

extension ICUNumberOptions {
    /// The settings that a number pattern gives. nil for a pattern with an error.
    public init?(pattern text: String) {
        guard let pattern = NumberPattern(text) else { return nil }
        self.init()
        apply(pattern)
    }

    /// Takes the settings of a pattern (patternInfoToProperties and oldToNew of ICU4C).
    mutating func apply(_ pattern: NumberPattern) {
        let positive = pattern.positive
        affixPattern = pattern
        // The pattern of an amount of money says nothing about the digits: the currency does.
        let ignoreRounding = positive.hasCurrencySign
        patternGrouping = (positive.grouping.secondary != -1 ? positive.grouping.primary : -1,
                           positive.grouping.tertiary != -1 ? positive.grouping.secondary : -1)
        // At least one digit: before the decimal point, or after it for a pattern like ".##".
        var minInt: Int, minFrac: Int
        if positive.integerTotal == 0 && positive.fractionTotal > 0 {
            (minInt, minFrac) = (0, max(1, positive.fractionNumerals))
        } else if positive.integerNumerals == 0 && positive.fractionNumerals == 0 {
            (minInt, minFrac) = (1, 0)
        } else {
            (minInt, minFrac) = (positive.integerNumerals, positive.fractionNumerals)
        }
        // The properties of DecimalFormat: -1 is "not set".
        var minFraction = -1, maxFraction = -1, minSignificant = -1, maxSignificant = -1
        var increment: DecimalQuantity?
        if positive.integerAtSigns > 0 {
            minSignificant = positive.integerAtSigns
            maxSignificant = positive.integerAtSigns + positive.integerTrailingHashSigns
        } else if !ignoreRounding {
            (minFraction, maxFraction) = (minFrac, positive.fractionTotal)
            increment = positive.increment
        }
        decimalSeparatorAlways = positive.hasDecimal && positive.fractionTotal == 0
        var maxInt = -1
        var minExponentDigits = -1
        if positive.exponentZeros > 0 {
            minExponentDigits = positive.exponentZeros
            if positive.integerAtSigns == 0 {
                (minInt, maxInt) = (positive.integerNumerals, positive.integerTotal)
            } else {
                (minInt, maxInt) = (1, -1)
            }
        }
        let (patternMinInt, patternMaxInt) = (minInt, maxInt)
        // Padding: the width is the length of the pattern, with what is around the number.
        if let location = positive.paddingLocation {
            func estimate(_ affix: String) -> Int {
                // The length of an affix with no quotes (estimateLength of ICU4C).
                var count = 0, quoted = false
                let scalars = Array(affix.unicodeScalars)
                var index = 0
                while index < scalars.count {
                    if scalars[index] == "'" {
                        if index + 1 < scalars.count, scalars[index + 1] == "'" { count += 1; index += 1 } else { quoted.toggle() }
                    } else {
                        count += 1
                    }
                    index += 1
                }
                return count
            }
            var text = positive.paddingText
            let length = text.unicodeScalars.count
            if length == 2 { if text.unicodeScalars.first == "'" { text = "'" } } else if length > 2 { text = String(text.dropFirst().dropLast()) }
            padding = (positive.widthExceptAffixes + estimate(positive.prefix) + estimate(positive.suffix), text, location)
        }
        // A percentage is multiplied by 100.
        if positive.hasPercentSign { scalePowerOfTen += 2 } else if positive.hasPerMilleSign { scalePowerOfTen += 3 }

        // --- oldToNew. For an amount of money with nothing set, the digits are those of the currency.
        let explicitFraction = minFraction != -1 || maxFraction != -1
        let explicitSignificant = minSignificant != -1 || maxSignificant != -1
        if minInt == 0 && maxFraction != 0 {
            minFraction = (minFraction < 0 || (minFraction == 0 && maxInt == 0)) ? 1 : minFraction
            maxFraction = maxFraction < 0 ? -1 : max(maxFraction, minFraction)
            minInt = 0
        } else {
            minFraction = max(minFraction, 0)
            maxFraction = maxFraction < 0 ? -1 : max(maxFraction, minFraction)
            minInt = minInt <= 0 ? 1 : minInt
            maxInt = maxInt < 0 ? -1 : max(maxInt, minInt)
        }
        if let increment, !increment.isZeroish {
            // An increment that is not larger than half of the last digit rounds nothing.
            var doubled = increment.doubleValue * 2, places = 0
            while places <= maxFraction && doubled <= 1 { places += 1; doubled *= 10 }
            if maxFraction >= 0 && places > maxFraction {
                precision = .fraction(min: minFraction, max: maxFraction < 0 ? nil : maxFraction)
            } else {
                var mantissa: UInt64 = 0
                let lowest = increment.magnitude - increment.precision + 1
                for power in stride(from: increment.magnitude, through: lowest, by: -1) { mantissa = mantissa &* 10 &+ UInt64(increment.digit(power)) }
                precision = .increment(mantissa, magnitude: lowest, minFraction: minFraction)
            }
        } else if explicitSignificant {
            let low = max(minSignificant, 1)
            precision = .significant(min: low, max: maxSignificant < 0 ? 999 : max(maxSignificant, low))
        } else if explicitFraction {
            precision = .fraction(min: minFraction, max: maxFraction < 0 ? nil : maxFraction)
        }
        minIntegerDigits = minInt
        maxIntegerDigits = maxInt < 0 ? nil : maxInt
        // Scientific notation.
        if minExponentDigits != -1 {
            if maxInt > 8 {
                maxInt = minInt
                (minIntegerDigits, maxIntegerDigits) = (minInt, maxInt)
            } else if maxInt > minInt && minInt > 1 {
                minInt = 1
                (minIntegerDigits, maxIntegerDigits) = (minInt, maxInt)
            }
            let interval = maxInt < 0 ? -1 : maxInt
            notation = .scientific(engineering: false, minExponentDigits: minExponentDigits, exponentSign: positive.exponentHasPlusSign ? .always : .auto)
            scientificInterval = interval
            requireMinInteger = interval == minInt
            if case .fraction? = precision {
                // The digits of a number in scientific notation are significant digits.
                var (low, high) = (patternMinInt, patternMaxInt)
                let (minFrac, maxFrac) = (positive.fractionNumerals, positive.fractionTotal)
                if low == 0 && maxFrac == 0 {
                    precision = .unlimited
                } else if low == 0 && minFrac == 0 {
                    precision = .significant(min: 1, max: maxFrac + 1)
                } else {
                    let most = low + maxFrac
                    if high > low && low > 1 { low = 1 }
                    high = low + minFrac
                    precision = .significant(min: high, max: most)
                }
            }
        }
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

// The small formatters of a DecimalNumber (decision 109), as ICU4X has them: each one does one thing and loads only its
// own data; the caller rounds and pads the number first (DecimalNumber), and the formatter writes it as it is. Compact
// notation is the exception: it rounds the number it moves, as in ICU4X and ICU4C ("1.2K").
//
// They are built on the formatter of ICU4C's settings (NumberOptionsFormatter), which stays public as the lower layer. Each
// is checked against ICU4C's NumberFormatter with the settings that write the same digits (Verification/formatter-cases.txt).

import ICU4S

/// A formatter of the lower layer, shared by the copies of a small formatter.
package final class NumberFormatterBox: Sendable {
    package let value: NumberOptionsFormatter
    package init(_ value: NumberOptionsFormatter) { self.value = value }
}

/// Writes a number with the symbols and the digits of a locale: "1,234.50", "-0,5". ICU4X's DecimalFormatter.
public struct DecimalFormatter: Sendable {
    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter) { storage = NumberFormatterBox(base) }

    /// The number as it is, with its sign and the zeros it shows.
    public func format(_ number: DecimalNumber) -> String { base.format(number) }
}

/// Writes a number as a percentage: "12,345.67%". The number is not multiplied by 100. ICU4X's PercentFormatter.
public struct PercentFormatter: Sendable {
    public enum Display: Sendable, Hashable {
        /// The sign that the number has: "5%", "-5%".
        case standard
        /// With the approximately sign of the locale: "~5%".
        case approximate
        /// A plus or minus sign for every number: "+5%", "+0%", "-5%".
        case explicitSign
    }

    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter, display: Display) {
        storage = NumberFormatterBox(base)
        self.display = display
    }
    public let display: Display

    public func format(_ number: DecimalNumber) -> String {
        switch display {
        case .standard: return base.format(number)
        case .approximate: return base.format(number, approximately: true)
        case .explicitSign: return base.format(number.sign == .negative ? number : number.withSign(.positive))
        }
    }
}

/// Writes a number in scientific notation, with the digits that it shows: 1.50 is "1.50E0", 0.00120 "1.20E-3", 1500
/// "1.5E3". `engineering`: the exponent is a multiple of 3 (12345 is "12.345E3").
public struct ScientificFormatter: Sendable {
    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter) { storage = NumberFormatterBox(base) }

    public func format(_ number: DecimalNumber) -> String {
        var copy = base
        copy.convertedPrecision = .significant(min: number.significantDigitsShown, max: number.significantDigitsShown)
        return copy.format(number, asIs: false)
    }
}

/// Writes a number in compact notation: "1.2K", or long "1.2 thousand". The number is rounded as ICU4X and ICU4C do it:
/// to a whole number of the unit, or to 2 significant digits. ICU4X's CompactDecimalFormatter.
public struct CompactDecimalFormatter: Sendable {
    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter) { storage = NumberFormatterBox(base) }

    public func format(_ number: DecimalNumber) -> String { base.format(number, asIs: false) }
}

extension DecimalNumber {
    /// The number with another sign.
    public func withSign(_ sign: Sign) -> DecimalNumber {
        var copy = self
        copy.sign = sign
        return copy
    }

    /// The digits from the highest that is not 0 down to the lowest that is not 0, or to the lowest shown after the
    /// decimal point: 3 for "1.50", 2 for "1500", 1 for "0".
    var significantDigitsShown: Int {
        if isZero { return 1 }
        let lowest = shownMagnitudes.lowerBound < 0 ? Swift.min(nonzeroMagnitudeEnd, shownMagnitudes.lowerBound) : nonzeroMagnitudeEnd
        return nonzeroMagnitudeStart - lowest + 1
    }
}

extension NumberFormat {
    // The functions with `in locale:` take a locale that the code names; with `inLocaleIdentifier:`, one that is known
    // only at run time (see the note in NumberFormat.swift).

    /// A formatter of numbers, with groups as `grouping` says (the default: as the locale has them).
    public func decimalFormatter(grouping: NumberGrouping = .auto, in locale: LocaleIdentifier) -> DecimalFormatter {
        DecimalFormatter(base: resolve(decimalOptions(grouping), String(cString: locale.identifier)))
    }

    public func decimalFormatter(grouping: NumberGrouping = .auto, inLocaleIdentifier identifier: String) -> DecimalFormatter {
        DecimalFormatter(base: resolve(decimalOptions(grouping), identifier))
    }

    /// A formatter of percentages.
    public func percentFormatter(display: PercentFormatter.Display = .standard, in locale: LocaleIdentifier) -> PercentFormatter {
        PercentFormatter(base: resolve(percentOptions(), String(cString: locale.identifier)), display: display)
    }

    public func percentFormatter(display: PercentFormatter.Display = .standard, inLocaleIdentifier identifier: String) -> PercentFormatter {
        PercentFormatter(base: resolve(percentOptions(), identifier), display: display)
    }

    /// A formatter of numbers in scientific notation.
    public func scientificFormatter(engineering: Bool = false, in locale: LocaleIdentifier) -> ScientificFormatter {
        ScientificFormatter(base: resolve(scientificOptions(engineering), String(cString: locale.identifier)))
    }

    public func scientificFormatter(engineering: Bool = false, inLocaleIdentifier identifier: String) -> ScientificFormatter {
        ScientificFormatter(base: resolve(scientificOptions(engineering), identifier))
    }

    func decimalOptions(_ grouping: NumberGrouping) -> NumberOptions {
        var options = NumberOptions()
        options.precision = .unlimited
        options.grouping = grouping
        return options
    }

    func percentOptions() -> NumberOptions {
        var options = NumberOptions()
        options.precision = .unlimited
        options.unit = .percent
        return options
    }

    func scientificOptions(_ engineering: Bool) -> NumberOptions {
        var options = NumberOptions()
        options.notation = .scientific(engineering: engineering)
        return options
    }
}

extension CompactNumberFormat {
    /// A formatter of numbers in compact notation: short ("1.2K") or long ("1.2 thousand").
    public func compactDecimalFormatter(long: Bool = false, in locale: LocaleIdentifier) -> CompactDecimalFormatter {
        CompactDecimalFormatter(base: resolve(compactOptions(long), String(cString: locale.identifier)))
    }

    public func compactDecimalFormatter(long: Bool = false, inLocaleIdentifier identifier: String) -> CompactDecimalFormatter {
        CompactDecimalFormatter(base: resolve(compactOptions(long), identifier))
    }

    func compactOptions(_ long: Bool) -> NumberOptions {
        var options = NumberOptions()
        options.notation = .compact(long: long)
        return options
    }
}

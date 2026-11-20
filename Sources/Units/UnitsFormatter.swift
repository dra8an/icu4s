// The small formatter of a number with a unit (decision 109), as ICU4X's UnitsFormatter: the caller rounds and pads the
// number (DecimalNumber), and the formatter writes it as it is, with the pattern of the unit for its plural form ("1.00
// meters"). Built on the formatter of ICU4C's settings (ICUNumberFormatter), the lower layer.

import ICU4S
import Numbers

/// Writes a number with a unit: "5 m", "5m", "5 meters".
public struct UnitsFormatter: Sendable {
    public enum Width: Sendable, Hashable {
        /// "5 meters".
        case long
        /// "5 m". The default.
        case short
        /// "5m".
        case narrow
    }

    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// ICUNumberFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: ICUNumberFormatter { storage.value }

    init(base: ICUNumberFormatter) { storage = NumberFormatterBox(base) }

    public func format(_ number: DecimalNumber) -> String { base.format(number) }
}

extension UnitFormat {
    /// A formatter of numbers with a unit that the code names (`.meter`).
    public func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, in locale: ICULocale) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), String(cString: locale.identifier)))
    }

    public func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), identifier))
    }

    /// A formatter of numbers with a unit that is known only at run time ("meter", "kilometer-per-hour").
    public func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, in locale: ICULocale) -> UnitsFormatter {
        UnitsFormatter(base: resolve(unitIdentifier, unitsOptions(width), String(cString: locale.identifier)))
    }

    public func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
        UnitsFormatter(base: resolve(unitIdentifier, unitsOptions(width), identifier))
    }

    func unitsOptions(_ width: UnitsFormatter.Width) -> NumberOptions {
        var options = NumberOptions()
        options.precision = .unlimited
        options.currencyWidth = width == .short ? .short : width == .narrow ? .narrow : .fullName
        return options
    }
}

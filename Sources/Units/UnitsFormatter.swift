// The small formatter of a number with a unit (decision 109), as ICU4X's UnitsFormatter: the caller rounds and pads the
// number (DecimalNumber), and the formatter writes it as it is, with the pattern of the unit for its plural form ("1.00
// meters"). Built on the formatter of ICU4C's settings (ICUNumberFormatter), the lower layer.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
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

    /// The unit, as the caller gave it ("meter").
    public let unit: String

    init(base: ICUNumberFormatter, unit: String) {
        storage = NumberFormatterBox(base)
        self.unit = unit
    }

    /// Whether the data has all that the full data has for the locale and the unit. A unit that the data does not have
    /// is written with its identifier ("5 parsec").
    public var isComplete: Bool { base.isComplete && base.missing.isEmpty }

    public func format(_ number: DecimalNumber) -> String {
        let text = base.format(number)
        return base.missing.isEmpty ? text : text + " " + unit
    }
}

extension UnitFormat {
    /// A formatter of numbers with a unit that the code names (`.meter`).
    public func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, in locale: ICULocale) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), String(cString: locale.identifier)), unit: String(cString: unit.identifier))
    }

    public func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), identifier), unit: String(cString: unit.identifier))
    }

    /// A formatter of numbers with a unit that is known only at run time ("meter", "kilometer-per-hour").
    public func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, in locale: ICULocale) -> UnitsFormatter {
        UnitsFormatter(base: resolve(unitIdentifier, unitsOptions(width), String(cString: locale.identifier)), unit: unitIdentifier)
    }

    public func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
        UnitsFormatter(base: resolve(unitIdentifier, unitsOptions(width), identifier), unit: unitIdentifier)
    }

    func unitsOptions(_ width: UnitsFormatter.Width) -> NumberOptions {
        var options = NumberOptions()
        options.precision = .unlimited
        options.currencyWidth = width == .short ? .short : width == .narrow ? .narrow : .fullName
        return options
    }
}

// One form of each initializer (decision 112; see Numbers/FormatterInitializers.swift): the unit and the locale as
// strings, known at run time or not, or as values that the code names (`.meter`, `.de`).
extension UnitsFormatter {
    @_alwaysEmitIntoClient
    public init(unit: String, width: Width = .short, locale: String) {
        self = UnitFormat.tables.unitsFormatter(unitIdentifier: unit, width: width, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: String, width: Width = .short, locale: ICULocale) {
        self = UnitFormat.tables.unitsFormatter(unitIdentifier: unit, width: width, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: String, width: Width = .short, locale: Locale) {
        self.init(unit: unit, width: width, locale: locale.identifier(.bcp47))
    }

    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, width: Width = .short, locale: String) {
        self = UnitFormat.tables.unitsFormatter(unit: unit, width: width, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, width: Width = .short, locale: ICULocale) {
        self = UnitFormat.tables.unitsFormatter(unit: unit, width: width, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, width: Width = .short, locale: Locale) {
        self.init(unit: unit, width: width, locale: locale.identifier(.bcp47))
    }
}

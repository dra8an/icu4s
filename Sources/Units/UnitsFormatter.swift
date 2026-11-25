// The small formatter of a number with a unit (decision 109), as ICU4X's UnitsFormatter: the caller rounds and pads the
// number (DecimalNumber), and the formatter writes it as it is, with the pattern of the unit for its plural form ("1.00
// meters"). Built on the formatter of ICU4C's settings (NumberOptionsFormatter), the lower layer.

import Core
import Numbers
import NumberSkeletons

/// Writes a number with a unit: "5 m", "5m", "5 meters".
public struct UnitsFormatter: Sendable {
    /// How the unit is written.
    public enum Width: Sendable, Hashable {
        /// "5 meters".
        case long
        /// "5 m". The default.
        case short
        /// "5m".
        case narrow
    }

    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    /// The unit, as the caller gave it ("meter").
    public let unit: String

    init(base: NumberOptionsFormatter, unit: String) {
        // `format` writes a DecimalNumber as it is: the setting is made once here (S2, 2026-11-24: the lower layer
        // copied itself on every call to set it).
        var asIs = base
        asIs.writesAsIs = true
        storage = NumberFormatterBox(asIs)
        self.unit = unit
    }

    /// Whether the data has all that the full data has for the locale and the unit. A unit that the data does not have
    /// is written with its identifier ("5 parsec").
    package var isComplete: Bool { base.isComplete && base.missing.isEmpty }

    /// The text of a number of the unit: "5 m". A unit that the data does not have is written with its identifier.
    public func format(_ number: DecimalNumber) -> String {
        let text = storage.value.format(number)
        return storage.value.missing.isEmpty ? text : text + " " + unit
    }
}

extension UnitFormat {
    /// A formatter of numbers with a unit that the code names (`.meter`).
    @usableFromInline
    package func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, in locale: LocaleIdentifier) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), String(cString: locale.identifier)), unit: String(cString: unit.identifier))
    }

    /// A formatter of numbers with a unit that the code names, in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func unitsFormatter(unit: UnitIdentifier, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
        UnitsFormatter(base: resolve(String(cString: unit.identifier), unitsOptions(width), identifier), unit: String(cString: unit.identifier))
    }

    /// A formatter of numbers with a unit that is known only at run time ("meter", "kilometer-per-hour").
    @usableFromInline
    package func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, in locale: LocaleIdentifier) -> UnitsFormatter {
        UnitsFormatter(base: resolve(unitIdentifier, unitsOptions(width), String(cString: locale.identifier)), unit: unitIdentifier)
    }

    /// A formatter of numbers with a unit known only at run time, in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func unitsFormatter(unitIdentifier: String, width: UnitsFormatter.Width = .short, inLocaleIdentifier identifier: String) -> UnitsFormatter {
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
    /// A unit by its identifier ("meter", "kilometer-per-hour") in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(unit: String, width: Width = .short, locale: String) {
        self = UnitFormat.tables.unitsFormatter(unitIdentifier: unit, width: width, inLocaleIdentifier: locale)
    }

    /// A unit by its identifier ("meter") in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(unit: String, width: Width = .short, locale: LocaleIdentifier) {
        self = UnitFormat.tables.unitsFormatter(unitIdentifier: unit, width: width, in: locale)
    }


    /// A unit that the code names (`.meter`): the data tool ships exactly it; in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, width: Width = .short, locale: String) {
        self = UnitFormat.tables.unitsFormatter(unit: unit, width: width, inLocaleIdentifier: locale)
    }

    /// A unit and a locale that the code names (`.meter`, `.de`): the data tool ships exactly their data.
    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, width: Width = .short, locale: LocaleIdentifier) {
        self = UnitFormat.tables.unitsFormatter(unit: unit, width: width, in: locale)
    }

}

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension UnitsFormatter {
    /// The text of a whole number: 5 is "5 m" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 1.5 is "1.5 m" in English.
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

// The plural forms of CLDR. In the core: the formatters name a form (the name of a currency, the pattern of a unit)
// without the rules that choose it (the module Plurals, decision 123).

/// The 6 categories of CLDR. A language has some of them; every language has "other".
public enum PluralCategory: String, Sendable, CaseIterable {
    /// Zero (Arabic, Welsh, Latvian).
    case zero
    /// One: "1 day" in English.
    case one
    /// Two (Arabic, Hebrew, Slovenian).
    case two
    /// Few: in Russian and Polish 2 to 4, 22 to 24, ...; in Czech 2 to 4.
    case few
    /// Many: in Russian and Polish 0, 5 to 20, 25 to 30, ...; in Arabic 11 to 99.
    case many
    /// Every other number: "2 days" in English.
    case other
}

// Decision 123.
/// What the plural rules look at in a number: the value, and its digits as they are written (ICU4X's PluralOperands). In
/// the core, as plain numbers: a number makes its operands without the rules (the module Plurals).
public struct PluralOperands: Sendable {
    /// The value, without its sign.
    package var n: Double
    /// The digits before the decimal point.
    package var i: UInt64
    /// The count of the digits after the decimal point, with and without the zeros at the end.
    package var v: Int
    package var w: Int
    /// The digits after the decimal point as a number, with and without the zeros at the end.
    package var f: UInt64
    package var t: UInt64
    /// The exponent of a compact notation ("1.2M" has 6).
    package var e: Int

    /// The operands as they are (overnight T4, decision 199): the operands of digits are made in the module PluralDigits,
    /// which only the modules that need them link (Numbers, Plurals), so that an app without plural forms does not carry
    /// that code.
    package init(n: Double, i: UInt64, v: Int, w: Int, f: UInt64, t: UInt64, e: Int) {
        (self.n, self.i, self.v, self.w, self.f, self.t, self.e) = (n, i, v, w, f, t, e)
    }
}

/// A number that has plural operands, so that the plural rules (the module Plurals) can choose its form:
/// `rules.category(for: number)`. ICU4X's `Into<PluralOperands>`.
public protocol PluralOperandsConvertible {
    /// The number's operands for the plural rules.
    var pluralOperands: PluralOperands { get }
}

extension PluralCategory {
    /// The index of the form in `allCases` (zero 0, one 1, two 2, few 3, many 4, other 5), without making that array
    /// (S2, 2026-11-24). Emitted into the modules that use it: a package member of Core would be in every app.
    @_alwaysEmitIntoClient
    package var formIndex: Int {
        switch self {
        case .zero: 0
        case .one: 1
        case .two: 2
        case .few: 3
        case .many: 4
        case .other: 5
        }
    }
}

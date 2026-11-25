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

    /// The value of digits and the power of 10 of the last one, as a Double, correctly rounded as parsing their text
    /// gives it. With at most 15 digits and a power of 10 from -22 to 22, both numbers are exact in a Double and one
    /// multiplication or division rounds correctly (Clinger's fast path); else the text is parsed (S2, 2026-11-24: it
    /// was parsed for every number).
    static func value(_ digits: UnsafeBufferPointer<UInt8>, _ scale: Int) -> Double {
        if digits.isEmpty { return 0 }
        if digits.count <= 15 && scale >= -22 && scale <= 22 {
            var m: UInt64 = 0
            for d in digits { m = m * 10 + UInt64(d) }
            var power = 1.0
            for _ in 0..<abs(scale) { power *= 10 }
            return scale >= 0 ? Double(m) * power : Double(m) / power
        }
        return Double(String(decoding: digits.map { $0 + 48 }, as: UTF8.self) + "e\(scale)") ?? 0
    }

    /// From the digits of a number, the most significant first, and the power of 10 of the last digit.
    /// `visibleFraction`: the digits after the decimal point that the text of the number shows. The digits are read in
    /// place (S2, 2026-11-24: the caller made an array of them for every number).
    package init(digits: UnsafeBufferPointer<UInt8>, scale: Int, visibleFraction: Int, exponent: Int = 0) {
        n = PluralOperands.value(digits, scale)
        func digit(_ magnitude: Int) -> UInt64 {
            let index = digits.count - 1 - (magnitude - scale)
            return index >= 0 && index < digits.count ? UInt64(digits[index]) : 0
        }
        // As ICU4C: at most 18 digits before the decimal point.
        i = 0
        var magnitude = min(scale + digits.count - 1, 17)
        while magnitude >= 0 {
            i = i * 10 + digit(magnitude)
            magnitude -= 1
        }
        v = max(visibleFraction, 0)
        w = digits.isEmpty ? 0 : max(0, -scale)
        f = 0
        magnitude = -1
        while magnitude >= -v, f <= 1_000_000_000_000_000_000 {
            f = f * 10 + digit(magnitude)
            magnitude -= 1
        }
        t = f
        while t > 0 && t % 10 == 0 { t /= 10 }
        e = exponent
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

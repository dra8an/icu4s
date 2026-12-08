// A decimal number as a value that the caller rounds and pads, and that the formatters write as it is: ICU4X's Decimal
// (utils/fixed_decimal, version 2.4.0; decision 109). The digits are exact: 0.15 rounded to one digit after the decimal
// point is 0.2, not the 0.1 that the binary value of 0.15 would give. The value keeps the zeros it shows: "1.50" has 2
// digits after the decimal point, and plural rules see them ("1.50 dollars", not "1.5 dollar").
//
// A position is a power of 10: 0 is the ones, 2 the hundreds, -2 the hundredths.

import Core
import NumberingSystems

/// A decimal number with the zeros that it shows.
public struct DecimalNumber: Sendable, Hashable, CustomStringConvertible, LosslessStringConvertible {
    /// The sign of a number: none (no sign is shown for it), negative ("-5", also "-0"), or positive ("+5").
    public enum Sign: Sendable, Hashable {
        /// No sign is shown: "5".
        case none
        /// Negative: "-5", also "-0".
        case negative
        /// A plus sign is shown: "+5".
        case positive
    }

    /// The multiples that a rounding may give at its position. ICU4X's RoundingIncrement.
    public enum RoundingIncrement: Sendable, Hashable {
        /// Any digit. The default.
        case multiplesOf1
        /// 0, 2, 4, 6 or 8 at the position.
        case multiplesOf2
        /// 0 or 5 at the position.
        case multiplesOf5
        /// 00, 25, 50 or 75 at the position and the one above it: 0.264 expanded at -2 is 0.50.
        case multiplesOf25
    }

    /// How exact a Double is, to make a decimal number of it. ICU4X's FloatPrecision.
    public enum FloatPrecision: Sendable, Hashable {
        /// The Double is a whole number; it is not a decimal number if it has a fraction.
        case integer
        /// The number to this position: rounded (half to even), or padded with zeros.
        case magnitude(Int)
        /// The number with this many significant digits: rounded (half to even), or padded with zeros.
        case significant(Int)
        /// The fewest digits that give the same Double back: 0.1 is "0.1".
        case roundTrip
    }

    @usableFromInline
    package private(set) var quantity: DecimalQuantity

    package init(quantity: DecimalQuantity) {
        self.quantity = quantity
    }

    /// A whole number.
    public init<T: BinaryInteger>(_ value: T) {
        if let small = Int(exactly: value) {
            quantity = DecimalQuantity(small)
        } else {
            quantity = DecimalQuantity(decimal: String(value))!
        }
    }

    /// A number in decimal notation: "-12.50", "+5", "0042", "1.5e3". The zeros that it has at both ends are shown.
    /// nil when the text is not a number of this form.
    public init?(_ text: String) {
        var bytes = Array(text.utf8)
        var plus = false
        if bytes.first == UInt8(ascii: "+") { plus = true }
        if bytes.first == UInt8(ascii: "+") || bytes.first == UInt8(ascii: "-") { bytes.removeFirst() }
        // Only digits, one decimal point and an exponent: no "NaN", no "Infinity".
        guard let first = bytes.first, first == UInt8(ascii: ".") || (48...57).contains(first) else { return nil }
        guard var quantity = DecimalQuantity(decimal: text), !quantity.isNaN, !quantity.isInfinite else { return nil }
        // The digits as written, before and after the decimal point, and the exponent.
        let mantissa = bytes.prefix { $0 != UInt8(ascii: "e") && $0 != UInt8(ascii: "E") }
        var exponent = 0
        if mantissa.count < bytes.count {
            guard let value = decimalInteger(bytes[(mantissa.count + 1)...]) else { return nil }
            exponent = value
        }
        let point = mantissa.firstIndex(of: UInt8(ascii: ".")) ?? mantissa.endIndex
        let integerDigits = mantissa.distance(from: mantissa.startIndex, to: point)
        let fractionDigits = point == mantissa.endIndex ? 0 : mantissa.distance(from: point, to: mantissa.endIndex) - 1
        quantity.minInteger = max(0, integerDigits + exponent)
        quantity.minFraction = max(0, fractionDigits - exponent)
        quantity.plusSign = plus
        self.quantity = quantity
    }

    /// A Double with the digits that `precision` says; nil for "not a number", for an infinity, and for a Double that
    /// is not a whole number with `.integer`.
    public init?(_ value: Double, precision: FloatPrecision = .roundTrip) {
        guard value.isFinite else { return nil }
        quantity = DecimalQuantity(value)
        switch precision {
        case .roundTrip:
            break
        case .integer:
            guard value.rounded(.towardZero) == value else { return nil }
        case .magnitude(let position):
            round(at: position)
        case .significant(let count):
            guard count > 0 else { return nil }
            let top = quantity.isZeroish ? 0 : quantity.magnitude
            round(at: top - count + 1)
        }
    }

    // ------------------------------------------------------------ what the number is

    /// The sign that the number shows.
    public var sign: Sign {
        get { quantity.isNegative ? .negative : quantity.plusSign ? .positive : .none }
        set {
            quantity.isNegative = newValue == .negative
            quantity.plusSign = newValue == .positive
        }
    }

    /// Whether the number is 0 (also "-0" and "0.00").
    public var isZero: Bool { quantity.isZeroish }

    /// The digit at a position: 0 where the number has none.
    public func digit(at position: Int) -> UInt8 { quantity.digit(position) }

    /// The position of the highest digit that is not 0; 0 for the number 0.
    public var nonzeroMagnitudeStart: Int { quantity.isZeroish ? 0 : quantity.magnitude }

    /// The position of the lowest digit that is not 0; 0 for the number 0.
    public var nonzeroMagnitudeEnd: Int { quantity.isZeroish ? 0 : quantity.scale }

    /// The positions that the number shows, from the highest to the lowest: "0042.50" is 3...-2 (as `ClosedRange`,
    /// lowest first: -2...3).
    public var shownMagnitudes: ClosedRange<Int> {
        let upper = Swift.max(quantity.upperDisplayMagnitude, 0)
        let lower = Swift.min(quantity.lowerDisplayMagnitude, 0)
        return lower...upper
    }

    // ------------------------------------------------------------ rounding

    /// Rounds the number at a position, and shows the zeros down to it (and up to it): 1.25 at -1 is "1.2" (half to
    /// even), 1 at -2 is "1.00", 99.999 truncated at 4 is "0000". `increment`: the digit at the position is a multiple of it (5: 1.27 at -1 is "1.5").
    /// Returns false, and leaves the number as it is, when the mode is `.unnecessary` and the number would have to
    /// be rounded (1.25 at -1); else true.
    @discardableResult
    public mutating func round(at position: Int, mode: RoundingMode = .halfEven, increment: RoundingIncrement = .multiplesOf1) -> Bool {
        // .unnecessary marks the quantity inexact where it would round, for the formatter, which then writes no text;
        // a number keeps no such mark (the code review of 2026-11-29: it stuck, and no formatter wrote the number).
        let before = mode == .unnecessary ? quantity : nil
        let upper = shownMagnitudes.upperBound
        switch increment {
        case .multiplesOf1: quantity.round(toMagnitude: position, mode)
        case .multiplesOf5: quantity.round(toMagnitude: position, mode, nickel: true)
        case .multiplesOf2: quantity.round(toIncrement: 2, magnitude: position, mode)
        case .multiplesOf25: quantity.round(toIncrement: 25, magnitude: position, mode)
        }
        if let before, quantity.isInexact {
            quantity = before
            return false
        }
        quantity.minFraction = Swift.max(0, -position)
        // As ICU4X: the number shows the digits up to the position (-99.999 rounded up at 4 is "-0000"), and the zeros up
        // to where it showed digits before (ICU4X keeps its upper magnitude: 574.6 rounded to 0 at 2 in steps of 25 is
        // "000"; found by the ICU4X oracle, overnight T28). Only a result of 0 has fewer digits than before.
        quantity.minInteger = Swift.max(quantity.minInteger, position)
        if quantity.isZeroish && upper >= 1 { quantity.minInteger = Swift.max(quantity.minInteger, upper + 1) }
        return true
    }

    /// The number rounded at a position (see `round(at:mode:increment:)`); with `.unnecessary`, the number as it is
    /// when it would have to be rounded.
    public func rounded(at position: Int, mode: RoundingMode = .halfEven, increment: RoundingIncrement = .multiplesOf1) -> DecimalNumber {
        var copy = self
        copy.round(at: position, mode: mode, increment: increment)
        return copy
    }

    // ------------------------------------------------------------ zeros and positions

    /// Multiplies the number by a power of 10: 4235970 by -3 is "4235.970". The shown zeros move with the digits.
    public mutating func multiplyPow10(_ delta: Int) {
        let lower = Swift.min(-quantity.minFraction, 0)
        // ICU4X's upper magnitude: the shown zeros before the number move with it, the 0 before the point of a number
        // below 1 too (0.5 × 10² is "050", as ICU4X; found by the ICU4X oracle, overnight T28).
        let upper = Swift.max(quantity.minInteger - 1, 0)
        let shifted = delta > 0 ? upper + delta : Swift.max(0, upper + delta)
        quantity.adjustMagnitude(delta)
        quantity.minFraction = Swift.max(0, -(lower + delta))
        if shifted > 0 {
            quantity.minInteger = shifted + 1
        } else if quantity.minInteger > 0 {
            quantity.minInteger = Swift.max(0, quantity.minInteger + delta)
        }
    }

    /// A copy with `multiplyPow10(_:)` applied.
    public func multipliedPow10(_ delta: Int) -> DecimalNumber {
        var copy = self
        copy.multiplyPow10(delta)
        return copy
    }

    /// Shows zeros before the number up to this many digits before the decimal point: 42 padded to 4 is "0042". A
    /// smaller count takes such zeros away, never a digit that is not 0. No effect for 0 or less.
    public mutating func padStart(_ position: Int) {
        guard position > 0 else { return }
        quantity.minInteger = position
    }

    /// A copy with `padStart(_:)` applied.
    public func paddedStart(_ position: Int) -> DecimalNumber {
        var copy = self
        copy.padStart(position)
        return copy
    }

    /// Shows zeros after the number down to this (negative) position: 123.456 padded to -6 is "123.456000"; 123.000
    /// padded to 0 is "123". It never takes away a digit that is not 0. No effect for a position above 0.
    public mutating func padEnd(_ position: Int) {
        guard position <= 0 else { return }
        quantity.minFraction = -position
    }

    /// A copy with `padEnd(_:)` applied.
    public func paddedEnd(_ position: Int) -> DecimalNumber {
        var copy = self
        copy.padEnd(position)
        return copy
    }

    /// Takes away the zeros before the number: "0042" is "42", "00.5" is "0.5".
    public mutating func trimStart() { quantity.minInteger = 0 }

    /// A copy with `trimStart()` applied.
    public func trimmedStart() -> DecimalNumber {
        var copy = self
        copy.trimStart()
        return copy
    }

    /// Takes away the zeros after the number: "1.500" is "1.5", "2.00" is "2".
    public mutating func trimEnd() { quantity.minFraction = 0 }

    /// A copy with `trimEnd()` applied.
    public func trimmedEnd() -> DecimalNumber {
        var copy = self
        copy.trimEnd()
        return copy
    }

    /// Takes away the zeros after a whole number: "2.00" is "2", "1.50" stays.
    public mutating func trimEndIfInteger() {
        if quantity.isZeroish || quantity.scale >= 0 { quantity.minFraction = 0 }
    }

    /// A copy with `trimEndIfInteger()` applied.
    public func trimmedEndIfInteger() -> DecimalNumber {
        var copy = self
        copy.trimEndIfInteger()
        return copy
    }

    /// Keeps the digits below a position and shows zeros up to it: 4235.970 with 5 is "04235.970", with 2 "35.970",
    /// with 0 "0.970", with -2 "0.000".
    public mutating func setMaxPosition(_ position: Int) {
        let lower = Swift.min(-quantity.minFraction, 0)
        quantity.applyMaxInteger(position)
        quantity.wasCutToZero = false   // the number is now the cut one (ICU4X's set_max_position)
        quantity.minInteger = Swift.max(position, 0)
        quantity.minFraction = Swift.max(0, -lower, -position)
    }

    /// A copy with `setMaxPosition(_:)` applied.
    public func withMaxPosition(_ position: Int) -> DecimalNumber {
        var copy = self
        copy.setMaxPosition(position)
        return copy
    }

    /// Sets the sign as a display of signs says: `.always` gives "+5" and "+0", `.exceptZero` gives "+5" and "0",
    /// `.never` no sign, `.negative` no sign for "-0", `.auto` the minus sign only. The accounting forms are as the
    /// forms that they are made from.
    public mutating func applySignDisplay(_ display: SignDisplay) {
        let negative = quantity.isNegative
        switch display {
        case .auto, .accounting:
            sign = negative ? .negative : .none
        case .always, .accountingAlways:
            sign = negative ? .negative : .positive
        case .never:
            sign = .none
        case .exceptZero, .accountingExceptZero:
            sign = isZero ? .none : negative ? .negative : .positive
        case .negative, .accountingNegative:
            sign = negative && !isZero ? .negative : .none
        }
    }

    /// A copy with `applySignDisplay(_:)` applied.
    public func withSignDisplay(_ display: SignDisplay) -> DecimalNumber {
        var copy = self
        copy.applySignDisplay(display)
        return copy
    }

    // ------------------------------------------------------------ text

    /// The number in ASCII, with its sign and its shown zeros: "-0042.50".
    public var description: String {
        let range = shownMagnitudes
        var text = sign == .negative ? "-" : sign == .positive ? "+" : ""
        for position in range.reversed() {
            if position == -1 { text += "." }
            text += String(quantity.digit(position))
        }
        return text
    }

    public static func == (lhs: DecimalNumber, rhs: DecimalNumber) -> Bool {
        // The same as comparing the descriptions, without making them (S2, 2026-11-24): the sign gives the first
        // character; then each shown position from the highest gives its digit, with "." before the position -1.
        guard lhs.sign == rhs.sign else { return false }
        let a = lhs.shownMagnitudes, b = rhs.shownMagnitudes
        guard a.count == b.count else { return false }
        var p = a.upperBound, q = b.upperBound
        while p >= a.lowerBound {
            if (p == -1) != (q == -1) || lhs.quantity.digit(p) != rhs.quantity.digit(q) { return false }
            p -= 1
            q -= 1
        }
        return true
    }

    public func hash(into hasher: inout Hasher) { hasher.combine(description) }
}

extension DecimalNumber: PluralOperandsConvertible {
    /// What the plural rules look at in the number as it is shown: "1.0" has a visible fraction, "1" has none.
    public var pluralOperands: PluralOperands { quantity.pluralOperands() }
}

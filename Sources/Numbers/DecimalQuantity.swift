// A number as decimal digits, for formatting: what ICU4C calls a DecimalQuantity
// (i18n/number_decimalquantity.cpp). Rounding works on these digits, so the result is exact:
// 0.15 with one digit after the decimal point is 0.2 (the half goes to the even digit),
// and not 0.1, which the binary value of 0.15 (0.1499999...) would give.

import Core
import NumberingSystems
import PluralDigits

/// How to round. The names are those of ICU4C.
public enum RoundingMode: Sendable {
    /// To the next number toward positive infinity.
    case ceiling
    /// To the next number toward negative infinity.
    case floor
    /// Toward zero.
    case down
    /// Away from zero.
    case up
    /// To the nearest number; a half goes to the even digit. The default.
    case halfEven
    /// To the nearest number; a half goes to the odd digit.
    case halfOdd
    /// To the nearest number; a half goes toward zero.
    case halfDown
    /// To the nearest number; a half goes away from zero.
    case halfUp
    /// To the nearest number; a half goes toward positive infinity.
    case halfCeiling
    /// To the nearest number; a half goes toward negative infinity.
    case halfFloor
    /// No rounding: a number that would have to be rounded is not written (the formatter gives no text: an empty
    /// String, nil from `format(decimal:)`), as ICU4C's UNUM_ROUND_UNNECESSARY. A number with no more digits than the
    /// precision allows is written as it is. `DecimalNumber.round(at:mode:increment:)` leaves such a number as it is
    /// and returns false.
    case unnecessary
}

@usableFromInline
package struct DecimalQuantity: Sendable {
    /// The digits, the least significant first, with no zero at either end. Empty: the value is zero.
    private(set) var digits: [UInt8] = []
    /// The power of 10 of the least significant digit. 0 for the value zero.
    private(set) var scale = 0
    package var isNegative = false
    /// A plus sign (DecimalNumber's sign `.positive`): the formatter writes it as with the sign display `.always`.
    package var plusSign = false
    /// True when `applyMaxInteger` cut a number that was not zero to zero: its sign is still shown as for a number that
    /// is not zero (ICU4C chooses the sign before it applies the integer width: 1 with integer-width-trunc and
    /// sign-except-zero is "+0").
    package var wasCutToZero = false
    /// True when a rounding with the mode `unnecessary` had to drop digits that were not zero: the number cannot be
    /// written (ICU4C's U_FORMAT_INEXACT_ERROR).
    package var isInexact = false
    package var isInfinite = false
    package var isNaN = false
    /// The fewest digits to show before and after the decimal point.
    @usableFromInline
    package var minInteger = 0
    package var minFraction = 0
    /// The exponent that a notation took out of the number (scientific, compact), for the plural rules.
    @usableFromInline
    package var exponent = 0

    package var precision: Int { digits.count }
    package var isZeroish: Bool { digits.isEmpty }
    /// The power of 10 of the most significant digit. Only for a value that is not zero.
    package var magnitude: Int { scale + digits.count - 1 }

    private func digit(atPosition position: Int) -> UInt8 {
        position >= 0 && position < digits.count ? digits[position] : 0
    }

    /// The digit at a power of 10: 0 where the number has none.
    package func digit(_ magnitude: Int) -> UInt8 { digit(atPosition: magnitude - scale) }

    /// The highest and the lowest power of 10 to show.
    package var upperDisplayMagnitude: Int { max(minInteger, scale + digits.count) - 1 }
    package var lowerDisplayMagnitude: Int { min(-minFraction, scale) }

    package init() {}

    package init(_ value: Int) {
        isNegative = value < 0
        var left = value.magnitude
        while left > 0 {
            digits.append(UInt8(left % 10))
            left /= 10
        }
        compact()
    }

    /// The shortest decimal digits that give this value back, as ICU4C takes them.
    package init(_ value: Double) {
        isNegative = value.sign == .minus
        // NaN keeps its sign, as in ICU4C ("-NaN" with the sign display auto).
        if value.isNaN { isNaN = true; return }
        if value.isInfinite { isInfinite = true; return }
        if value == 0 { return }
        // The description of a Double in Swift is these digits: "123.456", "1e-05", "1.5e+20".
        // The text read in place (most are small strings, kept without memory of their own: S2, 2026-11-24).
        // `description`, not "\(...)": the interpolation builds its text by appending (overnight T31; the way of
        // swift-foundation PR 2515).
        let text = value.magnitude.description
        guard let (digits, scale) = text.utf8.withContiguousStorageIfAvailable({ DecimalQuantity.mantissa($0) })
                ?? Array(text.utf8).withUnsafeBufferPointer({ DecimalQuantity.mantissa($0) }) else { return }
        (self.digits, self.scale) = (digits, scale)
        compact()
    }

    /// A number in decimal notation: "-12.50", "1e-7". nil when the text is not a number.
    package init?(decimal text: String) {
        // The bytes read in place (S2, 2026-11-24: the text, its mantissa and the digits were each made into an array).
        guard let read = text.utf8.withContiguousStorageIfAvailable({ DecimalQuantity.read($0) }) ?? Array(text.utf8).withUnsafeBufferPointer({ DecimalQuantity.read($0) }) else {
            return nil
        }
        switch read {
        case .nan: isNaN = true
        case .infinity(let negative): (isInfinite, isNegative) = (true, negative)
        case .number(let negative, let digits, let scale):
            (isNegative, self.digits, self.scale) = (negative, digits, scale)
            compact()
        }
    }

    /// What a decimal text says: a number (its sign, its digits from the last, the power of 10 of the last), NaN or an
    /// infinity.
    private enum Read {
        case number(negative: Bool, digits: [UInt8], scale: Int)
        case nan
        case infinity(negative: Bool)
    }

    /// Reads "[+-]digits[.digits][e[+-]digits]", "NaN", "Infinity" and "inf"; nil for any other text.
    private static func read(_ all: UnsafeBufferPointer<UInt8>) -> Read? {
        var start = 0, negative = false
        if let first = all.first, first == UInt8(ascii: "-") || first == UInt8(ascii: "+") { (start, negative) = (1, first == UInt8(ascii: "-")) }
        let bytes = UnsafeBufferPointer(rebasing: all[start...])
        func isText(_ word: StaticString) -> Bool {
            bytes.count == word.utf8CodeUnitCount && (bytes.isEmpty || memcmp(bytes.baseAddress!, word.utf8Start, bytes.count) == 0)
        }
        if isText("NaN") { return .nan }
        if isText("Infinity") || isText("inf") { return .infinity(negative: negative) }
        guard let (digits, scale) = mantissa(bytes) else { return nil }
        return .number(negative: negative, digits: digits, scale: scale)
    }

    /// Reads "digits[.digits][e[+-]digits]": the digits from the last, written once, and the power of 10 of the last.
    /// nil when the text is not of this form.
    private static func mantissa(_ bytes: UnsafeBufferPointer<UInt8>) -> (digits: [UInt8], scale: Int)? {
        var end = 0, count = 0, fraction = 0, seenPoint = false
        while end < bytes.count {
            let byte = bytes[end]
            if byte >= 48 && byte <= 57 {
                count += 1
                if seenPoint { fraction += 1 }
            } else if byte == UInt8(ascii: "."), !seenPoint {
                seenPoint = true
            } else if byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E") {
                break
            } else {
                return nil
            }
            end += 1
        }
        guard count > 0 else { return nil }
        var exponent = 0
        if end < bytes.count {
            guard let value = decimalInteger(Array(bytes[(end + 1)...])[...]) else { return nil }
            exponent = value
        }
        var digits: [UInt8] = []
        digits.reserveCapacity(count)
        var k = end
        while k > 0 {
            k -= 1
            if bytes[k] != UInt8(ascii: ".") { digits.append(bytes[k] - 48) }
        }
        return (digits, exponent - fraction)
    }

    /// Takes the zeros away from both ends. The value zero has no digits and the scale 0.
    private mutating func compact() {
        while let last = digits.last, last == 0 { digits.removeLast() }
        var zeros = 0
        while zeros < digits.count, digits[zeros] == 0 { zeros += 1 }
        if zeros > 0 {
            digits.removeFirst(zeros)
            scale += zeros
        }
        if digits.isEmpty { scale = 0 }
    }

    /// Multiplies by a power of 10.
    package mutating func adjustMagnitude(_ delta: Int) {
        if !digits.isEmpty { scale += delta }
    }

    /// Takes away the lowest digits.
    private mutating func shiftRight(_ count: Int) {
        digits.removeFirst(min(count, digits.count))
        scale += count
    }

    private mutating func setLowestDigit(_ digit: UInt8) {
        if digits.isEmpty { digits.append(digit) } else { digits[0] = digit }
    }

    /// Keeps at most this many digits before the decimal point: the higher ones are cut off (12345 with 3 is 345).
    package mutating func applyMaxInteger(_ maximum: Int) {
        guard !digits.isEmpty else { return }
        if maximum <= scale {
            digits = []
            scale = 0
            wasCutToZero = true
            return
        }
        if maximum <= magnitude {
            digits.removeLast(magnitude - maximum + 1)
            compact()
            wasCutToZero = digits.isEmpty
        }
    }

    private enum Section { case lower, midpoint, upper }

    /// True to round toward zero (getRoundingDirection of ICU4C).
    private static func roundsDown(_ mode: RoundingMode, isEven: Bool, isNegative: Bool, _ section: Section) -> Bool {
        switch mode {
        case .up: return false
        case .down: return true
        case .ceiling: return isNegative
        case .floor: return !isNegative
        case .halfUp: return section == .lower
        case .halfDown: return section != .upper
        case .halfEven: return section == .lower || (section == .midpoint && isEven)
        case .halfOdd: return section == .lower || (section == .midpoint && !isEven)
        case .halfCeiling: return section == .lower || (section == .midpoint && isNegative)
        case .halfFloor: return section == .lower || (section == .midpoint && !isNegative)
        case .unnecessary: return true   // the caller has marked the number inexact
        }
    }

    /// Rounds to a power of 10: -2 keeps 2 digits after the decimal point. `nickel`: to 5 of that power (0.05).
    package mutating func round(toMagnitude magnitude: Int, _ mode: RoundingMode, nickel: Bool = false) {
        // The digits below this position are rounded away.
        guard magnitude > Int.min / 2 else { return }
        let position = magnitude - scale
        var trailing = digit(atPosition: position)
        if position <= 0 && (!nickel || trailing == 0 || trailing == 5) { return }
        if digits.isEmpty { return }
        let leading = digit(atPosition: position - 1)
        var section: Section
        if nickel && trailing != 2 && trailing != 7 {
            section = trailing < 2 ? .lower : trailing < 5 ? .upper : trailing < 7 ? .lower : .upper
        } else if leading < 5 {
            section = .lower
        } else if leading > 5 {
            section = .upper
        } else {
            section = .midpoint
            var lower = position - 2
            while lower >= 0 {
                if digit(atPosition: lower) != 0 { section = .upper; break }
                lower -= 1
            }
        }
        let isEven = nickel
            ? trailing < 2 || trailing > 7 || (trailing == 2 && section != .upper) || (trailing == 7 && section == .upper)
            : trailing % 2 == 0
        // Digits are kept without zeros at the end, so digits are dropped here that are not all zero.
        if mode == .unnecessary { isInexact = true }
        let down = DecimalQuantity.roundsDown(mode, isEven: isEven, isNegative: isNegative, section)
        if position >= digits.count {
            digits = []
            scale = magnitude
        } else {
            shiftRight(position)
        }
        if nickel {
            if trailing < 5 && down {
                setLowestDigit(0)
                compact()
                return
            } else if trailing >= 5 && !down {
                setLowestDigit(9)
                trailing = 9
            } else {
                setLowestDigit(5)
                return
            }
        }
        if !down {
            if trailing == 9 {
                var nines = 0
                while digit(atPosition: nines) == 9 { nines += 1 }
                shiftRight(nines)
            }
            setLowestDigit(digit(atPosition: 0) + 1)
        }
        compact()
    }

    /// Rounds to a multiple of an increment: 5 at the magnitude -2 is 0.05.
    package mutating func round(toIncrement increment: UInt64, magnitude: Int, _ mode: RoundingMode) {
        guard !digits.isEmpty, increment > 0 else { return }
        // The value divided by the increment, down to 2 digits after the decimal point; a rest that is not zero is one
        // more digit, so the rounding is exact.
        var quotient: [UInt8] = []          // the most significant digit first
        var rest: UInt64 = 0
        var quotientScale = scale - magnitude
        for digit in digits.reversed() {
            let (high, low) = rest.multipliedFullWidth(by: 10)
            precondition(high == 0, "the increment is too large")
            rest = low + UInt64(digit)
            quotient.append(UInt8(rest / increment))
            rest %= increment
        }
        while rest != 0 && quotientScale > -2 {
            rest *= 10
            quotient.append(UInt8(rest / increment))
            rest %= increment
            quotientScale -= 1
        }
        if rest != 0 {
            quotient.append(1)
            quotientScale -= 1
        }
        digits = quotient.reversed()
        scale = quotientScale
        compact()
        round(toMagnitude: 0, mode)
        // Times the increment.
        var carry: UInt64 = 0
        var product: [UInt8] = []
        for digit in digits {
            let value = UInt64(digit) * increment + carry
            product.append(UInt8(value % 10))
            carry = value / 10
        }
        while carry > 0 {
            product.append(UInt8(carry % 10))
            carry /= 10
        }
        let productScale = scale + magnitude
        digits = product
        scale = digits.isEmpty ? 0 : productScale
        compact()
    }

    /// Multiplies by another number, digit by digit: the result is exact.
    package mutating func multiply(by other: DecimalQuantity) {
        guard !isNaN, !isInfinite, !other.isNaN, !other.isInfinite else { return }
        // A zero keeps its sign (ICU4C's multiplyBy returns at once for a zero: -0 with scale/-1 is "-0").
        if digits.isEmpty { return }
        if other.isNegative { isNegative.toggle() }
        if other.digits.isEmpty {
            digits = []
            scale = 0
            return
        }
        var product = [Int](repeating: 0, count: digits.count + other.digits.count)
        for (i, a) in digits.enumerated() {
            var carry = 0
            for (j, b) in other.digits.enumerated() {
                let value = product[i + j] + Int(a) * Int(b) + carry
                product[i + j] = value % 10
                carry = value / 10
            }
            var at = i + other.digits.count
            while carry > 0 {
                let value = product[at] + carry
                product[at] = value % 10
                carry = value / 10
                at += 1
            }
        }
        digits = product.map(UInt8.init)
        scale += other.scale
        compact()
    }

    /// The number without the zeros that it shows before and after its digits: for a notation that moves the digits
    /// (scientific, compact), which has digits of its own.
    @usableFromInline
    package var unpadded: DecimalQuantity {
        var copy = self
        copy.minInteger = 0
        copy.minFraction = 0
        return copy
    }

    /// The same number, as ICU4C's DecimalQuantity::operator== compares them (the digits, the scale, the sign).
    package func hasSameValue(as other: DecimalQuantity) -> Bool {
        digits == other.digits && scale == other.scale && isNegative == other.isNegative && isNaN == other.isNaN && isInfinite == other.isInfinite
    }

    /// The value as a Double, for the plural rules.
    package var doubleValue: Double {
        if isNaN { return .nan }
        if isInfinite { return isNegative ? -.infinity : .infinity }
        if digits.isEmpty { return isNegative ? -0.0 : 0 }
        let text = String(decoding: digits.reversed().map { $0 + 48 }, as: UTF8.self) + "e\(scale)"
        return (isNegative ? -1 : 1) * (Double(text) ?? 0)
    }
}

extension DecimalQuantity {
    /// What the plural rules look at, for the number as it will be written. With an exponent that a notation took
    /// out of the number, the digits are those of the whole number (1.2 with the exponent 6 is 1200000).
    package func pluralOperands() -> PluralOperands {
        // The digits in a buffer on the stack (S2, 2026-11-24: an array for every number).
        let count = isZeroish ? 0 : max(0, magnitude - lowerDisplayMagnitudeOfDigits + 1)
        return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: max(count, 1)) { buffer in
            var magnitude = self.magnitude
            for k in 0..<count {
                buffer[k] = digit(magnitude)
                magnitude -= 1
            }
            return PluralOperands(digits: UnsafeBufferPointer(rebasing: buffer[0..<count]),
                                  scale: (isZeroish ? 0 : lowerDisplayMagnitudeOfDigits) + exponent,
                                  visibleFraction: max(0, -lowerDisplayMagnitude - exponent), exponent: exponent)
        }
    }
}

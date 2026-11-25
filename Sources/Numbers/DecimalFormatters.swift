// The small formatters of a DecimalNumber (decision 109), as ICU4X has them: each one does one thing and loads only its
// own data; the caller rounds and pads the number first (DecimalNumber), and the formatter writes it as it is.
//
// They are made of the writer of the core (NumberWriter, decision 117), as the lower layer's engine is. Each is checked
// against ICU4C's NumberFormatter with the settings that write the same digits (Verification/formatter-cases.txt).

import Core
import NumberingSystems

/// Writes a number with the symbols and the digits of a locale: "1,234.50", "-0,5". ICU4X's DecimalFormatter.
public struct DecimalFormatter: Sendable {
    package let writer: NumberWriter
    package var pluralRanges: String { "" }

    package init(writer: NumberWriter) { self.writer = writer }

    /// The number as it is, with its sign and the zeros it shows.
    public func format(_ number: DecimalNumber) -> String { writer.text(pieces(number.quantity, approximately: false)) }

    package func pieces(_ value: DecimalQuantity, approximately: Bool) -> NumberPieces {
        var value = value
        value.minInteger = max(value.minInteger, 1)
        return writer.pieces(value, approximately: approximately)
    }

    package func assemble(_ pieces: NumberPieces) -> String { writer.assemble(pieces) }
}

/// Writes a number as a percentage: "12,345.67%". The number is not multiplied by 100. ICU4X's PercentFormatter.
public struct PercentFormatter: Sendable {
    /// How the sign is shown.
    public enum Display: Sendable, Hashable {
        /// The sign that the number has: "5%", "-5%".
        case standard
        /// With the approximately sign of the locale: "~5%".
        case approximate
        /// A plus or minus sign for every number: "+5%", "+0%", "-5%".
        case explicitSign
    }

    package let writer: NumberWriter
    /// How the sign is shown.
    public let display: Display
    package var pluralRanges: String { "" }

    package init(writer: NumberWriter, display: Display) {
        self.writer = writer
        self.display = display
    }

    /// The text of a number as a percentage: 12.5 is "12.5%" (the number is not multiplied by 100).
    public func format(_ number: DecimalNumber) -> String {
        switch display {
        case .standard: return writer.text(pieces(number.quantity, approximately: false))
        case .approximate: return writer.text(pieces(number.quantity, approximately: true))
        case .explicitSign: return writer.text(pieces((number.sign == .negative ? number : number.withSign(.positive)).quantity, approximately: false))
        }
    }

    package func pieces(_ value: DecimalQuantity, approximately: Bool) -> NumberPieces {
        var value = value
        value.minInteger = max(value.minInteger, 1)
        return writer.pieces(value, approximately: approximately)
    }

    package func assemble(_ pieces: NumberPieces) -> String { writer.assemble(pieces) }
}

/// Writes a number in scientific notation, with the digits that it shows: 1.50 is "1.50E0", 0.00120 "1.20E-3", 1500
/// "1.5E3". `engineering`: the exponent is a multiple of 3 (12345 is "12.345E3").
public struct ScientificFormatter: Sendable {
    @usableFromInline package let writer: NumberWriter
    @usableFromInline
    let engineering: Bool

    package init(writer: NumberWriter, engineering: Bool) {
        self.writer = writer
        self.engineering = engineering
    }

    /// The text of a number in scientific notation: 1234 is "1.234E3".
    // Emitted into the app that calls it (H2, 2026-11-24): an app that writes no scientific notation does not carry it
    // (2.9 KB of code in every number app; Verification/benchmarks/separable-code.md).
    @_alwaysEmitIntoClient
    public func format(_ number: DecimalNumber) -> String {
        // The notation has its own digits: the zeros that the number shows before and after its digits do not count.
        var value = number.quantity.unpadded
        let shown = number.significantDigitsShown
        let exponent = writer.scientific(&value, interval: engineering ? 3 : 1, requireMinInteger: false, zeroFraction: nil, minExponentDigits: 1,
                                         exponentSign: .auto, round: {
            applyPrecision(.significant(min: shown, max: shown), to: &$0, mode: .halfEven, hideTrailingZerosIfWhole: false)
        })
        value.minInteger = max(value.minInteger, 1)
        var pieces = writer.pieces(value)
        (pieces.exponent, pieces.exponentValue) = (exponent, exponent.isEmpty ? nil : value.exponent)
        return pieces.tooManyDigits ? "" : writer.assemble(pieces)
    }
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
    @usableFromInline
    var significantDigitsShown: Int {
        if isZero { return 1 }
        let lowest = shownMagnitudes.lowerBound < 0 ? Swift.min(nonzeroMagnitudeEnd, shownMagnitudes.lowerBound) : nonzeroMagnitudeEnd
        return nonzeroMagnitudeStart - lowest + 1
    }
}

extension NumberFormat {
    // The functions with `in locale:` take a locale that the code names; with `inLocaleIdentifier:`, one that is known
    // only at run time (the data tool reads which of them the app calls).

    /// A formatter of numbers, with groups as `grouping` says (the default: as the locale has them).
    @usableFromInline
    package func decimalFormatter(grouping: NumberGrouping = .auto, in locale: LocaleIdentifier) -> DecimalFormatter {
        DecimalFormatter(writer: writer(.decimal(grouping), String(cString: locale.identifier)))
    }

    /// A formatter of numbers in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func decimalFormatter(grouping: NumberGrouping = .auto, inLocaleIdentifier identifier: String) -> DecimalFormatter {
        DecimalFormatter(writer: writer(.decimal(grouping), identifier))
    }

    /// A formatter of percentages.
    @usableFromInline
    package func percentFormatter(display: PercentFormatter.Display = .standard, in locale: LocaleIdentifier) -> PercentFormatter {
        PercentFormatter(writer: writer(.percent, String(cString: locale.identifier)), display: display)
    }

    /// A formatter of percentages in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func percentFormatter(display: PercentFormatter.Display = .standard, inLocaleIdentifier identifier: String) -> PercentFormatter {
        PercentFormatter(writer: writer(.percent, identifier), display: display)
    }

    /// A formatter of numbers in scientific notation.
    @usableFromInline
    package func scientificFormatter(engineering: Bool = false, in locale: LocaleIdentifier) -> ScientificFormatter {
        ScientificFormatter(writer: writer(NumberWriterRequest(), String(cString: locale.identifier)), engineering: engineering)
    }

    /// A formatter of numbers in scientific notation in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func scientificFormatter(engineering: Bool = false, inLocaleIdentifier identifier: String) -> ScientificFormatter {
        ScientificFormatter(writer: writer(NumberWriterRequest(), identifier), engineering: engineering)
    }

    /// The writer of numbers in a locale, with the table of numbers.
    package func writer(_ request: consuming NumberWriterRequest, _ locale: String) -> NumberWriter {
        NumberWriter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")), locale: locale, request)
    }
}

extension NumberWriterRequest {
    /// For plain numbers, with the groups of `grouping`.
    package static func decimal(_ grouping: NumberGrouping) -> NumberWriterRequest {
        var request = NumberWriterRequest()
        request.grouping = grouping
        return request
    }

    /// For percentages: the locale's percent pattern.
    package static var percent: NumberWriterRequest {
        var request = NumberWriterRequest()
        request.patternItem = 1
        return request
    }
}

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension DecimalFormatter {
    /// The text of a whole number: 1234 is "1,234" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 1.5 is "1.5", 0.1 is "0.1" in English.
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

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension PercentFormatter {
    /// The text of a whole number: 12 is "12%" (not multiplied by 100) in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 12.5 is "12.5%" in English.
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

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension ScientificFormatter {
    /// The text of a whole number: 1234 is "1.234E3" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 0.00012 is "1.2E-4" in English.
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

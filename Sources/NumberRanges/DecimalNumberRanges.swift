// Ranges of DecimalNumber with the small formatters of decision 109: "3–5", "€3–5", "3–5 meters", "~5". The numbers are
// written as they are (compact notation rounds them); the range follows ICU4C's NumberRangeFormatter, as for
// NumberOptionsFormatter: what both ends have is written once as `collapse` says, and 2 equal numbers give what
// `identityFallback` says.

import CompactNumbers
import Currencies
import ICU4S
import Numbers

// The small formatters write ranges with the range code of every formatter. Their conformances are here, not in their
// own modules: an app that writes no ranges does not carry the code that the conformances keep (decision 118).
extension DecimalFormatter: NumberPiecesWriter {}
extension PercentFormatter: NumberPiecesWriter {}
extension CompactDecimalFormatter: NumberPiecesWriter {}
extension CurrencyFormatter: NumberPiecesWriter {}

extension NumberPiecesWriter {
    /// A range of 2 DecimalNumbers. `asIs`: the formatter writes a number as it is (else it rounds it, as compact
    /// notation does, and the zeros that a number shows do not count).
    func formatRange(_ first: DecimalNumber, _ second: DecimalNumber, asIs: Bool, collapse: RangeCollapse,
                     identityFallback: RangeIdentityFallback) -> String {
        let (a, b) = asIs ? (first.quantity, second.quantity) : (first.quantity.unpadded, second.quantity.unpadded)
        if pieces(a, approximately: false).tooManyDigits || pieces(b, approximately: false).tooManyDigits { return "" }
        // Written as they are, 2 numbers are equal when they are shown the same ("5" and "5.0" are a range, "5–5.0");
        // rounded by the notation, when their values are.
        let equal = asIs ? first == second : a.hasSameValue(as: b)
        return formatRange(a, b, equalBeforeRounding: equal, collapse: collapse, identityFallback: identityFallback)
    }
}

extension DecimalFormatter {
    /// A range of 2 numbers: "3–5", "~5".
    public func formatRange(_ first: DecimalNumber, _ second: DecimalNumber, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        formatRange(first, second, asIs: true, collapse: collapse, identityFallback: identityFallback)
    }
}

extension PercentFormatter {
    /// A range of 2 percentages: "3–5%". The display of the formatter is not used: the range has its own signs.
    public func formatRange(_ first: DecimalNumber, _ second: DecimalNumber, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        formatRange(first, second, asIs: true, collapse: collapse, identityFallback: identityFallback)
    }
}

extension CompactDecimalFormatter {
    /// A range of 2 numbers in compact notation: "3K–5M", "3–5K" (with `collapse: .all`).
    public func formatRange(_ first: DecimalNumber, _ second: DecimalNumber, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        formatRange(first, second, asIs: false, collapse: collapse, identityFallback: identityFallback)
    }
}

extension CurrencyFormatter {
    /// A range of 2 amounts: "€3–5", "3–5 euros".
    public func formatRange(_ first: DecimalNumber, _ second: DecimalNumber, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        formatRange(first, second, asIs: true, collapse: collapse, identityFallback: identityFallback)
    }
}

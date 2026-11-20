// Ranges of numbers: "3–5", "$3–5", "3–5 meters", "~5" (NumberRangeFormatter of ICU4C, numrange_impl.cpp). A product
// of its own: public code stays in an app (decision 74), so an app that formats numbers but no ranges does not carry
// this code. The data (the range pattern in numbers, the plural ranges in plurals) is read by NumberOptionsFormatter.

import ICU4S
import Numbers

/// How a range of numbers writes what both ends have (UNumberRangeCollapse of ICU4C): `auto` the unit and the
/// currency, and an affix of more than one character; `none` nothing; `unit` the unit, the currency and the percent
/// sign; `all` also the exponent and the compact suffix.
public enum RangeCollapse: Sendable { case auto, none, unit, all }

/// What a range of 2 equal numbers gives (UNumberRangeIdentityFallback of ICU4C): `singleValue` "5"; `approximatelyOrSingleValue`
/// "~5" when they were equal only after rounding, else "5"; `approximately` "~5"; `range` "5–5".
public enum RangeIdentityFallback: Sendable { case singleValue, approximatelyOrSingleValue, approximately, range }

extension NumberOptionsFormatter {
    /// A range of 2 numbers: "3–5", "$3–5", "3–5 meters", "~5" (NumberRangeFormatter of ICU4C, with this formatter for
    /// both numbers).
    public func formatRange(_ first: Double, _ second: Double, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        let (a, b) = (DecimalQuantity(first), DecimalQuantity(second))
        // A number with more than 999,999 digits (a large scale): ICU4C gives an error, the library an empty text.
        if pieces(a).tooManyDigits || pieces(b).tooManyDigits { return "" }
        return formatRange(a, b, equalBeforeRounding: first == second, collapse: collapse, identityFallback: identityFallback)
    }

    /// A range of 2 numbers written in decimal notation ("1.5", "1e21"). nil for a text that is not a number.
    public func formatRange(decimal first: String, decimal second: String, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String? {
        guard let a = DecimalQuantity(decimal: first), let b = DecimalQuantity(decimal: second) else { return nil }
        // A number with more than 999,999 digits before or after the decimal separator: an error in ICU4C, nil here.
        if pieces(a).tooManyDigits || pieces(b).tooManyDigits { return nil }
        return formatRange(a, b, equalBeforeRounding: a.doubleValue == b.doubleValue && first == second, collapse: collapse, identityFallback: identityFallback)
    }

    /// NumberRangeFormatterImpl::format of ICU4C.
    func formatRange(_ first: DecimalQuantity, _ second: DecimalQuantity, equalBeforeRounding: Bool, collapse: RangeCollapse,
                     identityFallback: RangeIdentityFallback) -> String {
        let a = pieces(first), b = pieces(second)
        // Different modifiers: a range.
        let innerSame = a.exponentValue == b.exponentValue && a.exponent.isEmpty == b.exponent.isEmpty
        let middleSame = a.prefix == b.prefix && a.suffix == b.suffix
        let outerSame = (a.outer == nil) == (b.outer == nil)
        if !innerSame || !middleSame || !outerSame { return range(a, b, collapse) }
        // equal before rounding, equal after rounding, or not equal.
        let equality = equalBeforeRounding ? 2 : a.number == b.number && a.exponent == b.exponent ? 1 : 0
        switch (identityFallback, equality) {
        case (.range, _), (.approximately, 0), (.approximatelyOrSingleValue, 0), (.singleValue, 0):
            return range(a, b, collapse)
        case (.approximately, _), (.approximatelyOrSingleValue, 1):
            return assemble(pieces(first, approximately: true))
        default:
            return assemble(a)
        }
    }

    /// NumberRangeFormatterImpl::formatRange of ICU4C: the 2 numbers in the range pattern; what both have is written
    /// once around the range, as `collapse` says.
    func range(_ a: NumberPieces, _ b: NumberPieces, _ collapse: RangeCollapse) -> String {
        var collapseOuter = false, collapseMiddle = false, collapseInner = false
        if collapse != .none {
            collapseOuter = (a.outer == nil) == (b.outer == nil)
            if collapseOuter {
                collapseMiddle = a.prefix == b.prefix && a.suffix == b.suffix
                if collapseMiddle {
                    if collapse == .unit {
                        if !a.hasCurrency && !a.hasPercent { collapseMiddle = false }
                    } else if collapse == .auto {
                        if (a.prefix + a.suffix).unicodeScalars.count <= 1 { collapseMiddle = false }
                    }
                    if collapseMiddle && collapse == .all {
                        collapseInner = a.exponentValue == b.exponentValue && a.exponent.isEmpty == b.exponent.isEmpty
                    }
                }
            }
        }
        // The range pattern: the text before {0}, between the 2, after {1} (SimpleModifier::formatTwoArgPattern).
        let marked = icuSimpleFormat(rangePattern, ["\u{F0000}", "\u{F0001}"])
        let parts = marked.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\u{F0000}" || $0 == "\u{F0001}" }).map(String.init)
        let rangePrefix = parts.first ?? "", rangeSuffix = parts.count > 2 ? parts[2] : ""
        var infix = parts.count > 1 ? parts[1] : ""
        // A space on both sides of the infix when something is written twice.
        let repeats = (!collapseInner && !a.exponent.isEmpty) || (!collapseMiddle && !(a.prefix + a.suffix).isEmpty) || (!collapseOuter && a.outerPattern != nil)
        if repeats {
            if let first = infix.unicodeScalars.first, !NumberOptionsFormatter.isPatternWhiteSpace(first) { infix = " " + infix }
            if let last = infix.unicodeScalars.last, !NumberOptionsFormatter.isPatternWhiteSpace(last) { infix += " " }
        }
        // The modifiers from the inside out: the exponent, the affixes, the unit or currency name. One that is not
        // collapsed goes around each number. One that is collapsed goes around both, as ICU4C applies it: its prefix
        // after the range prefix and the prefixes of the collapsed ones before it, its suffix at the very end.
        var one = a.number, two = b.number
        var left = rangePrefix
        var block: String?
        func collapsed(_ prefix: String, _ suffix: String) {
            let inside = block ?? one + infix + two + rangeSuffix
            left += prefix
            block = inside + suffix
        }
        // The exponent.
        if collapseInner { collapsed("", a.exponent) } else { one += a.exponent; two += b.exponent }
        // The affixes, with the space between a currency and a digit.
        if collapseMiddle {
            let inside = block ?? one + infix + two + rangeSuffix
            let around = affixes(a, inside)
            collapsed(around.prefix, around.suffix)
        } else {
            one = withAffixes(a, one)
            two = withAffixes(b, two)
        }
        // The unit or the currency name; when collapsed, in the plural form of the range (StandardPluralRanges::resolve).
        func split(_ pattern: String) -> (String, String) {
            let marked = icuSimpleFormat(pattern, ["\u{F0000}"])
            let halves = marked.split(separator: "\u{F0000}", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            return (halves[0], halves.count > 1 ? halves[1] : "")
        }
        if collapseOuter {
            if let outer = a.outer, let pattern = outer[pluralRange(a.outerCategory, b.outerCategory)] ?? outer[5] {
                let (prefix, suffix) = split(pattern)
                collapsed(prefix, suffix)
            }
        } else {
            if let pattern = a.outerPattern { one = icuSimpleFormat(pattern, [one]) }
            if let pattern = b.outerPattern { two = icuSimpleFormat(pattern, [two]) }
        }
        return left + (block ?? one + infix + two + rangeSuffix)
    }

    /// The plural form of a range from the forms of its 2 ends; "other" for a pair that the language does not have.
    func pluralRange(_ first: Int, _ second: Int) -> Int {
        let digits = Array(pluralRanges.utf8)
        var index = 0
        while index + 2 < digits.count {
            if Int(digits[index]) - 48 == first && Int(digits[index + 1]) - 48 == second { return Int(digits[index + 2]) - 48 }
            index += 3
        }
        return 5
    }

    /// Pattern_White_Space of Unicode (PatternProps::isWhiteSpace of ICU4C).
    static func isPatternWhiteSpace(_ scalar: Unicode.Scalar) -> Bool {
        [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x85, 0x200E, 0x200F, 0x2028, 0x2029].contains(scalar.value)
    }
}

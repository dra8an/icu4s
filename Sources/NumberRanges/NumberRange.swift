// Ranges of numbers: "3–5", "$3–5", "3–5 meters", "~5" (NumberRangeFormatter of ICU4C, numrange_impl.cpp). A product
// of its own: public code stays in an app (decision 74), so an app that formats numbers but no ranges does not carry
// this code. The data (the range pattern in numbers, the plural ranges in plurals) is read by NumberOptionsFormatter.

import Core
import Numbers
import NumberSkeletons
import NumberingSystems

/// How a range of numbers writes what both ends have (UNumberRangeCollapse of ICU4C): `auto` the unit and the
/// currency, and an affix of more than one character; `none` nothing; `unit` the unit, the currency and the percent
/// sign; `all` also the exponent and the compact suffix.
public enum RangeCollapse: Sendable {
    /// The unit, the currency and an affix of more than one character are written once: "3–5 km".
    case auto
    /// Nothing is written once: "3 km – 5 km".
    case none
    /// The unit, the currency and the percent sign are written once.
    case unit
    /// Also the exponent and the compact suffix: "3–5K".
    case all
}

/// What a range of 2 equal numbers gives (UNumberRangeIdentityFallback of ICU4C): `singleValue` "5"; `approximatelyOrSingleValue`
/// "~5" when they were equal only after rounding, else "5"; `approximately` "~5"; `range` "5–5".
public enum RangeIdentityFallback: Sendable {
    /// One number: "5".
    case singleValue
    /// "~5" when the numbers were equal only after rounding, else "5".
    case approximatelyOrSingleValue
    /// "~5".
    case approximately
    /// The range as it is: "5–5".
    case range
}

extension NumberOptionsFormatter {
    /// A range of 2 numbers: "3–5", "$3–5", "3–5 meters", "~5" (NumberRangeFormatter of ICU4C, with this formatter for
    /// both numbers). Empty where ICU4C gives an error: when a number would have more than 999,999 digits, or when the
    /// rounding mode `unnecessary` would round one.
    public func formatRange(_ first: Double, _ second: Double, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String {
        let (a, b) = (DecimalQuantity(first), DecimalQuantity(second))
        // A number with more than 999,999 digits (a large scale): ICU4C gives an error, the library an empty text.
        return formatRange(a, b, equalBeforeRounding: first == second, collapse: collapse, identityFallback: identityFallback) ?? ""
    }

    /// A range of 2 numbers written in decimal notation ("1.5", "1e21"). nil for a text that is not a number.
    public func formatRange(decimal first: String, decimal second: String, collapse: RangeCollapse = .auto,
                            identityFallback: RangeIdentityFallback = .approximately) -> String? {
        guard let a = DecimalQuantity(decimal: first), let b = DecimalQuantity(decimal: second) else { return nil }
        // A number with more than 999,999 digits before or after the decimal separator: an error in ICU4C, nil here.
        return formatRange(a, b, equalBeforeRounding: a.doubleValue == b.doubleValue && first == second, collapse: collapse, identityFallback: identityFallback)
    }
}

// The range itself, for every formatter that writes the pieces of a number: the lower layer's engine and the small
// formatters (decision 117), with one implementation.
extension NumberPiecesWriter {

    /// NumberRangeFormatterImpl::format of ICU4C. nil: a number with too many digits (`NumberPieces.maxDigits`), checked
    /// here on the pieces of the range (S2, 2026-11-24: the callers made the pieces of both numbers once more to check).
    func formatRange(_ first: DecimalQuantity, _ second: DecimalQuantity, equalBeforeRounding: Bool, collapse: RangeCollapse,
                     identityFallback: RangeIdentityFallback) -> String? {
        let a = pieces(first, approximately: false), b = pieces(second, approximately: false)
        if a.tooManyDigits || b.tooManyDigits { return nil }
        // Different modifiers: a range.
        let innerSame = a.exponentValue == b.exponentValue && a.exponent.isEmpty == b.exponent.isEmpty
        let middleSame = a.prefix == b.prefix && a.suffix == b.suffix
        let outerSame = (a.outer == nil) == (b.outer == nil)
        if !innerSame || !middleSame || !outerSame { return range(a, b, collapse) }
        // equal before rounding, equal after rounding, or not equal. As ICU4C's DecimalQuantity ==: the sign counts (with
        // sign-never, 5 and -5 are written alike but are a range), and so do the digits the number must show (its lReqPos
        // and rReqPos: with @@*, 7.2 and 3729.2 cut by integer-width-trunc are both ".2", but 7.2 needs a fraction digit
        // for its 2 significant digits and 3729.2 does not, so they are a range; found 2026-11-26 by the range monkey).
        let equality = equalBeforeRounding ? 2
            : a.number == b.number && a.exponent == b.exponent && a.quantity.isNegative == b.quantity.isNegative
                && a.quantity.minInteger == b.quantity.minInteger && a.quantity.minFraction == b.quantity.minFraction ? 1 : 0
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
        let parts = markedParts(icuSimpleFormat(writer.rangePattern, ["\u{F0000}", "\u{F0001}"]))
        let rangePrefix = parts.first ?? "", rangeSuffix = parts.count > 2 ? parts[2] : ""
        var infix = parts.count > 1 ? parts[1] : ""
        // A space on both sides of the infix when something is written twice.
        let repeats = (!collapseInner && !a.exponent.isEmpty) || (!collapseMiddle && !(a.prefix + a.suffix).isEmpty) || (!collapseOuter && a.outerPattern != nil)
        if repeats {
            if let first = infix.unicodeScalars.first, !NumberWriter.isPatternWhiteSpace(first) { infix = " " + infix }
            if let last = infix.unicodeScalars.last, !NumberWriter.isPatternWhiteSpace(last) { infix += " " }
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
            // A pattern with no digits (French "mille") writes no number: applied around the range, it takes away all
            // that is inside it, as ICU4C's MutablePatternModifier::apply does for a pattern without a body.
            if a.number.isEmpty { block = "" }
            let inside = block ?? one + infix + two + rangeSuffix
            let around = writer.affixes(a, inside)
            collapsed(around.prefix, around.suffix)
        } else {
            one = writer.withAffixes(a, one)
            two = writer.withAffixes(b, two)
        }
        // The unit or the currency name; when collapsed, in the plural form of the range (StandardPluralRanges::resolve).
        func split(_ pattern: String) -> (String, String) {
            let halves = markedParts(icuSimpleFormat(pattern, ["\u{F0000}"]))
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
        if let block { return joined(left, block, "", "", "") }
        return joined(left, one, infix, two, rangeSuffix)
    }

    /// Texts joined into one, written once into a text of their total size (overnight T32: joined with +, each step a
    /// new text).
    @inline(never)
    private func joined(_ a: String, _ b: String, _ c: String, _ d: String, _ e: String) -> String {
        String(unsafeUninitializedCapacity: a.utf8.count + b.utf8.count + c.utf8.count + d.utf8.count + e.utf8.count) { buffer in
            let base = buffer.baseAddress!
            var at = copyUTF8(a, to: base)
            at += copyUTF8(b, to: base + at)
            at += copyUTF8(c, to: base + at)
            at += copyUTF8(d, to: base + at)
            at += copyUTF8(e, to: base + at)
            return at
        }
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
}

/// The texts of a marked pattern between the marks U+F0000 and U+F0001, by scalars (S2, 2026-11-24: the split by
/// characters was a sixth of a range's time). A mark is a private use character: it is never part of a character with
/// the text next to it.
private func markedParts(_ marked: String) -> [String] {
    var parts: [String] = [], current = String.UnicodeScalarView()
    for scalar in marked.unicodeScalars {
        if scalar.value == 0xF0000 || scalar.value == 0xF0001 {
            parts.append(String(current))
            current = String.UnicodeScalarView()
        } else {
            current.append(scalar)
        }
    }
    parts.append(String(current))
    return parts
}

extension NumberWriter {
    /// The pattern of a range of numbers in the locale ("{0}–{1}"): of the numbering system, else of latn
    /// (NumberRangeDataSink of ICU4C). Looked up here, so that a formatter that writes no ranges does not carry it.
    var rangePattern: String {
        // The two names one after the other (overnight T32: an array of them and a lazy map were made for every range).
        func pattern(_ name: String) -> String? {
            numberingSystemCode(name).flatMap { numbers.table.find(from: localeStart, key: $0 << 24 | 5 << 16).map { numbers.table.string($0.reference) } }
        }
        return pattern(numberingSystem) ?? pattern("latn") ?? "{0}\u{2013}{1}"
    }
}

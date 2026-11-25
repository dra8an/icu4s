// Compact notation: "1.2K", "1.2 thousand". The kind "numbers/compact" (see DataBuild/kind_compact.py).
// The rules are those of ICU4C (i18n/number_compact.cpp).

import CData
import Core
import Numbers
import Plurals
import NumberingSystems

extension CompactNumberFormat: @unchecked @retroactive Sendable {}

/// The compact patterns of one locale, one numbering system and one style. Made once, then only read (a final class:
/// S2, 2026-11-24; it was a struct copied with each formatter, and each pattern was found by its text in a dictionary).
final class CompactData: Sendable {
    /// For each magnitude (3 is 1000) and each plural form: the text of the pattern ("0": no compact form).
    let texts: [[String?]]
    /// For each magnitude (3 is 1000) and each plural form: the pattern, read; nil for none and for "0" (no compact form).
    /// The forms: zero, one, two, few, many, other, then "exactly 0" and "exactly 1".
    let patterns: [[NumberPattern?]]
    /// For each magnitude: by how many powers of 10 the number is moved ("00K" at the magnitude 4: by -3).
    let multipliers: [Int]
    let largestMagnitude: Int

    static let maxDigits = 20

    /// nil when the locale has no compact patterns at all.
    init?(table: TableReader, start: Int?, system: String, long: Bool, currency: Bool) {
        guard let root = table.locales.locale("und".utf8) else { return nil }
        // An amount of money has only short patterns.
        let group = currency ? 2 : (long ? 1 : 0)
        // The groups to look in: the group itself, then where root says "the same as".
        func sources(_ system: String, _ group: Int) -> [(code: Int, group: Int)] {
            var result: [(Int, Int)] = []
            guard var code = numberingSystemCode(system) else { return [] }
            var group = group
            for _ in 0..<4 {
                result.append((code, group))
                guard let reference = table.reference(locale: root, key: code << 24 | (128 + group) << 16) else { break }
                let parts = table.string(reference).split(separator: "/")
                guard parts.count == 2, let nextCode = numberingSystemCode(String(parts[0])), let nextGroup = Int(parts[1]) else { break }
                (code, group) = (nextCode, nextGroup)
            }
            return result
        }
        // As ICU4C: the system and the style; with nothing there, "latn"; then the short style; then "latn" in the short style.
        var attempts = [sources(system, group)]
        if system != "latn" { attempts.append(sources("latn", group)) }
        if long && !currency {
            attempts.append(sources(system, 0))
            if system != "latn" { attempts.append(sources("latn", 0)) }
        }
        for attempt in attempts {
            var patterns = [[String?]](repeating: [String?](repeating: nil, count: 8), count: CompactData.maxDigits)
            var multipliers = [Int](repeating: 0, count: CompactData.maxDigits)
            var largest = 0, isEmpty = true
            for magnitude in 0..<CompactData.maxDigits {
                var multiplier = 0
                for plural in 0..<8 {
                    for (code, group) in attempt {
                        guard let found = table.find(from: start, key: code << 24 | group << 16 | magnitude << 8 | plural) else { continue }
                        let text = table.string(found.reference)
                        patterns[magnitude][plural] = text
                        // The zeros of the pattern say how many digits stay before the decimal point.
                        if multiplier == 0, text != "0" {
                            var zeros = 0
                            for scalar in text.unicodeScalars {
                                if scalar == "0" { zeros += 1 } else if zeros > 0 { break }
                            }
                            if zeros > 0 { multiplier = zeros - magnitude - 1 }
                        }
                        isEmpty = false
                        break
                    }
                }
                multipliers[magnitude] = multiplier
                if patterns[magnitude].contains(where: { $0 != nil }) { largest = magnitude }
            }
            if !isEmpty {
                // Each text read once: the same text is at many places.
                var parsed: [String: NumberPattern] = [:]
                for text in Set(patterns.flatMap { $0 }.compactMap { $0 }) where text != "0" {
                    if let pattern = NumberPattern(text) { parsed[text] = pattern }
                }
                texts = patterns
                self.patterns = patterns.map { forms in forms.map { $0.flatMap { parsed[$0] } } }
                self.multipliers = multipliers
                largestMagnitude = largest
                return
            }
        }
        return nil
    }

    func multiplier(_ magnitude: Int) -> Int {
        magnitude < 0 ? 0 : multipliers[min(magnitude, largestMagnitude)]
    }

    /// The place (magnitude, form) of the pattern for a number that is already moved and rounded. nil: no compact form
    /// at this magnitude (no pattern, or "0").
    func place(_ magnitude: Int, _ value: DecimalQuantity, _ rules: CompiledPluralRules?) -> (row: Int, column: Int)? {
        guard magnitude >= 0 else { return nil }
        let row = min(magnitude, largestMagnitude)
        let forms = texts[row]
        let operands = value.pluralOperands()
        // A whole number that is exactly 0 or 1 can have a pattern of its own.
        var column: Int?
        if value.lowerDisplayMagnitudeOfDigits >= 0 {
            if operands.i == 0, forms[6] != nil { column = 6 } else if operands.i == 1 && !value.isNegative, forms[7] != nil { column = 7 }
        }
        if column == nil {
            let category = rules?.category(operands) ?? .other
            column = forms[category.formIndex] != nil ? category.formIndex : forms[5] != nil ? 5 : nil
        }
        guard let column, forms[column] != "0" else { return nil }
        return (row, column)
    }
}

extension CompactData: CompactFacts {
    /// CompactHandler of ICU4C: the number is moved by the zeros of the pattern for its magnitude ("00K": by 3), then
    /// rounded; when the rounding gives one digit more (999,999 is 1,000K), moved again for the next magnitude.
    func apply(_ value: inout DecimalQuantity, round: (inout DecimalQuantity) -> Void, rules: CompiledPluralRules?) -> (pattern: NumberPattern?, omitsNumber: Bool) {
        guard let (row, column) = move(&value, round: round, rules: rules), let parsed = patterns[row][column] else { return (nil, false) }
        // A pattern with no place for the number ("mille" for exactly 1000 in French): the text alone.
        return (parsed, parsed.positive.integerTotal == 0)
    }

    /// Moves the number for its magnitude and rounds it (see `apply`); the place of its pattern in `patterns`.
    func move(_ value: inout DecimalQuantity, round: (inout DecimalQuantity) -> Void, rules: CompiledPluralRules?) -> (row: Int, column: Int)? {
        var magnitude = 0, compactExponent = 0
        defer { value.exponent = compactExponent }
        if value.isZeroish {
            round(&value)
        } else {
            let before = value.magnitude
            var chosen = multiplier(before)
            value.adjustMagnitude(chosen)
            round(&value)
            if !value.isZeroish && value.magnitude != before + chosen {
                let other = multiplier(before + 1)
                if other != chosen {
                    value.adjustMagnitude(other - chosen)
                    round(&value)
                    chosen = other
                }
            }
            magnitude = (value.isZeroish ? 0 : value.magnitude) - chosen
            compactExponent = -chosen
        }
        value.exponent = 0
        return place(magnitude, value, rules)
    }
}

/// The compact patterns of a locale for a formatter (its `compact` maker): of a numbering system, a style, and for an
/// amount of money or not. nil where the locale has none.
package func compactPatterns(_ table: TableReader, locale: String) -> (String, Bool, Bool) -> (any CompactFacts)? {
    { system, long, forCurrency in
        CompactData(table: table, start: LocaleStart(table: table, kind: "numbers/compact", identifier: locale).start, system: system, long: long,
                    currency: forCurrency)
    }
}

/// Compact notation, as the lower layer's engine (the module NumberSkeletons) asks for it: CompactHandler of ICU4C.
package protocol CompactFacts: Sendable {
    /// Moves the number for its magnitude and rounds it with `round` (again when the rounding gives one digit more); the
    /// pattern for it (nil: none, the formatter's own), and whether that pattern has no place for the number.
    func apply(_ value: inout DecimalQuantity, round: (inout DecimalQuantity) -> Void, rules: CompiledPluralRules?) -> (pattern: NumberPattern?, omitsNumber: Bool)
}

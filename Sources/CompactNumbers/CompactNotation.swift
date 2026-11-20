// Compact notation: "1.2K", "1.2 thousand". The kind "numbers/compact" (see DataBuild/kind_compact.py).
// The rules are those of ICU4C (i18n/number_compact.cpp).

import CData
import ICU4S
import Numbers

extension CompactNumberFormat: @unchecked @retroactive Sendable {}

/// The compact patterns of one locale, one numbering system and one style.
struct CompactData: Sendable {
    /// For each magnitude (3 is 1000) and each plural form: the pattern. The forms: zero, one, two, few, many, other,
    /// then "exactly 0" and "exactly 1".
    var patterns: [[String?]] = []
    /// For each magnitude: by how many powers of 10 the number is moved ("00K" at the magnitude 4: by -3).
    var multipliers: [Int] = []
    var largestMagnitude = 0
    /// Each pattern, read.
    var parsed: [String: NumberPattern] = [:]

    static let maxDigits = 20

    /// nil when the locale has no compact patterns at all.
    init?(table: TableReader, start: Int?, system: String, long: Bool, currency: Bool) {
        guard let root = table.locales.locale("und".utf8) else { return nil }
        // An amount of money has only short patterns.
        let group = currency ? 2 : (long ? 1 : 0)
        // The groups to look in: the group itself, then where root says "the same as".
        func sources(_ system: String, _ group: Int) -> [(code: Int, group: Int)] {
            var result: [(Int, Int)] = []
            guard var code = numberingSystemCodes[system] else { return [] }
            var group = group
            for _ in 0..<4 {
                result.append((code, group))
                guard let reference = table.reference(locale: root, key: code << 24 | (128 + group) << 16) else { break }
                let parts = table.string(reference).split(separator: "/")
                guard parts.count == 2, let nextCode = numberingSystemCodes[String(parts[0])], let nextGroup = Int(parts[1]) else { break }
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
                self.patterns = patterns
                self.multipliers = multipliers
                largestMagnitude = largest
                for text in Set(patterns.flatMap { $0 }.compactMap { $0 }) where text != "0" {
                    if let pattern = NumberPattern(text) { parsed[text] = pattern }
                }
                return
            }
        }
        return nil
    }

    func multiplier(_ magnitude: Int) -> Int {
        magnitude < 0 ? 0 : multipliers[min(magnitude, largestMagnitude)]
    }

    /// The pattern for a number that is already moved and rounded. nil: no compact form at this magnitude.
    func pattern(_ magnitude: Int, _ value: DecimalQuantity, _ rules: CompiledPluralRules?) -> String? {
        guard magnitude >= 0 else { return nil }
        let forms = patterns[min(magnitude, largestMagnitude)]
        let operands = value.pluralOperands()
        // A whole number that is exactly 0 or 1 can have a pattern of its own.
        var text: String?
        if value.lowerDisplayMagnitudeOfDigits >= 0 {
            if operands.i == 0 { text = forms[6] } else if operands.i == 1 && !value.isNegative { text = forms[7] }
        }
        if text == nil {
            let category = rules?.category(operands) ?? .other
            text = forms[PluralCategory.allCases.firstIndex(of: category) ?? 5] ?? forms[5]
        }
        return text == "0" ? nil : text
    }
}

extension CompactData: CompactFacts {
    /// CompactHandler of ICU4C: the number is moved by the zeros of the pattern for its magnitude ("00K": by 3), then
    /// rounded; when the rounding gives one digit more (999,999 is 1,000K), moved again for the next magnitude.
    func apply(_ value: inout DecimalQuantity, round: (inout DecimalQuantity) -> Void, rules: CompiledPluralRules?) -> (pattern: NumberPattern?, omitsNumber: Bool) {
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
        guard let text = pattern(magnitude, value, rules), let parsed = parsed[text] else { return (nil, false) }
        // A pattern with no place for the number ("mille" for exactly 1000 in French): the text alone.
        return (parsed, parsed.positive.integerTotal == 0)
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

extension CompactNumberFormat {
    /// A formatter of numbers in compact notation, in a locale that the code names. With settings that have another
    /// notation, the notation is the short compact one ("1.2K").
    public func formatter(_ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation, in a locale that is known only at run time.
    public func formatter(_ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(options, identifier)
    }

    func resolve(_ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  compact: compactPatterns(TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact"), locale: locale),
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"))
    }
}

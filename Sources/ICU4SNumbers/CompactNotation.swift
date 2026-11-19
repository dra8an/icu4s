// Compact notation: "1.2K", "1.2 thousand". The kind "numbers/compact" (see DataBuild/kind_compact.py).
// The rules are those of ICU4C (i18n/number_compact.cpp).

import CICU4SData
import ICU4S

extension ICUCompactNumberFormat: @unchecked @retroactive Sendable {}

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
            text = forms[ICUPluralCategory.allCases.firstIndex(of: category) ?? 5] ?? forms[5]
        }
        return text == "0" ? nil : text
    }
}

extension DecimalQuantity {
    /// What the plural rules look at, for the number as it will be written. With an exponent that a notation took
    /// out of the number, the digits are those of the whole number (1.2 with the exponent 6 is 1200000).
    func pluralOperands() -> PluralOperands {
        var digits: [UInt8] = []
        if !isZeroish {
            var magnitude = self.magnitude
            while magnitude >= lowerDisplayMagnitudeOfDigits {
                digits.append(digit(magnitude))
                magnitude -= 1
            }
        }
        return PluralOperands(digits: digits, scale: (isZeroish ? 0 : lowerDisplayMagnitudeOfDigits) + exponent,
                              visibleFraction: max(0, -lowerDisplayMagnitude - exponent), exponent: exponent)
    }
}

extension ICUCompactNumberFormat {
    /// A formatter of numbers in compact notation, in a locale that the code names. With settings that have another
    /// notation, the notation is the short compact one ("1.2K").
    public func formatter(_ options: ICUNumberOptions = ICUNumberOptions(), in locale: ICULocale) -> ICUNumberFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation, in a locale that is known only at run time.
    public func formatter(_ options: ICUNumberOptions = ICUNumberOptions(), inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        resolve(options, identifier)
    }

    func resolve(_ given: ICUNumberOptions, _ locale: String) -> ICUNumberFormatter {
        var options = given
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return ICUNumberFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  compact: TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact"),
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"))
    }
}

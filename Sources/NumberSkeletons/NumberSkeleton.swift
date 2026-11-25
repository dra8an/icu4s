// The settings of a number formatter as a text, in the syntax of ICU's number skeletons:
// "percent .00 rounding-mode-half-up", "scientific/+ee/sign-always", "@@# group-off".
// The rules are those of ICU4C (i18n/number_skeletons.cpp).

import Core
import Numbers
import NumberingSystems

extension NumberOptions {
    /// The settings that a number skeleton gives. nil for a skeleton with an error, and for a setting that
    /// this version does not have (units of measure).
    public init?(skeleton: String) {
        self.init()
        var seen: Set<String> = []
        for token in skeleton.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }) {
            let parts = token.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            // An empty option ("integer-width/") is an error, as in ICU4C (found 2026-11-25 by malformed skeletons).
            guard let stem = parts.first, !stem.isEmpty, !parts.dropFirst().contains(""), let kind = apply(stem, Array(parts.dropFirst())) else { return nil }
            // A setting can be in a skeleton only once; "%x100" gives the unit and the scale.
            guard seen.insert(kind).inserted, stem != "%x100" || seen.insert("scale").inserted else { return nil }
        }
        guard withinLimits else { return nil }
    }

    /// ICU4C's limit of digits (kMaxIntFracSig): at most 999 fraction, significant, integer and exponent digits. A
    /// skeleton with more gives an error (U_NUMBER_ARG_OUTOFBOUNDS_ERROR) there.
    private var withinLimits: Bool {
        let limit = 999
        var counts = [minIntegerDigits, maxIntegerDigits ?? 0]
        switch precision {
        case .fraction(let min, let max), .significant(let min, let max): counts += [min, max ?? 0]
        case .fractionAndSignificant(let minFraction, let maxFraction, let minSignificant, let maxSignificant, _, _):
            counts += [minFraction, maxFraction ?? 0, minSignificant, maxSignificant ?? 0]
        case .increment(_, _, let minFraction): counts.append(minFraction)
        default: break
        }
        if case .scientific(_, let minExponentDigits, _) = notation { counts.append(minExponentDigits) }
        return counts.allSatisfy { $0 <= limit }
    }

    private static let signs: [String: SignDisplay] = [
        "sign-auto": .auto, "sign-always": .always, "sign-never": .never, "sign-accounting": .accounting,
        "sign-accounting-always": .accountingAlways, "sign-except-zero": .exceptZero, "sign-accounting-except-zero": .accountingExceptZero,
        "sign-negative": .negative, "sign-accounting-negative": .accountingNegative,
        "+!": .always, "+_": .never, "()": .accounting, "()!": .accountingAlways, "+?": .exceptZero, "()?": .accountingExceptZero,
        "+-": .negative, "()-": .accountingNegative,
    ]
    private static let roundingModes: [String: RoundingMode] = [
        "rounding-mode-ceiling": .ceiling, "rounding-mode-floor": .floor, "rounding-mode-down": .down, "rounding-mode-up": .up,
        "rounding-mode-half-even": .halfEven, "rounding-mode-half-odd": .halfOdd, "rounding-mode-half-ceiling": .halfCeiling,
        "rounding-mode-half-floor": .halfFloor, "rounding-mode-half-down": .halfDown, "rounding-mode-half-up": .halfUp,
        "rounding-mode-unnecessary": .unnecessary,
    ]
    private static let groupings: [String: NumberGrouping] = [
        "group-off": .off, "group-min2": .min2, "group-auto": .auto, "group-on-aligned": .onAligned, "group-thousands": .thousands,
        ",_": .off, ",?": .min2, ",!": .onAligned, ",=": .thousands,
    ]

    /// The count of a character at the start of a text, and the rest.
    private static func run(_ character: Character, _ text: Substring) -> (count: Int, rest: Substring) {
        let rest = text.drop { $0 == character }
        return (text.count - rest.count, rest)
    }

    /// "00##" or "00*": the fewest and the most (nil: no limit). nil for another form.
    private static func minMax(_ text: Substring, required: Character) -> (min: Int, max: Int?, rest: Substring)? {
        let (min, afterMin) = run(required, text)
        if afterMin.first == "*" || afterMin.first == "+" { return (min, nil, afterMin.dropFirst()) }
        let (more, rest) = run("#", afterMin)
        return (min, min + more, rest)
    }

    /// Applies one token. Returns the kind of setting that it is, or nil for an error.
    private mutating func apply(_ stem: String, _ stemOptions: [String]) -> String? {
        if let sign = NumberOptions.signs[stem], stemOptions.isEmpty { self.sign = sign; return "sign" }
        if let mode = NumberOptions.roundingModes[stem], stemOptions.isEmpty { roundingMode = mode; return "rounding mode" }
        if let grouping = NumberOptions.groupings[stem], stemOptions.isEmpty { self.grouping = grouping; return "grouping" }
        switch stem {
        case "notation-simple":
            guard stemOptions.isEmpty else { return nil }
            notation = .simple
            return "notation"
        case "compact-short", "compact-long", "K", "KK":
            guard stemOptions.isEmpty else { return nil }
            notation = .compact(long: stem == "compact-long" || stem == "KK")
            return "notation"
        case "scientific", "engineering":
            var minExponentDigits = 1, exponentSign = SignDisplay.auto
            for option in stemOptions {
                if option.first == "*" || option.first == "+", option.dropFirst().allSatisfy({ $0 == "e" }), option.count > 1 {
                    minExponentDigits = option.count - 1
                } else if let sign = NumberOptions.signs[option], option.hasPrefix("sign-") {
                    exponentSign = sign
                } else {
                    return nil
                }
            }
            notation = .scientific(engineering: stem == "engineering", minExponentDigits: minExponentDigits, exponentSign: exponentSign)
            return "notation"
        case "percent", "permille", "base-unit":
            guard stemOptions.isEmpty else { return nil }
            unit = stem == "percent" ? .percent : stem == "permille" ? .permille : .none
            return "unit"
        case "%", "%x100":
            guard stemOptions.isEmpty else { return nil }
            unit = .percent
            if stem == "%x100" { scalePowerOfTen = 2 }
            return "unit"
        case "currency":
            // 3 letters, capital or small.
            guard stemOptions.count == 1, stemOptions[0].utf8.count == 3, stemOptions[0].utf8.allSatisfy({ ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 }) else { return nil }
            unit = .currency(stemOptions[0].uppercased())
            return "unit"
        case "measure-unit", "per-measure-unit":
            // The category and the unit: "length-meter". The library knows a unit only from its data, so every
            // text of this form is taken here; a formatter with a unit that the data does not have says so.
            guard stemOptions.count == 1, let dash = stemOptions[0].firstIndex(of: "-"), dash != stemOptions[0].startIndex,
                  stemOptions[0].utf8.allSatisfy({ ($0 >= 97 && $0 <= 122) || ($0 >= 48 && $0 <= 57) || $0 == 45 }) else { return nil }
            guard stemOptions[0].index(after: dash) != stemOptions[0].endIndex else { return nil }
            if stem == "measure-unit" {
                unit = .measure(stemOptions[0])
                return "unit"
            }
            perUnit = stemOptions[0]
            return "per-unit"
        case "usage":
            guard stemOptions.count == 1, !stemOptions[0].isEmpty else { return nil }
            usage = stemOptions[0]
            return "usage"
        case "unit":
            // A unit as CLDR names it: "meter", "meter-per-second".
            guard stemOptions.count == 1, !stemOptions[0].isEmpty,
                  stemOptions[0].utf8.allSatisfy({ ($0 >= 97 && $0 <= 122) || ($0 >= 48 && $0 <= 57) || $0 == 45 }) else { return nil }
            unit = .measure(stemOptions[0])
            return "unit"
        case "unit-width-narrow", "unit-width-short", "unit-width-full-name", "unit-width-iso-code", "unit-width-formal", "unit-width-variant", "unit-width-hidden":
            guard stemOptions.isEmpty else { return nil }
            let widths: [String: CurrencyWidth] = ["narrow": .narrow, "short": .short, "full-name": .fullName, "iso-code": .isoCode, "formal": .formal,
                                                   "variant": .variant, "hidden": .hidden]
            currencyWidth = widths[String(stem.dropFirst("unit-width-".count))]!
            return "unit width"
        case "precision-currency-standard", "precision-currency-cash":
            precision = .currency(cash: stem == "precision-currency-cash")
            return precisionOptions(stemOptions, fraction: false)
        case "precision-integer":
            precision = .integer
            return precisionOptions(stemOptions, fraction: true)
        case "precision-unlimited":
            precision = .unlimited
            return precisionOptions(stemOptions, fraction: false)
        case "precision-increment":
            // "0.05": 5 at the magnitude -2. The digits after the decimal point are shown as they are written ("0.050": 3).
            guard let text = stemOptions.first, let value = DecimalQuantity(decimal: text), !value.isNaN, !value.isInfinite, !value.isZeroish, !value.isNegative,
                  text.allSatisfy({ $0.isNumber || $0 == "." }) else { return nil }
            var magnitude = value.magnitude - value.precision + 1
            var increment: UInt64 = 0
            for power in stride(from: value.magnitude, through: magnitude, by: -1) {
                let (product, overflow) = increment.multipliedReportingOverflow(by: 10)
                if overflow { return nil }
                increment = product + UInt64(value.digit(power))
            }
            if let point = text.firstIndex(of: ".") {
                let written = -text.distance(from: point, to: text.endIndex) + 1
                for _ in 0..<(magnitude - written) {
                    let (product, overflow) = increment.multipliedReportingOverflow(by: 10)
                    if overflow { return nil }
                    increment = product
                }
                magnitude = written
            }
            precision = .increment(increment, magnitude: magnitude, minFraction: max(0, -magnitude))
            return precisionOptions(Array(stemOptions.dropFirst()), fraction: false)
        case "decimal-auto", "decimal-always":
            guard stemOptions.isEmpty else { return nil }
            decimalSeparatorAlways = stem == "decimal-always"
            return "decimal"
        case "integer-width-trunc":
            guard stemOptions.isEmpty else { return nil }
            (minIntegerDigits, maxIntegerDigits) = (0, 0)
            return "integer width"
        case "integer-width":
            // "*000": at least 3. "##00": at least 2, at most 4.
            guard stemOptions.count == 1, let option = stemOptions.first else { return nil }
            var text = Substring(option)
            var maximum: Int?
            if text.first == "*" || text.first == "+" {
                text = text.dropFirst()
            } else {
                let (hashes, rest) = NumberOptions.run("#", text)
                maximum = hashes
                text = rest
            }
            let (zeros, rest) = NumberOptions.run("0", text)
            guard rest.isEmpty else { return nil }
            minIntegerDigits = zeros
            maxIntegerDigits = maximum.map { $0 + zeros }
            return "integer width"
        case "scale":
            // A power of 10 moves the decimal point. Another factor is multiplied.
            guard stemOptions.count == 1, let factor = DecimalQuantity(decimal: stemOptions[0]), !factor.isNaN, !factor.isInfinite else { return nil }
            if !factor.isNegative && factor.precision == 1 && factor.digit(factor.magnitude) == 1 {
                scalePowerOfTen = factor.magnitude
            } else {
                scaleFactor = stemOptions[0]
            }
            return "scale"
        case "numbering-system":
            guard stemOptions.count == 1, numberingSystemCode(String(stemOptions[0])) != nil else { return nil }
            numberingSystem = stemOptions[0]
            return "numbering system"
        case "latin":
            guard stemOptions.isEmpty else { return nil }
            numberingSystem = "latn"
            return "numbering system"
        default:
            break
        }
        let text = Substring(stem)
        if stem.first == "." {
            // ".00", ".0#", ".00*", ".": the digits after the decimal point.
            guard let (min, max, rest) = NumberOptions.minMax(text.dropFirst(), required: "0"), rest.isEmpty else { return nil }
            precision = max == nil && min == 0 ? .unlimited : .fraction(min: min, max: max)
            return precisionOptions(stemOptions, fraction: true)
        }
        if stem.first == "@" {
            // "@@@", "@@#", "@@*": the significant digits.
            guard let (min, max, rest) = NumberOptions.minMax(text, required: "@"), rest.isEmpty else { return nil }
            precision = .significant(min: min, max: max)
            return precisionOptions(stemOptions, fraction: false)
        }
        if stem.first == "0", stem.allSatisfy({ $0 == "0" }), stemOptions.isEmpty {
            // "000": at least 3 digits before the decimal point.
            (minIntegerDigits, maxIntegerDigits) = (stem.count, nil)
            return "integer width"
        }
        if stem.first == "E" {
            // "E0", "EE00", "E+!0", "E+?0": scientific notation in short.
            var rest = text.dropFirst()
            var engineering = false, exponentSign = SignDisplay.auto
            if rest.first == "E" { engineering = true; rest = rest.dropFirst() }
            if rest.first == "+" {
                rest = rest.dropFirst()
                if rest.first == "!" { exponentSign = .always } else if rest.first == "?" { exponentSign = .exceptZero } else { return nil }
                rest = rest.dropFirst()
            }
            guard !rest.isEmpty, rest.allSatisfy({ $0 == "0" }), stemOptions.isEmpty else { return nil }
            notation = .scientific(engineering: engineering, minExponentDigits: rest.count, exponentSign: exponentSign)
            return "notation"
        }
        return nil
    }

    /// The options after a precision: significant digits for a precision in fraction digits ("@@", "@@*", "@##r"),
    /// and "w" (no zeros after a whole number).
    private mutating func precisionOptions(_ given: [String], fraction: Bool) -> String? {
        var options = given
        if fraction, let option = options.first, option.first == "@", case .fraction(let minFraction, let maxFraction) = precision {
            options.removeFirst()
            guard let (minSig, maxSig, rest) = NumberOptions.minMax(Substring(option), required: "@") else { return nil }
            if !rest.isEmpty {
                // "@@#r", "@@#s": both limits, and which of them wins.
                guard maxSig != nil, rest == "r" || rest == "s" else { return nil }
                precision = .fractionAndSignificant(minFraction: minFraction, maxFraction: maxFraction, minSignificant: minSig, maxSignificant: maxSig,
                                                    relaxed: rest == "r", retainTrailingZeros: false)
            } else if let maxSig {
                // "@##": at most 3 significant digits.
                guard minSig == 1 else { return nil }
                precision = .fractionAndSignificant(minFraction: minFraction, maxFraction: maxFraction, minSignificant: 1, maxSignificant: maxSig,
                                                    relaxed: false, retainTrailingZeros: true)
            } else {
                // "@@*": at least 2 significant digits.
                precision = .fractionAndSignificant(minFraction: minFraction, maxFraction: maxFraction, minSignificant: 1, maxSignificant: minSig,
                                                    relaxed: true, retainTrailingZeros: true)
            }
        }
        if options.first == "w" {
            options.removeFirst()
            hideTrailingZerosIfWhole = true
        }
        return options.isEmpty ? "precision" : nil
    }
}

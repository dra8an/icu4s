// A number pattern of CLDR ("#,##0.00 ¤;(#,##0.00 ¤)"), read as ICU4C reads it
// (i18n/number_patternstring.cpp, i18n/number_affixutils.cpp).

/// A final class (the rule on types in CLAUDE.md): a pattern is made once and then only read, and a copy is one reference.
@usableFromInline
package final class NumberPattern: Sendable {
    /// One half of a pattern: the part for positive numbers, or the part after ";" for negative numbers.
    package struct Part: Sendable {
        /// The text before and after the digits, as it is in the pattern (with quotes and signs).
        package var prefix = ""
        package var suffix = ""
        /// The sizes of the groups from the right, -1 where the pattern has none: "#,##,##0" is 3, 2, 1.
        package var grouping = (primary: 0, secondary: -1, tertiary: -1)
        package var integerLeadingHashSigns = 0
        package var integerTrailingHashSigns = 0
        package var integerNumerals = 0
        package var integerAtSigns = 0
        package var integerTotal = 0
        package var fractionNumerals = 0
        package var fractionHashSigns = 0
        package var fractionTotal = 0
        package var hasDecimal = false
        package var hasCurrencyDecimal = false
        package var widthExceptAffixes = 0
        /// The digits of the pattern when they are not all 0: an increment to round to ("0.05").
        package var increment: DecimalQuantity?
        package var hasExponent = false
        package var exponentHasPlusSign = false
        package var exponentZeros = 0
        /// Padding ("*x"): where it is (0 before the prefix, 1 after it, 2 before the suffix, 3 after it), and the character.
        package var paddingLocation: Int?
        package var paddingText = ""
        package var hasPercentSign = false
        package var hasPerMilleSign = false
        package var hasCurrencySign = false
        package var hasMinusSign = false
        package var hasPlusSign = false

        package init() {}
    }

    package let positive: Part
    package let negative: Part?

    /// A pattern from its 2 parts (the module NumberSkeletons makes one from the properties of a DecimalFormat).
    package init(positive: Part, negative: Part?) {
        self.positive = positive
        self.negative = negative
    }

    /// nil for a pattern that ICU4C does not take.
    package init?(_ pattern: String) {
        var parser = Parser(scalars: Array(pattern.unicodeScalars))
        guard let positive = parser.part() else { return nil }
        var negative: Part?
        if parser.peek == ";" {
            parser.offset += 1
            if parser.peek != nil {
                guard let part = parser.part() else { return nil }
                negative = part
            }
        }
        if parser.peek != nil { return nil }
        self.positive = positive
        self.negative = negative
    }

    private struct Parser {
        let scalars: [UnicodeScalar]
        var offset = 0

        var peek: UnicodeScalar? { offset < scalars.count ? scalars[offset] : nil }
        var peek2: UnicodeScalar? { offset + 1 < scalars.count ? scalars[offset + 1] : nil }

        func text(_ range: Range<Int>) -> String {
            var out = String.UnicodeScalarView()
            out.append(contentsOf: scalars[range])
            return String(out)
        }

        static func isDigit(_ scalar: UnicodeScalar?) -> Bool {
            guard let scalar else { return false }
            return scalar.value >= 48 && scalar.value <= 57
        }

        /// One character, or a quoted text. False at the end, or for a quote that does not close.
        mutating func literal() -> Bool {
            guard let next = peek else { return false }
            offset += 1
            if next == "'" {
                while peek != "'" {
                    if peek == nil { return false }
                    offset += 1
                }
                offset += 1
            }
            return true
        }

        mutating func padding(_ location: Int, _ part: inout Part) -> Bool {
            guard peek == "*" else { return true }
            if part.paddingLocation != nil { return false }
            part.paddingLocation = location
            offset += 1
            let start = offset
            guard literal() else { return false }
            part.paddingText = text(start..<offset)
            return true
        }

        mutating func affix(_ part: inout Part) -> String? {
            let start = offset
            while let next = peek {
                if "#@;*.,".unicodeScalars.contains(next) || Parser.isDigit(next) { break }
                switch next {
                case "%": part.hasPercentSign = true
                case "\u{2030}": part.hasPerMilleSign = true
                case "\u{A4}": part.hasCurrencySign = true
                case "-": part.hasMinusSign = true
                case "+": part.hasPlusSign = true
                default: break
                }
                guard literal() else { return nil }
            }
            return text(start..<offset)
        }

        mutating func part() -> Part? {
            var part = Part()
            guard padding(0, &part), let prefix = affix(&part), padding(1, &part) else { return nil }
            part.prefix = prefix
            var incrementDigits = "", incrementIsZero = true
            // The digits before the decimal point.
            loop: while let next = peek {
                switch next {
                case ",":
                    part.widthExceptAffixes += 1
                    part.grouping = (0, part.grouping.primary, part.grouping.secondary)
                case "#":
                    if part.integerNumerals > 0 { return nil }
                    part.widthExceptAffixes += 1
                    part.grouping.primary += 1
                    if part.integerAtSigns > 0 { part.integerTrailingHashSigns += 1 } else { part.integerLeadingHashSigns += 1 }
                    part.integerTotal += 1
                case "@":
                    if part.integerNumerals > 0 || part.integerTrailingHashSigns > 0 { return nil }
                    part.widthExceptAffixes += 1
                    part.grouping.primary += 1
                    part.integerAtSigns += 1
                    part.integerTotal += 1
                default:
                    guard Parser.isDigit(next) else { break loop }
                    if part.integerAtSigns > 0 { return nil }
                    part.widthExceptAffixes += 1
                    part.grouping.primary += 1
                    part.integerNumerals += 1
                    part.integerTotal += 1
                    incrementDigits.unicodeScalars.append(next)
                    if next != "0" { incrementIsZero = false }
                }
                offset += 1
            }
            if part.grouping.primary == 0 && part.grouping.secondary != -1 { return nil }
            if part.grouping.secondary == 0 && part.grouping.tertiary != -1 { return nil }
            // The digits after it.
            var hasFraction = false
            if peek == "." {
                offset += 1
                hasFraction = true
            } else if peek == "\u{A4}", peek2 == "#" || Parser.isDigit(peek2) {
                part.hasCurrencySign = true
                part.hasCurrencyDecimal = true
                offset += 1
                hasFraction = true
            }
            if hasFraction {
                part.hasDecimal = true
                part.widthExceptAffixes += 1
                incrementDigits += "."
                while let next = peek {
                    if next == "#" {
                        part.fractionHashSigns += 1
                    } else if Parser.isDigit(next) {
                        if part.fractionHashSigns > 0 { return nil }
                        part.fractionNumerals += 1
                        incrementDigits.unicodeScalars.append(next)
                        if next != "0" { incrementIsZero = false }
                    } else {
                        break
                    }
                    part.widthExceptAffixes += 1
                    part.fractionTotal += 1
                    offset += 1
                }
            }
            if !incrementIsZero { part.increment = DecimalQuantity(decimal: incrementDigits.hasSuffix(".") ? String(incrementDigits.dropLast()) : incrementDigits) }
            // The exponent.
            if peek == "E" {
                if part.grouping.secondary != -1 { return nil }
                offset += 1
                part.hasExponent = true
                part.widthExceptAffixes += 1
                if peek == "+" {
                    offset += 1
                    part.exponentHasPlusSign = true
                    part.widthExceptAffixes += 1
                }
                while peek == "0" {
                    offset += 1
                    part.exponentZeros += 1
                    part.widthExceptAffixes += 1
                }
            }
            guard padding(2, &part), let suffix = affix(&part), padding(3, &part) else { return nil }
            part.suffix = suffix
            return part
        }
    }
}

/// What to do with the sign of a number. The names are those of ICU4C.
public enum SignDisplay: Sendable {
    /// A minus sign for a negative number. The default.
    case auto
    /// A sign for every number: "+5", "-5", "+0".
    case always
    /// No sign, also for a negative number: "5" for -5.
    case never
    /// A negative number in the form of accounting, when the locale has one: "(5)".
    case accounting
    /// The accounting form for a negative number, and a plus sign for the others: "(5)", "+5", "+0".
    case accountingAlways
    /// A sign for every number but zero.
    case exceptZero
    /// The accounting form for a negative number, and a plus sign for a positive one; none for zero.
    case accountingExceptZero
    /// As auto, but no sign for a negative number that rounds to zero.
    case negative
    /// The accounting form for a negative number, but none for one that rounds to zero.
    case accountingNegative

    package var isAccounting: Bool {
        self == .accounting || self == .accountingAlways || self == .accountingExceptZero || self == .accountingNegative
    }
}

/// The symbols that take the place of the signs of a pattern.
/// A final class (the rule on types in CLAUDE.md): made once for a writer, and then only read.
@usableFromInline
package final class NumberAffixSymbols: Sendable {
    package let minus: String
    package let plus: String
    package let percent: String
    package let perMille: String
    package let approximately: String
    /// The text for 1 to 5 currency signs: the symbol, the ISO code, the long name, the formal symbol, the narrow symbol.
    package let currency: [String]

    package init(minus: String = "-", plus: String = "+", percent: String = "%", perMille: String = "\u{2030}",
                 approximately: String = "~", currency: [String] = ["\u{A4}", "XXX", "XXX"]) {
        (self.minus, self.plus, self.percent, self.perMille, self.approximately, self.currency) = (minus, plus, percent, perMille, approximately, currency)
    }

    /// The same symbols with another long name of the currency (the name in the plural form of one number).
    package func withCurrencyName(_ name: String) -> NumberAffixSymbols {
        var texts = currency
        texts[2] = name
        return NumberAffixSymbols(minus: minus, plus: plus, percent: percent, perMille: perMille, approximately: approximately, currency: texts)
    }
}

extension NumberPattern {
    package enum SignType { case positive, positiveWithSign, negative }

    /// resolveSignDisplay of ICU4C. `signum`: -1 negative, 0 zero (with `negativeZero`), 1 positive.
    package static func signType(_ display: SignDisplay, negative: Bool, zero: Bool) -> SignType {
        switch display {
        case .auto, .accounting:
            return negative ? .negative : .positive
        case .always, .accountingAlways:
            return negative ? .negative : .positiveWithSign
        case .exceptZero, .accountingExceptZero:
            return zero ? .positive : negative ? .negative : .positiveWithSign
        case .negative, .accountingNegative:
            return negative && !zero ? .negative : .positive
        case .never:
            return .positive
        }
    }

    /// The prefix or the suffix for a number, with the signs of the locale.
    package func affix(prefix isPrefix: Bool, _ sign: SignType, approximately: Bool = false, perMilleReplacesPercent: Bool = false,
               dropCurrencySigns: Bool = false, _ symbols: NumberAffixSymbols) -> String {
        affixText(prefix: isPrefix, sign, approximately: approximately, perMilleReplacesPercent: perMilleReplacesPercent,
                  dropCurrencySigns: dropCurrencySigns, symbols).text
    }

    /// The affix of the subpattern that a sign uses, with "-" before the prefix where the sign goes, and whether "+" takes
    /// the place of "-" (patternInfoToStringBuilder of ICU4C): the formatter writes it, the parser reads it.
    package func affixSource(prefix isPrefix: Bool, _ sign: SignType, approximately: Bool) -> (raw: String, plusReplacesMinus: Bool) {
        let plusReplacesMinus = sign == .positiveWithSign && !positive.hasPlusSign
        let useNegative = negative != nil && (sign == .negative || (negative!.hasMinusSign && (plusReplacesMinus || approximately)))
        let part = useNegative ? negative! : positive
        var raw = isPrefix ? part.prefix : part.suffix
        // A pattern with no part for negative numbers: the sign goes before the prefix.
        if isPrefix && !useNegative && (sign == .negative || plusReplacesMinus || approximately) { raw = "-" + raw }
        return (raw, plusReplacesMinus)
    }

    /// The prefix or the suffix for a number, with the signs of the locale (patternInfoToStringBuilder and unescape of ICU4C),
    /// and whether it starts or ends with the currency: the space between a currency and a number depends on it.
    package func affixText(prefix isPrefix: Bool, _ sign: SignType, approximately: Bool = false, perMilleReplacesPercent: Bool = false,
                   dropCurrencySigns: Bool = false, _ symbols: NumberAffixSymbols)
        -> (text: String, startsWithCurrency: Bool, endsWithCurrency: Bool, hasCurrency: Bool, hasPercent: Bool) {
        let (raw, plusReplacesMinus) = affixSource(prefix: isPrefix, sign, approximately: approximately)
        var signSymbols = symbols.minus
        if approximately {
            signSymbols = symbols.approximately + (plusReplacesMinus ? symbols.plus : sign == .negative ? symbols.minus : "")
        } else if plusReplacesMinus {
            signSymbols = symbols.plus
        }
        var out = ""
        let scalars = Array(raw.unicodeScalars)
        var index = 0, quoted = false
        var startsWithCurrency = false, endsWithCurrency = false, hasCurrency = false, hasPercent = false
        while index < scalars.count {
            let scalar = scalars[index]
            index += 1
            let before = out.unicodeScalars.count
            defer {
                // What this step added: was it the currency?
                if out.unicodeScalars.count > before {
                    let isCurrency = scalar == "\u{A4}" && !quoted
                    if before == 0 { startsWithCurrency = isCurrency }
                    endsWithCurrency = isCurrency
                }
            }
            if scalar == "'" {
                if index < scalars.count, scalars[index] == "'" {
                    out += "'"
                    index += 1
                } else {
                    quoted.toggle()
                }
                continue
            }
            if quoted {
                out.unicodeScalars.append(scalar)
                continue
            }
            switch scalar {
            case "-": out += signSymbols
            case "+": out += symbols.plus
            case "~": out += symbols.approximately
            case "%":
                // A per mille sign is not a percent (ICU4C's own field: a range collapses a percent, not a per mille).
                out += perMilleReplacesPercent ? symbols.perMille : symbols.percent
                hasPercent = !perMilleReplacesPercent
            case "\u{2030}":
                out += symbols.perMille
            case "\u{A4}":
                var count = 1
                while index < scalars.count, scalars[index] == "\u{A4}" { count += 1; index += 1 }
                // 4 or more signs: U+FFFD (MutablePatternModifier::getSymbol of ICU4C).
                let symbol = dropCurrencySigns ? "" : count <= 3 ? symbols.currency[count - 1] : "\u{FFFD}"
                out += symbol
                // As ICU4C's currency field: only for a symbol that is written (with unit-width-hidden it is empty, and a
                // range does not collapse it as a unit; found 2026-11-26 by the range monkey, seeds 84, 85, 94).
                if !symbol.isEmpty { hasCurrency = true }
            default: out.unicodeScalars.append(scalar)
            }
        }
        return (out, startsWithCurrency, endsWithCurrency, hasCurrency, hasPercent)
    }
}

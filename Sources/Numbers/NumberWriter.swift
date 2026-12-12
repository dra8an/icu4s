// The writer of a number in a locale (decision 117): the digits of its numbering system, the groups, the decimal
// separator, the sign and the text around the number from the locale's pattern, the space between a currency and a digit.
// It is the part of ICU4C's number formatter (i18n/number_formatimpl.cpp, number_grouping.cpp, number_patternmodifier.cpp,
// number_currencysymbols.cpp) that every formatter needs: the small formatters of the core (decimal, percent, scientific)
// and of the modules CompactNumbers and Currencies are made of it and little more, and the lower layer's engine
// (NumberOptionsFormatter, the module NumberSkeletons) writes its text with it. The code of each step is here once.

import Core
import NumberingSystems

/// What a writer is made for, beside its locale. Not copyable (the rule on types in CLAUDE.md): it is only passed into
/// the writer's initializer, so the compiler writes no copy code for it.
package struct NumberWriterRequest: ~Copyable {
    /// The numbering system that the caller asks for; nil: the locale's (or its keyword nu).
    package var numberingSystem: String?
    /// The pattern of the locale: 0 decimal, 1 percent, 2 scientific, 3 currency, 4 accounting.
    package var patternItem = 0
    /// For an amount of money: the currency (its symbols, its own pattern and separators), and how it is written.
    package var currency: (any CurrencyFacts)?
    package var currencyWidth = CurrencyWidth.short
    /// A pattern of the caller that takes the place of the locale's (a DecimalFormat pattern, from NumberSkeletons).
    package var patternOverride: NumberPattern?
    /// The groups: nil is `auto` (`min2` in compact notation).
    package var grouping: NumberGrouping?
    package var isCompact = false
    /// With `grouping` nil: the groups of the pattern, at least 1 digit before a separator (as ICU4C's DecimalFormat).
    package var groupingAsDecimalFormat = false
    /// The group sizes of a DecimalFormat pattern, and its least digits before a separator (-2: the locale's; -3: the
    /// locale's, at least 2).
    package var patternGrouping: (primary: Int, secondary: Int, minimum: Int)?
    package init() {}
}

/// Copies the UTF-8 of a text to `to` and gives its length. Out of line, so that its code is in an app once, for every
/// text the writer puts together (overnight T31: in line, each use added the code of `withUTF8` again, 13 KB in all).
@inline(never)
private func copyUTF8(_ text: String, to: UnsafeMutablePointer<UInt8>) -> Int {
    var text = text
    return text.withUTF8 { bytes in
        if let base = bytes.baseAddress { to.update(from: base, count: bytes.count) }
        return bytes.count
    }
}

/// Writes numbers in a locale. A class: a formatter that holds one is copied as one reference.
@usableFromInline
package final class NumberWriter: Sendable {
    /// The locale that the caller asked for, in canonical form.
    package let requestedLocale: String
    /// True when the data has all that the full data has for the locale.
    package let isComplete: Bool
    /// The numbering system of the digits, for example "latn".
    package let numberingSystem: String
    /// The digits of the numbering system as the data has them, and how it is written when it has none (by rules, by hand).
    package let systemDigits: Digits
    package let digits: [String]
    /// By the item numbers of the table (see DataBuild/tables.py): 0 decimal, 1 group, 2 list, 3 percent, 4 plus,
    /// 5 minus, 6 approximately, 7 exponent, 8 times, 9 per mille, 10 infinity, 11 NaN, 12 time, 13 and 14 the decimal
    /// and the group separator of an amount of money.
    package let symbols: [String]
    package let affixSymbols: NumberAffixSymbols
    /// The pattern: the caller's, or the locale's for the kind of number.
    package let pattern: NumberPattern
    package let groupingPrimary: Int
    package let groupingSecondary: Int
    package let minGrouping: Int
    /// The writer is for an amount of money: the separators of money, and a space between a currency and a digit.
    package let hasCurrency: Bool
    /// The prefix and the suffix of the writer's own pattern and symbols for each sign type (positive, positive with a
    /// sign, negative), with no approximately sign, per mille or dropped currency signs: made once, as ICU4C makes its
    /// modifiers (S2, 2026-11-24: they were made from the pattern for every number). Index: 2 × sign + (0 prefix, 1 suffix).
    let defaultAffixes: [Affix]
    /// A prefix or a suffix, with where its currency is (see `NumberPattern.affixText`).
    @usableFromInline
    package typealias Affix = (text: String, startsWithCurrency: Bool, endsWithCurrency: Bool, hasCurrency: Bool, hasPercent: Bool)

    /// The prefix and the suffix of a pattern with some symbols for each sign type, as `defaultAffixes` has them: for a
    /// formatter that makes the affixes of its other patterns once (compact notation).
    package static func affixes(_ pattern: NumberPattern, _ symbols: NumberAffixSymbols) -> [Affix] {
        [pattern.affixText(prefix: true, .positive, symbols), pattern.affixText(prefix: false, .positive, symbols),
         pattern.affixText(prefix: true, .positiveWithSign, symbols), pattern.affixText(prefix: false, .positiveWithSign, symbols),
         pattern.affixText(prefix: true, .negative, symbols), pattern.affixText(prefix: false, .negative, symbols)]
    }
    /// The UTF-8 that the number is written with, in one array (one allocation): the length of each of the 10 digits,
    /// the digits `digitStride` bytes apart from `digitStart`, the group separator and the decimal separator of the
    /// writer (those of money when it has a currency). The number is written as bytes into one text of known size
    /// (overnight T31, after swift-foundation PR 2515), not appended piece by piece.
    let bytes: [UInt8]
    let digitStart: Int
    let digitStride: Int
    let group: Range<Int>
    let decimal: Range<Int>
    /// The table of numbers and where the locale starts in it, for what only some formatters look up (the range pattern).
    package let numbers: NumbersTable
    package let localeStart: Int?

    /// The numbering system of a formatter: the caller's, else the keyword nu, else the locale's; a system with no
    /// digits in the data is written with the digits of ASCII.
    package static func system(_ numbers: NumbersTable, place: LocaleStart, locale: String, requested: String?) -> (name: String, digits: Digits) {
        let system = requested ?? numbers.system(keyword: LocaleKeywords(locale)["nu"], from: place.start)
        let found = numbers.digits(of: system, from: place.start)
        return (found.digits == nil && system != "latn" ? "latn" : system, found)
    }

    /// `place`: the locale already looked up in the table of numbers, by a caller that has it (nil: the writer looks it up).
    package init(numbers: NumbersTable, locale: String, _ request: borrowing NumberWriterRequest, place given: LocaleStart? = nil) {
        let place = given ?? LocaleStart(table: numbers.table, kind: "numbers", identifier: locale)
        requestedLocale = place.requested
        isComplete = place.isComplete
        let (system, found) = NumberWriter.system(numbers, place: place, locale: locale, requested: request.numberingSystem)
        numberingSystem = system
        systemDigits = found
        let digitTexts = found.digits ?? (0...9).map(String.init)
        digits = digitTexts
        let currency = request.currency
        hasCurrency = currency != nil
        let defaults = [".", ",", ";", "%", "+", "-", "~", "E", "\u{D7}", "\u{2030}", "\u{221E}", "NaN", ":", ".", ","]
        var symbols = defaults
        for item in 0..<defaults.count {
            if let text = numbers.symbol(item, system: system, from: place.start) { symbols[item] = text }
        }
        // The decimal and group separators for currencies are those for numbers when the locale has none.
        for (item, other) in [(13, 0), (14, 1)] where numbers.symbol(item, system: system, from: place.start) == nil {
            symbols[item] = symbols[other]
        }
        // A few currencies have separators of their own in a locale.
        if let currency {
            if let decimal = currency.ownDecimal { symbols[13] = decimal }
            if let group = currency.ownGroup { symbols[14] = group }
        }
        self.symbols = symbols
        let ownAffixSymbols = NumberAffixSymbols(minus: symbols[5], plus: symbols[4], percent: symbols[3], perMille: symbols[9], approximately: symbols[6],
                                              currency: currency.map { [$0.symbol(request.currencyWidth), $0.code, $0.name(.other)] } ?? ["\u{A4}", "XXX", "XXX"])
        affixSymbols = ownAffixSymbols
        // The pattern gives the places of the signs and the sizes of the groups: the pattern of the currency itself, or
        // the pattern for the kind of number.
        let item = request.patternItem
        // A currency's own pattern counts for every kind, also with the name of the currency (as in ICU4C).
        let text = currency?.ownPattern ?? numbers.pattern(item, system: system, from: place.start)
            ?? (item == 0 ? "#,##0.###" : item == 1 ? "#,##0%" : "\u{A4}\u{A0}#,##0.00")
        let pattern = request.patternOverride ?? NumberPattern(text) ?? NumberPattern("#,##0.###")!
        self.pattern = pattern
        // Grouper::setLocaleData of ICU4C.
        let localeMinimum = Int(numbers.minimumGrouping(from: place.start) ?? "1") ?? 1
        var primary = pattern.positive.grouping.primary, secondary = pattern.positive.grouping.secondary
        if secondary == -1 { primary = request.grouping == .onAligned ? 3 : -1 }
        if pattern.positive.grouping.tertiary == -1 { secondary = primary }
        if let sizes = request.patternGrouping, request.grouping == nil {
            // The groups of a pattern. The locale's rule for numbers with 4 digits does not count, if it is not asked for.
            let minimum = sizes.minimum == -2 ? localeMinimum : sizes.minimum == -3 ? max(2, localeMinimum) : max(1, sizes.minimum)
            (groupingPrimary, groupingSecondary, minGrouping) = (sizes.primary, sizes.secondary, minimum)
        } else if request.groupingAsDecimalFormat && request.grouping == nil {
            (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, 1)
        } else {
            switch request.grouping ?? (request.isCompact ? .min2 : .auto) {
            case .off: (groupingPrimary, groupingSecondary, minGrouping) = (-1, -1, 1)
            case .auto: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, localeMinimum)
            case .min2: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, max(2, localeMinimum))
            case .onAligned: (groupingPrimary, groupingSecondary, minGrouping) = (primary, secondary, 1)
            case .thousands: (groupingPrimary, groupingSecondary, minGrouping) = (3, 3, 1)
            }
        }
        let table = NumberWriter.bytes(digitTexts, group: symbols[hasCurrency ? 14 : 1], decimal: symbols[hasCurrency ? 13 : 0])
        (bytes, digitStart, digitStride, group, decimal) = (table.bytes, digitTexts.count, table.stride, table.group, table.decimal)
        self.numbers = numbers
        localeStart = place.start
        defaultAffixes = NumberWriter.affixes(pattern, ownAffixSymbols)
    }

    /// The bytes of `NumberWriter.bytes`: the lengths of the digits, the digits `stride` bytes apart, the group and the
    /// decimal separator.
    @inline(never)
    private static func bytes(_ digits: [String], group: String, decimal: String) -> (bytes: [UInt8], stride: Int, group: Range<Int>, decimal: Range<Int>) {
        var stride = 1
        for digit in digits { stride = Swift.max(stride, digit.utf8.count) }
        let start = digits.count, groupStart = start + digits.count * stride, decimalStart = groupStart + group.utf8.count
        var bytes = [UInt8](repeating: 0, count: decimalStart + decimal.utf8.count)
        bytes.withUnsafeMutableBufferPointer { buffer in
            let base = buffer.baseAddress!
            for index in 0..<digits.count { base[index] = UInt8(copyUTF8(digits[index], to: base + start + index * stride)) }
            _ = copyUTF8(group, to: base + groupStart)
            _ = copyUTF8(decimal, to: base + decimalStart)
        }
        return (bytes, stride, groupStart..<decimalStart, decimalStart..<bytes.count)
    }

    // ------------------------------------------------------------ the pieces of a number

    /// The digits and the text around a number that is already rounded and moved: the number with its groups and
    /// decimal separator, the prefix and the suffix of the pattern with the sign. `pattern` and `affixSymbols`: others
    /// than the writer's (a compact pattern; the name of a currency in the pattern). `sign`: the sign display, where a
    /// plus sign of the number counts as `.always`. `perMille`: the percent sign of the pattern is a per mille sign;
    /// `dropCurrencySigns`: the currency signs of the pattern are left out.
    @usableFromInline
    package func pieces(_ value: DecimalQuantity, pattern given: NumberPattern? = nil, affixSymbols givenSymbols: NumberAffixSymbols? = nil,
                        sign display: SignDisplay = .auto, approximately: Bool = false, perMille: Bool = false,
                        dropCurrencySigns: Bool = false, decimalSeparatorAlways: Bool = false, affixes givenAffixes: [Affix]? = nil) -> NumberPieces {
        let pattern = given ?? self.pattern
        let affixSymbols = givenSymbols ?? self.affixSymbols
        var number = "", tooManyDigits = false
        if value.isInfinite {
            number = symbols[10]
        } else if value.isNaN {
            number = symbols[11]
        } else if value.upperDisplayMagnitude + 1 > NumberPieces.maxDigits || -value.lowerDisplayMagnitude > NumberPieces.maxDigits {
            // ICU4C's kMaxFormattedDigits: an error, and no text.
            tooManyDigits = true
        } else {
            // A pattern can have the currency sign in the place of the decimal separator.
            let showDecimal = value.lowerDisplayMagnitude < 0 || decimalSeparatorAlways
            number = text(of: value, showDecimal: showDecimal, decimal: pattern.positive.hasCurrencyDecimal ? affixSymbols.currency[0] : nil)
        }
        // NaN counts as a zero (Signum of ICU4C): "-NaN" with auto and always, "NaN" with except-zero.
        let sign = NumberPattern.signType(value.plusSign && display == .auto ? .always : display, negative: value.isNegative,
                                          zero: value.isZeroish && !value.isInfinite && !value.wasCutToZero)
        let prefix, suffix: Affix
        // The affixes made once: the writer's own for its own pattern, or those the caller made for `given` (`affixes`).
        if let made = given == nil ? defaultAffixes : givenAffixes, givenSymbols == nil && !approximately && !perMille && !dropCurrencySigns {
            let at = 2 * (sign == .positive ? 0 : sign == .positiveWithSign ? 1 : 2)
            (prefix, suffix) = (made[at], made[at + 1])
        } else {
            prefix = pattern.affixText(prefix: true, sign, approximately: approximately, perMilleReplacesPercent: perMille, dropCurrencySigns: dropCurrencySigns, affixSymbols)
            suffix = pattern.affixText(prefix: false, sign, approximately: approximately, perMilleReplacesPercent: perMille, dropCurrencySigns: dropCurrencySigns, affixSymbols)
        }
        var pieces = NumberPieces()
        pieces.number = number
        (pieces.prefix, pieces.suffix) = (prefix.text, suffix.text)
        (pieces.prefixEndsWithCurrency, pieces.suffixStartsWithCurrency) = (prefix.endsWithCurrency, suffix.startsWithCurrency)
        pieces.hasCurrency = prefix.hasCurrency || suffix.hasCurrency
        pieces.hasPercent = prefix.hasPercent || suffix.hasPercent
        pieces.quantity = value
        // A number that the mode `unnecessary` would have had to round: an error, and no text, as too many digits.
        pieces.tooManyDigits = tooManyDigits || value.isInexact
        return pieces
    }

    /// The digits of a number with its groups and decimal separator, written once into a text of known size: at most a
    /// separator after each integer digit, `digitStride` bytes for each digit, and the digit 0 for a number with no digit
    /// to show. `decimal`: a text in the place of the writer's decimal separator (a currency sign).
    private func text(of value: DecimalQuantity, showDecimal: Bool, decimal: String?) -> String {
        let upper = value.upperDisplayMagnitude, lower = value.lowerDisplayMagnitude
        let integers = Swift.max(upper + 1, 0), fraction = Swift.max(-lower, 0)
        // The exact size, so that a short number is a small string with no memory of its own (up to 15 bytes); the
        // digits' size exact when all digits have the same length (always so in CLDR's numbering systems).
        // The separators that groupsAt puts at the positions primary, primary + secondary, ... up to `upper`.
        // The count must not be short (the text is written into exactly that room): any other group sizes are counted.
        var groups = 0
        if groupingPrimary > 0 && groupingSecondary > 0 {
            if upper >= groupingPrimary && upper - groupingPrimary + 1 >= minGrouping { groups = 1 + (upper - groupingPrimary) / groupingSecondary }
        } else if groupingPrimary != -1 && groupingPrimary != 0 && upper > 0 {
            for magnitude in 1...upper where groupsAt(magnitude, upper) { groups += 1 }
        }
        let digits = integers + fraction == 0 && !showDecimal ? 1 : integers + fraction
        return bytes.withUnsafeBufferPointer { bytes in
            let decimalCount = !showDecimal ? 0 : decimal?.utf8.count ?? self.decimal.count
            let capacity = digits * digitStride + groups * group.count + decimalCount
            return String(unsafeUninitializedCapacity: capacity) { buffer in
                var at = 0
                func put(_ range: Range<Int>) {
                    for i in range { buffer[at] = bytes[i]; at += 1 }
                }
                func digit(_ d: Int) {
                    let start = digitStart + d * digitStride
                    put(start..<start + Int(bytes[d]))
                }
                var magnitude = upper
                while magnitude >= 0 {
                    digit(Int(value.digit(magnitude)))
                    // A group separator after the digit at `magnitude`.
                    if magnitude > 0 && groupsAt(magnitude, upper) { put(group) }
                    magnitude -= 1
                }
                if showDecimal {
                    if let decimal { at += copyUTF8(decimal, to: buffer.baseAddress! + at) } else { put(self.decimal) }
                }
                magnitude = -1
                while magnitude >= lower {
                    digit(Int(value.digit(magnitude)))
                    magnitude -= 1
                }
                if at == 0 { digit(0) }
                return at
            }
        }
    }

    /// One number from its pieces, with padding to a width (Padder::padAndApply of ICU4C) when `padding` is given.
    @usableFromInline
    package func assemble(_ pieces: NumberPieces, padding: (width: Int, text: String, position: Int)? = nil) -> String {
        let joining = pieces.outerPattern
        guard let padding else {
            // The usual case: the prefix, the number, the exponent and the suffix written once into one text.
            let text = withAffixes(pieces, pieces.number, exponent: pieces.exponent)
            return joining.map { icuSimpleFormat($0, [text]) } ?? text
        }
        var number = pieces.number + pieces.exponent
        // Padding to a width: the width counts the number and what is around it, but not the space between a currency
        // and a digit. Padding next to the number goes in before that space is looked for.
        var before = "", after = ""
        let around = pieces.prefix.unicodeScalars.count + pieces.suffix.unicodeScalars.count
            + (joining.map { icuSimpleFormat($0, [""]).unicodeScalars.count } ?? 0)
        let needed = padding.width - around - number.unicodeScalars.count
        if needed > 0 {
            let pad = String(repeating: padding.text, count: needed)
            switch padding.position {
            case 0: before = pad
            case 1: number = pad + number
            case 2: number += pad
            default: after = pad
            }
        }
        var text = withAffixes(pieces, number)
        if let joining { text = icuSimpleFormat(joining, [text]) }
        return before.isEmpty && after.isEmpty ? text : before + text + after
    }

    /// Whether a no-break space goes after the prefix and before the suffix, around a number whose first and last
    /// characters are `first` and `last`: between a currency and a digit when the currency does not end with a symbol,
    /// "USD 12", but "$12" (CurrencySpacingEnabledModifier of ICU4C; the rule of root in CLDR, which no locale changes).
    private func currencySpaces(_ pieces: NumberPieces, first: Unicode.Scalar?, last: Unicode.Scalar?) -> (afterPrefix: Bool, beforeSuffix: Bool) {
        guard hasCurrency, let first, let last else { return (false, false) }
        let afterPrefix = pieces.prefixEndsWithCurrency && (pieces.prefix.unicodeScalars.last.map(NumberWriter.isNoSymbolOrSpace) ?? false)
            && first.properties.generalCategory == .decimalNumber
        let beforeSuffix = pieces.suffixStartsWithCurrency && (pieces.suffix.unicodeScalars.first.map(NumberWriter.isNoSymbolOrSpace) ?? false)
            && last.properties.generalCategory == .decimalNumber
        return (afterPrefix, beforeSuffix)
    }

    /// The prefix and the suffix for a text, with the spaces between a currency and a digit (for a range of numbers).
    package func affixes(_ pieces: NumberPieces, _ inner: String) -> (prefix: String, suffix: String) {
        let (afterPrefix, beforeSuffix) = currencySpaces(pieces, first: inner.unicodeScalars.first, last: inner.unicodeScalars.last)
        return (afterPrefix ? pieces.prefix + "\u{A0}" : pieces.prefix, beforeSuffix ? "\u{A0}" + pieces.suffix : pieces.suffix)
    }

    /// The prefix and the suffix around a text, with the spaces between a currency and a digit.
    package func withAffixes(_ pieces: NumberPieces, _ inner: String) -> String { withAffixes(pieces, inner, exponent: "") }

    /// The prefix, the number, the exponent and the suffix in one text, its room reserved.
    private func withAffixes(_ pieces: NumberPieces, _ number: String, exponent: String) -> String {
        var (afterPrefix, beforeSuffix) = (false, false)
        if hasCurrency {
            (afterPrefix, beforeSuffix) = currencySpaces(pieces, first: (number.isEmpty ? exponent : number).unicodeScalars.first,
                                                         last: (exponent.isEmpty ? number : exponent).unicodeScalars.last)
        }
        if pieces.prefix.isEmpty && pieces.suffix.isEmpty && exponent.isEmpty && !afterPrefix && !beforeSuffix { return number }
        var text = pieces.prefix
        text.reserveCapacity(pieces.prefix.utf8.count + number.utf8.count + exponent.utf8.count + pieces.suffix.utf8.count + 4)
        if afterPrefix { text += "\u{A0}" }
        text += number
        text += exponent
        if beforeSuffix { text += "\u{A0}" }
        text += pieces.suffix
        return text
    }

    /// The set "not a symbol and not a separator" of CLDR's rule for the space after a currency.
    static func isNoSymbolOrSpace(_ scalar: Unicode.Scalar) -> Bool {
        // The currency signs of ICU4C 80's Unicode data that the standard library's older tables do not have yet (the
        // rufiyaa, UAE dirham and Omani rial signs, in CLDR's symbols); found 2026-11-25 by the currency monkey.
        if (0x20C2...0x20C4).contains(scalar.value) { return false }
        switch scalar.properties.generalCategory {
        case .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol, .spaceSeparator, .lineSeparator, .paragraphSeparator: return false
        default: return true
        }
    }

    /// Pattern_White_Space of Unicode (PatternProps::isWhiteSpace of ICU4C).
    package static func isPatternWhiteSpace(_ scalar: Unicode.Scalar) -> Bool {
        [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x85, 0x200E, 0x200F, 0x2028, 0x2029].contains(scalar.value)
    }

    /// Grouper::groupAtPosition of ICU4C: a separator at the left of the digit at a power of 10.
    private func groupsAt(_ position: Int, _ upperDisplayMagnitude: Int) -> Bool {
        if groupingPrimary == -1 || groupingPrimary == 0 { return false }
        let beyond = position - groupingPrimary
        return beyond >= 0 && beyond % groupingSecondary == 0 && upperDisplayMagnitude - groupingPrimary + 1 >= minGrouping
    }

    // ------------------------------------------------------------ scientific notation

    /// The text of an exponent: the exponent symbol, the sign, and the digits (at least `minDigits`), written once into
    /// a text of known size. Out of line: the formatters that call `scientific` do not each get its code.
    @inline(never)
    private func exponentText(_ exponent: Int, sign display: SignDisplay, minDigits: Int) -> String {
        let sign = exponent < 0 && display != .never ? symbols[5] : exponent >= 0 && display == .always ? symbols[4] : ""
        // The digits: at least `minDigits` of them, their bytes counted from the last digit.
        var left = abs(exponent), count = 0, length = 0
        while left > 0 || count < minDigits { length += Int(bytes[left % 10]); count += 1; left /= 10 }
        let symbol = symbols[7]
        return String(unsafeUninitializedCapacity: symbol.utf8.count + sign.utf8.count + length) { buffer in
            var at = copyUTF8(symbol, to: buffer.baseAddress!)
            at += copyUTF8(sign, to: buffer.baseAddress! + at)
            // From the last digit back to the first.
            var end = at + length, rest = abs(exponent)
            for _ in 0..<count {
                let d = rest % 10, size = Int(bytes[d]), start = digitStart + d * digitStride
                rest /= 10
                end -= size
                for i in 0..<size { buffer[end + i] = bytes[start + i] }
            }
            return at + length
        }
    }

    /// ScientificHandler of ICU4C: moves the number so that it has one digit before the decimal point (1 to 3 digits with
    /// an interval of 3; all of `interval` with `requireMinInteger`), rounds it with `round`, and again when the rounding
    /// gives one digit more. Sets the exponent of the number, and gives the text of the exponent ("E-3"); "" for a number
    /// that is not finite. `zeroFraction`: for 0 with `requireMinInteger`, the digits after the decimal point to show
    /// instead of rounding (a pattern like "00.000E0").
    @usableFromInline
    package func scientific(_ value: inout DecimalQuantity, interval: Int, requireMinInteger: Bool, zeroFraction: Int?,
                            minExponentDigits: Int, exponentSign: SignDisplay, round: (inout DecimalQuantity) -> Void) -> String {
        var exponent = 0
        if value.isNaN || value.isInfinite {
            return ""
        } else if value.isZeroish {
            if requireMinInteger, let zeroFraction { value.minFraction = zeroFraction } else { round(&value) }
        } else {
            func multiplier(_ magnitude: Int) -> Int {
                let shown = requireMinInteger ? interval : interval <= 1 ? 1 : ((magnitude % interval + interval) % interval) + 1
                return shown - magnitude - 1
            }
            let magnitude = value.magnitude
            var chosen = multiplier(magnitude)
            value.adjustMagnitude(chosen)
            round(&value)
            if !value.isZeroish && value.magnitude != magnitude + chosen {
                let other = multiplier(magnitude + 1)
                if other != chosen {
                    value.adjustMagnitude(other - chosen)
                    round(&value)
                    chosen = other
                }
            }
            exponent = -chosen
        }
        // A number that is not finite has no exponent.
        if value.isNaN || value.isInfinite { return "" }
        value.exponent = exponent
        return exponentText(exponent, sign: exponentSign, minDigits: minExponentDigits)
    }
}

// ------------------------------------------------------------ rounding

/// RoundingImpl::apply of ICU4C: rounds a number for a precision, and sets the zeros that it shows after the decimal
/// point. The precision of a currency (`.currency`) is resolved by the caller, which knows the currency.
@usableFromInline
package func applyPrecision(_ precision: NumberPrecision, to value: inout DecimalQuantity, mode: RoundingMode, hideTrailingZerosIfWhole: Bool) {
    if value.isNaN || value.isInfinite { return }
    let noLimit = Int.min
    func fractionMagnitude(_ max: Int?) -> Int { max.map { -$0 } ?? noLimit }
    func significantMagnitude(_ max: Int?) -> Int { max.map { (value.isZeroish ? 0 : value.magnitude) - $0 + 1 } ?? noLimit }
    func displayFraction(_ min: Int) -> Int { min == 0 ? Int.max : -min }
    func displaySignificant(_ min: Int) -> Int { (value.isZeroish ? 0 : value.magnitude) - min + 1 }
    var minFraction = 0
    switch precision {
    case .unlimited, .currency:
        break
    case .fraction(let min, let max):
        value.round(toMagnitude: fractionMagnitude(max), mode)
        minFraction = Swift.max(0, -displayFraction(min))
    case .significant(let min, let max):
        value.round(toMagnitude: significantMagnitude(max), mode)
        minFraction = Swift.max(0, -displaySignificant(min))
        if value.isZeroish && min > 0 { value.minInteger = Swift.max(value.minInteger, 1) }
    case .fractionAndSignificant(let minFrac, let maxFrac, let minSig, let maxSig, let relaxed, let retain):
        let byFraction = fractionMagnitude(maxFrac)
        var bySignificant = significantMagnitude(maxSig)
        let magnitude = relaxed ? Swift.min(byFraction, bySignificant) : Swift.max(byFraction, bySignificant)
        if !value.isZeroish {
            let upper = value.magnitude
            value.round(toMagnitude: magnitude, mode)
            if !value.isZeroish && value.magnitude != upper && byFraction == bySignificant { bySignificant += 1 }
        }
        let displayByFraction = displayFraction(minFrac), displayBySignificant = displaySignificant(minSig)
        let display: Int
        if retain {
            display = Swift.min(displayByFraction, displayBySignificant)
        } else if relaxed {
            display = bySignificant <= byFraction ? displayBySignificant : displayByFraction
        } else {
            display = bySignificant <= byFraction ? displayByFraction : displayBySignificant
        }
        minFraction = Swift.max(0, -display)
    case .increment(let increment, let magnitude, let min):
        if increment == 1 {
            value.round(toMagnitude: magnitude, mode)
        } else if increment == 5 {
            value.round(toMagnitude: magnitude, mode, nickel: true)
        } else {
            value.round(toIncrement: increment, magnitude: magnitude, mode)
        }
        minFraction = min
    }
    // With "hide trailing zeros if whole", the zeros stay only when the number has a fraction.
    if !hideTrailingZerosIfWhole || value.lowerDisplayMagnitudeOfDigits < 0 { value.minFraction = minFraction }
}

/// The rounding of compact notation by default (ICU4C): a whole number of the unit, or 2 significant digits.
package let compactPrecision = NumberPrecision.fractionAndSignificant(minFraction: 0, maxFraction: 0, minSignificant: 1, maxSignificant: 2,
                                                                    relaxed: true, retainTrailingZeros: true)

// ------------------------------------------------------------ what other formatters share

extension NumberWriter {
    /// The text of the pieces of a number; empty for a number with more digits than ICU4C writes.
    package func text(_ pieces: NumberPieces) -> String { pieces.tooManyDigits ? "" : assemble(pieces) }
}

/// A formatter that writes the pieces of one number: the engine of the lower layer and the small formatters. A range of
/// numbers (the module NumberRanges) is made of the pieces of its 2 ends.
package protocol NumberPiecesWriter: Sendable {
    var writer: NumberWriter { get }
    /// The plural form of a range from those of its ends (3 digits for each pair), for a unit or a currency name.
    var pluralRanges: String { get }
    /// The pieces of a number as the formatter writes it; `approximately`: with the approximately sign ("~5").
    func pieces(_ value: DecimalQuantity, approximately: Bool) -> NumberPieces
    /// The text of the pieces (with the formatter's padding).
    func assemble(_ pieces: NumberPieces) -> String
}

extension DecimalQuantity {
    /// The lowest power of 10 that has a digit: below 0 when the number has a fraction.
    package var lowerDisplayMagnitudeOfDigits: Int { isZeroish ? 0 : magnitude - precision + 1 }
}

extension NumbersTable {
    /// A pattern of the locale for a numbering system (see DataBuild/tables.py: the set 3). When no locale of the
    /// chain has it, root says where else to look (the set 4): the pattern of "latn", or the currency pattern.
    package func pattern(_ item: Int, system: String, from start: Int?) -> String? {
        guard var code = numberingSystemCode(system), let root = table.locales.locale("und".utf8) else { return nil }
        var item = item
        for _ in 0..<4 {
            if let found = table.find(from: start, key: code << 24 | 3 << 16 | item) { return table.string(found.reference) }
            guard let reference = table.reference(locale: root, key: code << 24 | 4 << 16 | item) else { return nil }
            // "latn/0": the system and the item.
            let bytes = Array(table.string(reference).utf8)
            guard let slash = bytes.firstIndex(of: 0x2F), let nextCode = numberingSystemCode(String(decoding: bytes[..<slash], as: UTF8.self)),
                  let nextItem = decimalInteger(bytes[(slash + 1)...]) else { return nil }
            (code, item) = (nextCode, nextItem)
        }
        return nil
    }

    /// The fewest digits before the first group separator that a number must have to get separators at all.
    package func minimumGrouping(from start: Int?) -> String? {
        table.find(from: start, key: 4).map { table.string($0.reference) }
    }
}

/// The pieces of one formatted number, as ICU4C's NumberFormatterImpl has them before it joins them: the digits, the
/// exponent (the inner modifier), the prefix and the suffix of the pattern (the middle one), the pattern of a unit or a
/// currency name (the outer one).
@usableFromInline
package struct NumberPieces {
    package var number = ""
    @usableFromInline
    package var exponent = ""
    @usableFromInline
    package var exponentValue: Int?
    package var prefix = "", suffix = ""
    package var prefixEndsWithCurrency = false, suffixStartsWithCurrency = false
    /// The affixes have a currency, a percent or per mille sign (the fields that the collapse "unit" looks for).
    package var hasCurrency = false, hasPercent = false
    /// The number as it was rounded, for the comparison of 2 numbers.
    package var quantity = DecimalQuantity(0)
    /// The pattern of a unit or of a currency name for each plural form (in the order of PluralCategory), and the
    /// form of this number. nil: none.
    package var outer: [String?]?
    package var outerCategory = 5

    package var outerPattern: String? { outer.flatMap { $0[outerCategory] } }
    /// The number has more digits before or after the decimal separator than ICU4C writes (kMaxFormattedDigits):
    /// ICU4C gives U_ILLEGAL_ARGUMENT_ERROR, and the library no text.
    @usableFromInline
    package var tooManyDigits = false
    package static let maxDigits = 999_999

    package init() {}
}

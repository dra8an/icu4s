// The parse of ICU4C's NumberParserImpl::parseGreedy in strict mode, with the matchers that strict parsing makes
// (numparse_impl.cpp, numparse_decimal.cpp, numparse_scientific.cpp, numparse_symbols.cpp, numparse_affixes.cpp,
// numparse_compositions.cpp, numparse_validators.cpp, numparse_parsednumber.cpp; overnight T21, decision 228).

import Numbers

/// What a parse found (ICU4C's ParsedNumber), as plain numbers: where the number's digits are in the text, and
/// indexes for the affixes and the currency.
struct ParsedNumber {
    static let negative: UInt16 = 0x1, percent: UInt16 = 0x2, perMille: UInt16 = 0x4, hasExponent: UInt16 = 0x8,
               hasDecimalSeparator: UInt16 = 0x20, nan: UInt16 = 0x40, infinity: UInt16 = 0x80, fail: UInt16 = 0x100
    /// The affix that matched: an index into the rules' affix patterns; `none` (ICU4C's bogus string) or `empty`.
    static let none = -1, empty = -2

    var charEnd = 0
    var flags: UInt16 = 0
    /// Whether the number has digits (ICU4C's quantity that is not bogus), and where they are: the digits of the text
    /// from `numberStart` to `numberEnd`, with `digitsAfterDecimal` after the decimal separator.
    var hasQuantity = false
    var numberStart = 0, numberEnd = 0, digitsAfterDecimal = 0
    /// The exponent read after the number; `exponentMakesZero`: an exponent below -2^31 (ICU4C clears the number).
    var exponent = 0
    var exponentMakesZero = false
    var prefix = ParsedNumber.none, suffix = ParsedNumber.none
    /// The currency: -1 none, 0 the formatter's, 1... the others of the rules.
    var currency = -1

    var seenNumber: Bool { hasQuantity || flags & (ParsedNumber.nan | ParsedNumber.infinity) != 0 }
    var success: Bool { charEnd > 0 && flags & ParsedNumber.fail == 0 }
}

/// A parse of one text: the text in UTF-16, the segment's start and end (ICU4C's StringSegment), and the rules.
struct NumberParse {
    let text: [UInt16]
    let rules: NumberParseRules
    var at = 0
    var end: Int

    init(_ text: [UInt16], _ rules: NumberParseRules) {
        (self.text, self.rules, end) = (text, rules, text.count)
    }

    // MARK: - The segment

    var length: Int { end - at }

    /// StringSegment::getCodePoint: the code point at the start, -1 for a lone surrogate.
    var codePoint: Int64 {
        guard at < end else { return -1 }
        let lead = text[at]
        if UTF16.isLeadSurrogate(lead) && at + 1 < end {
            let trail = text[at + 1]
            return UTF16.isTrailSurrogate(trail) ? Int64(0x10000 + ((UInt32(lead) - 0xD800) << 10) + (UInt32(trail) - 0xDC00)) : Int64(lead)
        }
        return UTF16.isLeadSurrogate(lead) || UTF16.isTrailSurrogate(lead) ? -1 : Int64(lead)
    }

    func startsWith(_ set: ParseSet) -> Bool {
        let c = codePoint
        return c >= 0 && set.contains(UInt32(c))
    }

    /// StringSegment::startsWith(string): the first code points are the same (folded).
    func startsWith(_ string: [UInt16]) -> Bool {
        guard !string.isEmpty, length > 0 else { return false }
        let c = codePoint
        return c >= 0 && ParseText.equalFolded(UInt32(c), ParseText.firstCodePoint(string))
    }

    func startsWith(codePoint other: UInt32) -> Bool {
        let c = codePoint
        return c >= 0 ? ParseText.equalFolded(UInt32(c), other) : false
    }

    /// StringSegment::getCommonPrefixLength: code unit by code unit, folded.
    func commonPrefixLength(_ string: [UInt16]) -> Int {
        var offset = 0
        while offset < min(length, string.count) {
            guard ParseText.equalFolded(UInt32(text[at + offset]), UInt32(string[offset])) else { break }
            offset += 1
        }
        return offset
    }

    mutating func advanceCodePoint() {
        let c = codePoint
        at += c > 0xFFFF ? 2 : 1
    }

    // MARK: - The parse

    /// The matchers of the main loop, in ICU4C's order: the affix matchers, the currency, NaN, infinity, the
    /// ignorables, the decimal number, the exponent.
    static let nanMatcher = -10, infinityMatcher = -11, ignorablesMatcher = -12, decimalMatcher = -13,
               scientificMatcher = -14, currencyMatcher = -15

    var matchers: [Int] {
        var list = Array(rules.affixMatchers.indices)
        if rules.currency != nil { list.append(NumberParse.currencyMatcher) }
        list += [NumberParse.nanMatcher, NumberParse.infinityMatcher, NumberParse.ignorablesMatcher, NumberParse.decimalMatcher,
                 NumberParse.scientificMatcher]
        return list
    }

    /// parseGreedy, then the matchers' and the validators' post-processing.
    mutating func parse(from start: Int = 0) -> ParsedNumber {
        var result = ParsedNumber()
        at = start
        let matchers = self.matchers
        var index = 0
        while index < matchers.count {
            if length == 0 { break }
            let matcher = matchers[index]
            guard smokeTest(matcher) else {
                index += 1
                continue
            }
            let initial = at
            match(matcher, &result)
            index = at != initial ? 0 : index + 1
        }
        // The affix matchers' post-processing, then the validators: a number, both affixes, the currency, the scale.
        for matcher in rules.affixMatchers {
            if matched(matcher.prefix, result.prefix) && matched(matcher.suffix, result.suffix) {
                if result.prefix == ParsedNumber.none { result.prefix = ParsedNumber.empty }
                if result.suffix == ParsedNumber.none { result.suffix = ParsedNumber.empty }
                if matcher.negative { result.flags |= ParsedNumber.negative }
            }
        }
        if !result.seenNumber { result.flags |= ParsedNumber.fail }
        if result.prefix == ParsedNumber.none || result.suffix == ParsedNumber.none { result.flags |= ParsedNumber.fail }
        if rules.currency != nil && result.currency < 0 { result.flags |= ParsedNumber.fail }
        return result
    }

    func matched(_ affix: Int, _ found: Int) -> Bool { affix == found && affix != ParsedNumber.empty }

    func smokeTest(_ matcher: Int) -> Bool {
        switch matcher {
        case NumberParse.nanMatcher: return startsWith(rules.nan)
        case NumberParse.infinityMatcher: return startsWith(.infinitySign) || startsWith(rules.infinity)
        case NumberParse.ignorablesMatcher: return startsWith(.strictIgnorables)
        case NumberParse.scientificMatcher: return startsWith(rules.exponent)
        case NumberParse.currencyMatcher: return currencySmokeTest()
        case NumberParse.decimalMatcher:
            let c = codePoint
            if rules.digitStrings.isEmpty && rules.bothSeparatorsInSets { return c >= 0 && ParseSet.digitOrAllSeparators(UInt32(c)) }
            if c >= 0 && (isSeparator(UInt32(c)) || ParseText.decimalDigit(UInt32(c)) >= 0) { return true }
            return rules.digitStrings.contains { startsWith($0) }
        default:
            let affix = rules.affixMatchers[matcher]
            return (affix.prefix >= 0 && seriesSmokeTest(affix.prefix)) || (affix.suffix >= 0 && seriesSmokeTest(affix.suffix))
        }
    }

    /// The decimal matcher's separator set: the grouping set, and the decimal set unless both are sets of ICU4C.
    func isSeparator(_ c: UInt32) -> Bool {
        if rules.bothSeparatorsInSets { return rules.groupingSet.contains(c) }
        return rules.groupingSet.contains(c) || rules.decimalSet.contains(c)
            || (rules.groupingCodePoint != 0 && c == rules.groupingCodePoint) || (rules.decimalCodePoint != 0 && c == rules.decimalCodePoint)
    }

    mutating func match(_ matcher: Int, _ result: inout ParsedNumber) {
        switch matcher {
        case NumberParse.nanMatcher:
            if !result.seenNumber { matchSymbol(rules.nan, .none, flag: ParsedNumber.nan, &result) }
        case NumberParse.infinityMatcher:
            if result.flags & ParsedNumber.infinity == 0 { matchSymbol(rules.infinity, .infinitySign, flag: ParsedNumber.infinity, &result) }
        case NumberParse.ignorablesMatcher:
            if startsWith(.strictIgnorables) { advanceCodePoint() }
        case NumberParse.decimalMatcher: matchDecimal(&result)
        case NumberParse.scientificMatcher: matchScientific(&result)
        case NumberParse.currencyMatcher: matchCurrency(&result)
        default: matchAffix(rules.affixMatchers[matcher], &result)
        }
    }

    // MARK: - Symbols

    /// SymbolMatcher::match: the symbol's string (unless the set has it as one code point), or a code point of the set.
    /// `flag`: what accepting it sets (0: only the characters read).
    @discardableResult
    mutating func matchSymbol(_ string: [UInt16], _ set: ParseSet, flag: UInt16, _ result: inout ParsedNumber) -> Bool {
        if !string.isEmpty && !set.contains(string) {
            let overlap = commonPrefixLength(string)
            if overlap == string.count {
                at += overlap
                result.flags |= flag
                result.charEnd = at
                return true
            }
        }
        let c = codePoint
        if c >= 0 && set.contains(UInt32(c)) {
            advanceCodePoint()
            result.flags |= flag
            result.charEnd = at
            return true
        }
        return false
    }

    // MARK: - Affixes

    /// AffixMatcher::match: the prefix before the number, the suffix after it (with the same prefix).
    mutating func matchAffix(_ matcher: (prefix: Int, suffix: Int, negative: Bool), _ result: inout ParsedNumber) {
        if !result.seenNumber {
            guard result.prefix == ParsedNumber.none, matcher.prefix >= 0 else { return }
            let initial = at
            matchSeries(matcher.prefix, &result)
            if at != initial { result.prefix = matcher.prefix }
        } else {
            guard result.suffix == ParsedNumber.none, matcher.suffix >= 0, matched(matcher.prefix, result.prefix) else { return }
            let initial = at
            matchSeries(matcher.suffix, &result)
            if at != initial { result.suffix = matcher.suffix }
        }
    }

    /// SeriesMatcher::match: every token in turn (no ignorables between them: exact affixes), or nothing.
    mutating func matchSeries(_ pattern: Int, _ result: inout ParsedNumber) {
        let backup = result
        let initial = at
        let tokens = rules.affixPatterns[pattern]
        var index = 0
        while index < tokens.count {
            let tokenStart = at
            if length != 0 { matchToken(tokens[index], &result) }
            guard at != tokenStart else {
                at = initial
                result = backup
                return
            }
            index += 1
            if index < tokens.count && at != result.charEnd && result.charEnd > tokenStart { at = result.charEnd }
        }
    }

    func seriesSmokeTest(_ pattern: Int) -> Bool {
        guard let first = rules.affixPatterns[pattern].first else { return false }
        switch first.kind {
        case AffixToken.codePoint: return startsWith(codePoint: first.value)
        case AffixToken.minus: return startsWith(.minusSign) || startsWith(rules.minus)
        case AffixToken.plus: return startsWith(.plusSign) || startsWith(rules.plus)
        case AffixToken.approximately: return startsWith(.approximatelySign) || startsWith(rules.approximately)
        case AffixToken.percent: return startsWith(.percentSign) || startsWith(rules.percent)
        case AffixToken.perMille: return startsWith(.perMilleSign) || startsWith(rules.perMille)
        default: return currencySmokeTest()
        }
    }

    mutating func matchToken(_ token: AffixToken, _ result: inout ParsedNumber) {
        switch token.kind {
        case AffixToken.codePoint:
            if startsWith(codePoint: token.value) {
                advanceCodePoint()
                result.charEnd = at
            }
        case AffixToken.minus: matchSymbol(rules.minus, .minusSign, flag: ParsedNumber.negative, &result)
        case AffixToken.plus: matchSymbol(rules.plus, .plusSign, flag: 0, &result)
        case AffixToken.approximately: matchSymbol(rules.approximately, .approximatelySign, flag: 0, &result)
        case AffixToken.percent:
            if result.flags & ParsedNumber.percent == 0 { matchSymbol(rules.percent, .percentSign, flag: ParsedNumber.percent, &result) }
        case AffixToken.perMille:
            if result.flags & ParsedNumber.perMille == 0 { matchSymbol(rules.perMille, .perMilleSign, flag: ParsedNumber.perMille, &result) }
        default: matchCurrency(&result)
        }
    }

    // MARK: - The number

    /// A digit at the start: its value and its length in code units, or nil (a decimal digit of Unicode, or one of the
    /// numbering system's digit strings).
    func digit() -> (value: Int, length: Int)? {
        guard length > 0 else { return nil }
        let c = codePoint
        if c >= 0 {
            let value = ParseText.decimalDigit(UInt32(c))
            if value >= 0 { return (value, c > 0xFFFF ? 2 : 1) }
        }
        for (value, string) in rules.digitStrings.enumerated() where !string.isEmpty {
            if commonPrefixLength(string) == string.count { return (value, string.count) }
        }
        return nil
    }

    /// DecimalMatcher::validateGroup with strict grouping.
    func validGroup(_ separatorType: Int, _ count: Int, primary: Bool) -> Bool {
        switch separatorType {
        case -1, 2: return true
        case 0: return primary || (count != 0 && count <= rules.grouping2)
        default: return count == (primary ? rules.grouping1 : rules.grouping2)
        }
    }

    /// DecimalMatcher::match, strict: groups of the pattern's sizes, the separators of the locale (or of ICU4C's strict
    /// sets), the number all its digits or none.
    mutating func matchDecimal(_ result: inout ParsedNumber) {
        guard !result.seenNumber else { return }
        let initial = at
        var hasDigits = false
        var digitsAfterDecimal = 0
        var decimalString: [UInt16]? = nil, groupingString: [UInt16]? = nil
        var groupOffset = 0, groupType = 0, groupCount = 0
        var previousOffset = -1, previousType = -1, previousCount = -1
        var failed = false
        while length > 0 {
            if let (_, length) = digit() {
                at += length
                hasDigits = true
                groupCount += 1
                if decimalString != nil { digitsAfterDecimal += 1 }
                continue
            }
            var isDecimal = false, isGrouping = false
            let c = codePoint
            if decimalString == nil && !rules.decimalSeparator.isEmpty
                && commonPrefixLength(rules.decimalSeparator) == rules.decimalSeparator.count {
                isDecimal = true
                decimalString = rules.decimalSeparator
            }
            if let grouping = groupingString, commonPrefixLength(grouping) == grouping.count { isGrouping = true }
            if !rules.groupingDisabled && groupingString == nil && decimalString == nil && !rules.groupingSeparator.isEmpty
                && commonPrefixLength(rules.groupingSeparator) == rules.groupingSeparator.count {
                isGrouping = true
                groupingString = rules.groupingSeparator
            }
            if !isGrouping && decimalString == nil && c >= 0
                && (rules.decimalSet.contains(UInt32(c)) || (rules.decimalCodePoint != 0 && UInt32(c) == rules.decimalCodePoint)) {
                isDecimal = true
                decimalString = c > 0xFFFF ? Array(String(Unicode.Scalar(UInt32(c))!).utf16) : [UInt16(c)]
            }
            if !rules.groupingDisabled && groupingString == nil && decimalString == nil && c >= 0
                && (rules.groupingSet.contains(UInt32(c)) || (rules.groupingCodePoint != 0 && UInt32(c) == rules.groupingCodePoint)) {
                isGrouping = true
                groupingString = c > 0xFFFF ? Array(String(Unicode.Scalar(UInt32(c))!).utf16) : [UInt16(c)]
            }
            if !isDecimal && !isGrouping { break }
            if isDecimal && rules.integerOnly { break }
            if groupType == 2 && isGrouping { break }
            let previousValid = validGroup(previousType, previousCount, primary: false)
            let currentValid = validGroup(groupType, groupCount, primary: true)
            if !previousValid || (isDecimal && !currentValid) {
                if !(isGrouping && groupCount == 0) { failed = true }
                break
            } else if groupCount == 0 && groupType == 1 {
                break
            } else {
                previousOffset = groupOffset
                previousCount = groupCount
                previousType = isDecimal ? -1 : groupType
            }
            if groupCount != 0 { groupOffset = at }
            groupType = isGrouping ? 1 : 2
            groupCount = 0
            at += isGrouping ? groupingString!.count : decimalString!.count
        }
        if groupType != 2 && groupCount == 0 {
            at = groupOffset
            groupOffset = previousOffset
            groupType = previousType
            groupCount = previousCount
            previousType = 0
            previousCount = 1
        }
        if !failed && groupType != 2
            && (!validGroup(previousType, previousCount, primary: false) || !validGroup(groupType, groupCount, primary: true)) {
            failed = true
        }
        guard hasDigits && !failed else {
            at = initial
            return
        }
        result.hasQuantity = true
        result.numberStart = initial
        result.numberEnd = at
        result.digitsAfterDecimal = digitsAfterDecimal
        if decimalString != nil { result.flags |= ParsedNumber.hasDecimalSeparator }
        result.charEnd = at
    }

    /// ScientificMatcher::match: the exponent separator, ignorables, a sign, ignorables, and digits.
    mutating func matchScientific(_ result: inout ParsedNumber) {
        guard result.seenNumber, result.flags & ParsedNumber.hasExponent == 0 else { return }
        let initial = at
        let overlap = commonPrefixLength(rules.exponent)
        guard overlap == rules.exponent.count, length != overlap else { return }
        at += overlap
        if startsWith(.strictIgnorables) { advanceCodePoint() }
        guard length > 0 else { at = initial; return }
        var sign = 1
        if startsWith(.minusSign) {
            sign = -1
            advanceCodePoint()
        } else if startsWith(.plusSign) {
            advanceCodePoint()
        } else if startsWith(rules.exponentMinus) {
            guard commonPrefixLength(rules.exponentMinus) == rules.exponentMinus.count else { at = initial; return }
            sign = -1
            at += rules.exponentMinus.count
        } else if startsWith(rules.exponentPlus) {
            guard commonPrefixLength(rules.exponentPlus) == rules.exponentPlus.count else { at = initial; return }
            at += rules.exponentPlus.count
        }
        guard length > 0 else { at = initial; return }
        if startsWith(.strictIgnorables) { advanceCodePoint() }
        guard length > 0 else { at = initial; return }
        // The exponent's digits (a decimal matcher with no grouping, integers only).
        let digitsStart = at
        var value: Int64 = 0, fits = true
        while let (digit, length) = digit() {
            at += length
            let (times, overflow1) = value.multipliedReportingOverflow(by: 10)
            let (sum, overflow2) = times.addingReportingOverflow(Int64(digit))
            if overflow1 || overflow2 { fits = false } else { value = sum }
        }
        guard at != digitsStart else { at = initial; return }
        if result.hasQuantity {
            if !fits || value > Int64(Int32.max) || abs(Int64(result.exponent) + Int64(sign) * value) > Int64(Int32.max) {
                if sign < 0 { result.exponentMakesZero = true } else { result.flags |= ParsedNumber.infinity; result.hasQuantity = false }
            } else {
                result.exponent += sign * Int(value)
            }
        }
        result.charEnd = at
        result.flags |= ParsedNumber.hasExponent
    }

    // MARK: - The value

    /// The value of a parse: the digits of the number, read again from the text; nil for NaN and the infinities, which
    /// `DecimalNumber` does not have (decision 228).
    func value(_ result: ParsedNumber) -> DecimalNumber? {
        guard result.success, result.flags & (ParsedNumber.nan | ParsedNumber.infinity) == 0, result.hasQuantity else { return nil }
        var digits = ""
        var reader = self
        reader.at = result.numberStart
        reader.end = result.numberEnd
        while reader.length > 0 {
            if let (digit, length) = reader.digit() {
                digits.unicodeScalars.append(Unicode.Scalar(UInt8(48 + digit)))
                reader.at += length
            } else {
                reader.advanceCodePoint()
            }
        }
        var magnitude = -result.digitsAfterDecimal + result.exponent
        if result.exponentMakesZero { (digits, magnitude) = ("0", 0) }
        magnitude -= rules.magnitudeDivisor    // MultiplierParseHandler: the pattern's scale, whatever was read
        let negative = result.flags & ParsedNumber.negative != 0
        guard let number = DecimalNumber((negative ? "-" : "") + digits + "e" + String(magnitude)) else { return nil }
        return number.trimmedStart().trimmedEnd()
    }

    // MARK: - Currencies (step 3 of T21)

    /// CombinedCurrencyMatcher::smokeTest: always.
    func currencySmokeTest() -> Bool { rules.currency != nil }

    /// CombinedCurrencyMatcher::match: the space after a number, the currency, the space before a number.
    mutating func matchCurrency(_ result: inout ParsedNumber) {
        guard let names = rules.currency, result.currency < 0 else { return }
        let initial = at
        if result.seenNumber && commonPrefixLength(names.insert) == names.insert.count { at += names.insert.count }
        matchCurrencyName(names, &result)
        guard result.currency >= 0 else {
            at = initial
            return
        }
        if !result.seenNumber && commonPrefixLength(names.insert) == names.insert.count { at += names.insert.count }
    }

    /// CombinedCurrencyMatcher::matchCurrency: the formatter's symbol (case sensitive), its ISO code, then the
    /// currencies of the data (uprv_parseCurrency: the names in capitals, the symbols as they are).
    mutating func matchCurrencyName(_ names: CurrencyParseNames, _ result: inout ParsedNumber) {
        if !names.symbol.isEmpty {
            var overlap = 0
            while overlap < min(length, names.symbol.count) && text[at + overlap] == names.symbol[overlap] { overlap += 1 }
            if overlap == names.symbol.count {
                at += overlap
                result.currency = 0
                result.charEnd = at
                return
            }
        }
        if !names.isoCode.isEmpty && commonPrefixLength(names.isoCode) == names.isoCode.count {
            at += names.isoCode.count
            result.currency = 0
            result.charEnd = at
            return
        }
        let input = Array(text[at..<min(end, at + 100)])
        let upper = Array(String(decoding: input, as: UTF16.self).uppercased().utf16.prefix(100))
        let textLength = min(100, upper.count)
        let (nameLength, nameIndex) = CurrencyParseNames.search(names.names, upper, textLength)
        let (symbolLength, symbolIndex) = CurrencyParseNames.search(names.symbols, input, textLength)
        var found = -1, consumed = 0
        if nameLength >= symbolLength && nameIndex != -1 {
            (found, consumed) = (names.names[nameIndex].code, nameLength)
        } else if symbolLength >= nameLength && symbolIndex != -1 {
            (found, consumed) = (names.symbols[symbolIndex].code, symbolLength)
        }
        guard found >= 0, consumed > 0 else { return }
        at = min(end, at + consumed)
        result.currency = found
        result.charEnd = at
    }
}

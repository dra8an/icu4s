// ICU4C's number parser in its strict mode (i18n/numparse_*.cpp, NumberParserImpl::createParserFromProperties with
// PARSE_MODE_STRICT, the greedy parse that DecimalFormat::parse runs), on the settings of icu4s's number writer: the
// formatter's symbols, pattern and groups, so that a parser reads what its formatter writes (overnight T21, decisions
// 218, 219, 228).
//
// The matchers of ICU4C are cases of a switch, its ParsedNumber plain numbers (the project's copy rule): the digits of
// the number are read again from the text at the end, which strict grouping allows (a number is all its digits or none).
// Offsets are UTF-16 code units, as ICU4C's parse position.

import Core
import Numbers

/// The rules of a parser, made once from a formatter's writer: a final class of lets.
package final class NumberParseRules: Sendable {
    // The parse flags of ICU4C that strict parsing leaves to the settings.
    let groupingDisabled: Bool
    let integerOnly: Bool
    /// The separators (the monetary ones for a currency pattern) and the sets that also count as them.
    let groupingSeparator: [UInt16], decimalSeparator: [UInt16]
    let groupingSet: ParseSet, decimalSet: ParseSet
    /// The single code points of separators that are in no set of ICU4C (else 0).
    let groupingCodePoint: UInt32, decimalCodePoint: UInt32
    /// The lead set of the decimal matcher's smoke test: digits or all separators when both separators are in sets.
    let bothSeparatorsInSets: Bool
    /// The digits of the numbering system when its zero is not a decimal digit of Unicode (hanidec), else empty.
    let digitStrings: [[UInt16]]
    let grouping1: Int, grouping2: Int
    let minus: [UInt16], plus: [UInt16], percent: [UInt16], perMille: [UInt16], approximately: [UInt16]
    let nan: [UInt16], infinity: [UInt16], exponent: [UInt16]
    /// The custom signs of the exponent (a sign that is not in ICU4C's sets), else empty.
    let exponentMinus: [UInt16], exponentPlus: [UInt16]
    /// The affix patterns (ICU4C's AffixPatternMatcher): their tokens and their pattern strings, which say whether two
    /// are the same and order the affix matchers.
    let affixPatterns: [[AffixToken]]
    let affixPatternLengths: [Int]
    /// ICU4C's AffixMatcher: a prefix and a suffix (indexes into `affixPatterns`, -1 for none) and whether it is
    /// negative; longest prefix first, then longest suffix.
    let affixMatchers: [(prefix: Int, suffix: Int, negative: Bool)]
    /// The power of 10 that the value is divided by: 2 for a percent pattern, 3 for per mille.
    let magnitudeDivisor: Int
    /// For a currency: the currency's own strings and those of the other currencies of the data.
    let currency: CurrencyParseNames?

    package init(writer: NumberWriter, integerOnly: Bool = false, currency: CurrencyParseNames? = nil) {
        let symbols = writer.symbols
        let pattern = writer.pattern
        let monetary = currency != nil || pattern.positive.hasCurrencySign
        grouping1 = writer.groupingPrimary
        grouping2 = writer.groupingSecondary
        groupingDisabled = grouping1 <= 0
        self.integerOnly = integerOnly
        groupingSeparator = Array((monetary ? symbols[14] : symbols[1]).utf16)
        decimalSeparator = Array((monetary ? symbols[13] : symbols[0]).utf16)
        // DecimalMatcher's sets (strict separators): the strict comma or period set that has the separator, else
        // ICU4C's other grouping separators for the grouping separator, else the separator alone.
        var groupingSet = ParseSet.choose(groupingSeparator, .strictComma, .strictPeriod)
        if groupingSet == .none { groupingSet = ParseSet.choose(groupingSeparator, .otherGrouping, .none) }
        let decimalSet = ParseSet.choose(decimalSeparator, .strictComma, .strictPeriod)
        (self.groupingSet, self.decimalSet) = (groupingSet, decimalSet)
        groupingCodePoint = groupingSet == .none ? ParseText.firstCodePoint(groupingSeparator) : 0
        decimalCodePoint = decimalSet == .none ? ParseText.firstCodePoint(decimalSeparator) : 0
        bothSeparatorsInSets = groupingSet != .none && decimalSet != .none
        let zero = ParseText.firstCodePoint(Array(writer.digits[0].utf16))
        let zeroIsDigit = writer.digits[0].unicodeScalars.count == 1 && ParseText.decimalDigit(zero) == 0
        digitStrings = zeroIsDigit ? [] : writer.digits.map { Array($0.utf16) }
        let affixSymbols = writer.affixSymbols
        minus = Array(affixSymbols.minus.utf16)
        plus = Array(affixSymbols.plus.utf16)
        percent = Array(affixSymbols.percent.utf16)
        perMille = Array(affixSymbols.perMille.utf16)
        approximately = Array(affixSymbols.approximately.utf16)
        nan = Array(symbols[11].utf16)
        infinity = Array(symbols[10].utf16)
        exponent = Array(symbols[7].utf16)
        exponentMinus = ParseSet.minusSign.contains(minus) ? [] : minus
        exponentPlus = ParseSet.plusSign.contains(plus) ? [] : plus
        magnitudeDivisor = pattern.positive.hasPercentSign ? 2 : pattern.positive.hasPerMilleSign ? 3 : 0
        self.currency = currency

        // AffixMatcherWarehouse::createAffixMatchers, strict (full and exact affixes, no unpaired ones): the positive
        // and the negative affixes, each also without the currency when the currency's symbol can be empty.
        var patterns: [String] = [], tokens: [[AffixToken]] = []
        func index(_ text: String) -> Int {
            if text.isEmpty { return -1 }
            if let found = patterns.firstIndex(of: text) { return found }
            patterns.append(text)
            tokens.append(AffixToken.tokens(text))
            return patterns.count - 1
        }
        var matchers: [(prefix: Int, suffix: Int, negative: Bool)] = []
        var positive = (prefix: -1, suffix: -1)
        let dropOptions = pattern.positive.hasCurrencySign && (currency?.hasEmptySymbol ?? false) ? [false, true] : [false]
        for sign in [NumberPattern.SignType.positive, .negative] {
            for drop in dropOptions {
                let prefix = index(pattern.affixPattern(prefix: true, sign, dropCurrencySigns: drop))
                let suffix = index(pattern.affixPattern(prefix: false, sign, dropCurrencySigns: drop))
                if sign == .positive && !drop {
                    positive = (prefix, suffix)
                } else if prefix == positive.prefix && suffix == positive.suffix {
                    continue
                }
                matchers.append((prefix, suffix, sign == .negative))
            }
        }
        affixPatterns = tokens
        affixPatternLengths = patterns.map { $0.utf16.count }
        // A stable sort: longest prefix first, then longest suffix (AffixMatcher::compareTo, a bubble sort in ICU4C).
        let lengths = affixPatternLengths
        func length(_ index: Int) -> Int { index < 0 ? 0 : lengths[index] }
        affixMatchers = matchers.enumerated().sorted { a, b in
            let (x, y) = (a.element, b.element)
            if length(x.prefix) != length(y.prefix) { return length(x.prefix) > length(y.prefix) }
            if length(x.suffix) != length(y.suffix) { return length(x.suffix) > length(y.suffix) }
            return a.offset < b.offset
        }.map { $0.element }
    }
}

/// A token of an affix pattern (AffixUtils of ICU4C): a sign, a currency, or a code point.
struct AffixToken: Sendable {
    static let codePoint: UInt8 = 0, minus: UInt8 = 1, plus: UInt8 = 2, approximately: UInt8 = 3, percent: UInt8 = 4,
               perMille: UInt8 = 5, currency: UInt8 = 6
    let kind: UInt8
    let value: UInt32

    /// AffixUtils::iterateWithConsumer: quotes, "''", and the symbols outside quotes.
    static func tokens(_ pattern: String) -> [AffixToken] {
        var out: [AffixToken] = []
        var quoted = false
        let scalars = Array(pattern.unicodeScalars)
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            index += 1
            if scalar == "'" {
                if index < scalars.count && scalars[index] == "'" {
                    out.append(AffixToken(kind: codePoint, value: 0x27))
                    index += 1
                } else {
                    quoted.toggle()
                }
                continue
            }
            if quoted {
                out.append(AffixToken(kind: codePoint, value: scalar.value))
                continue
            }
            switch scalar {
            case "-": out.append(AffixToken(kind: minus, value: 0))
            case "+": out.append(AffixToken(kind: plus, value: 0))
            case "~": out.append(AffixToken(kind: approximately, value: 0))
            case "%": out.append(AffixToken(kind: percent, value: 0))
            case "\u{2030}": out.append(AffixToken(kind: perMille, value: 0))
            case "\u{A4}":
                while index < scalars.count && scalars[index] == "\u{A4}" { index += 1 }
                out.append(AffixToken(kind: currency, value: 0))
            default: out.append(AffixToken(kind: codePoint, value: scalar.value))
            }
        }
        return out
    }
}

/// ICU4C's static sets of the number parser (static_unicode_sets.cpp, root's "parse" data of ICU4C 80).
enum ParseSet: UInt8, Sendable {
    case none, strictIgnorables, comma, period, strictComma, strictPeriod, otherGrouping, minusSign, plusSign,
         percentSign, perMilleSign, infinitySign, approximatelySign

    func contains(_ c: UInt32) -> Bool {
        switch self {
        case .none: return false
        case .strictIgnorables: return c == 0x061C || c == 0x200E || c == 0x200F || (0x202A...0x202E).contains(c) || (0x2066...0x2069).contains(c)
        case .comma: return [0x2C, 0xFF0C, 0xFE50, 0xFE10, 0x2E41, 0x060C, 0x066B, 0x3001, 0xFE51, 0xFF64, 0xFE11].contains(c)
        case .period: return [0x2E, 0xFF0E, 0x2024, 0xFE52, 0x3002, 0xFF61, 0xFE12].contains(c)
        case .strictComma: return [0x2C, 0xFF0C, 0xFE50, 0xFE10, 0x2E41, 0x066B].contains(c)
        case .strictPeriod: return [0x2E, 0xFF0E, 0x2024, 0xFE52, 0xFF61].contains(c)
        case .otherGrouping:
            return [0x066C, 0x2018, 0x20, 0xA0, 0x202F, 0x205F, 0x3000, 0x27, 0xFF07, 0x2019, 0x055A, 0x1FBD, 0x1FBF, 0x02BC].contains(c)
                || (0x2000...0x200A).contains(c)
        case .minusSign: return [0x2D, 0xFF0D, 0xFE63, 0x2010, 0x2011, 0x2012, 0x2013, 0x2212, 0x207B, 0x208B, 0x2796].contains(c)
        case .plusSign: return [0x2B, 0xFF0B, 0xFB29, 0xFE62, 0x207A, 0x208A, 0x2795].contains(c)
        case .percentSign: return [0x25, 0xFF05, 0xFE6A, 0x066A].contains(c)
        case .perMilleSign: return c == 0x2030 || c == 0x0609
        case .infinitySign: return c == 0x221E
        case .approximatelySign: return [0x223C, 0x7E, 0x2248, 0x2243, 0x7D04].contains(c)
        }
    }

    /// UnicodeSet::contains(string): the string is one code point of the set.
    func contains(_ text: [UInt16]) -> Bool {
        guard !text.isEmpty, ParseText.codePointLength(text, 0) == text.count else { return false }
        return contains(ParseText.firstCodePoint(text))
    }

    /// The lenient union of digits and all separators (DIGITS_OR_ALL_SEPARATORS: the strict decimal matcher's lead set
    /// in ICU4C 80, which takes the lenient union there).
    static func digitOrAllSeparators(_ c: UInt32) -> Bool {
        ParseText.decimalDigit(c) >= 0 || ParseSet.comma.contains(c) || ParseSet.period.contains(c) || ParseSet.otherGrouping.contains(c)
    }

    /// unisets::chooseFrom: the first of two sets that has the string as one code point.
    static func choose(_ text: [UInt16], _ first: ParseSet, _ second: ParseSet) -> ParseSet {
        first.contains(text) ? first : second.contains(text) ? second : .none
    }
}

/// The text helpers of ICU4C's StringSegment, on UTF-16 code units, with case folding (the parse is not case
/// sensitive, ICU4C's default).
enum ParseText {
    static func codePointLength(_ text: [UInt16], _ at: Int) -> Int {
        at + 1 < text.count && UTF16.isLeadSurrogate(text[at]) && UTF16.isTrailSurrogate(text[at + 1]) ? 2 : 1
    }

    static func firstCodePoint(_ text: [UInt16]) -> UInt32 {
        guard let first = text.first else { return 0 }
        if text.count > 1 && UTF16.isLeadSurrogate(first) && UTF16.isTrailSurrogate(text[1]) {
            return 0x10000 + ((UInt32(first) - 0xD800) << 10) + (UInt32(text[1]) - 0xDC00)
        }
        return UInt32(first)
    }

    /// u_digit(c, 10) for a decimal digit of Unicode (general category Nd), else -1.
    static func decimalDigit(_ c: UInt32) -> Int {
        guard let scalar = Unicode.Scalar(c), scalar.properties.generalCategory == .decimalNumber,
              let value = scalar.properties.numericValue else { return -1 }
        return Int(value)
    }

    /// u_foldCase(c, U_FOLD_CASE_DEFAULT): the standard library's lowercase mapping when it is one code point, and the
    /// simple case foldings that it does not give (CaseFolding.txt of Unicode 16, status C and S, where they differ
    /// from the lowercase mapping). Decided alone (QUESTIONS.md, T21): the CaseMapping product would bring its data
    /// into every parsing app.
    static func fold(_ c: UInt32) -> UInt32 {
        if c < 0x80 { return c >= 0x41 && c <= 0x5A ? c + 0x20 : c }
        var low = 0, high = foldRuns.count
        while low < high {
            let middle = (low + high) / 2
            if foldRuns[middle].last < c { low = middle + 1 } else { high = middle }
        }
        if low < foldRuns.count && foldRuns[low].first <= c { return UInt32(Int64(c) + Int64(foldRuns[low].delta)) }
        guard let scalar = Unicode.Scalar(c) else { return c }
        let lower = scalar.properties.lowercaseMapping.unicodeScalars
        return lower.count == 1 ? lower.first!.value : c
    }

    static func equalFolded(_ a: UInt32, _ b: UInt32) -> Bool { a == b || fold(a) == fold(b) }

    /// The code points whose simple case folding (CaseFolding.txt of ICU4C 80, Unicode 18) is not the standard library's
    /// lowercase mapping, in runs with the same difference: (first, last, folded minus the code point). Made from the
    /// file and the standard library of 2026-12-06 (the Cherokee capitals fold to themselves: their small letters fold
    /// to them).
    static let foldRuns: [(first: UInt32, last: UInt32, delta: Int32)] = [
        (0x00B5, 0x00B5, 775),
        (0x017F, 0x017F, -268),
        (0x0345, 0x0345, 116),
        (0x03C2, 0x03C2, 1),
        (0x03D0, 0x03D0, -30),
        (0x03D1, 0x03D1, -25),
        (0x03D5, 0x03D5, -15),
        (0x03D6, 0x03D6, -22),
        (0x03F0, 0x03F0, -54),
        (0x03F1, 0x03F1, -48),
        (0x03F5, 0x03F5, -64),
        (0x13A0, 0x13F5, 0),
        (0x13F8, 0x13FD, -8),
        (0x1C80, 0x1C80, -6222),
        (0x1C81, 0x1C81, -6221),
        (0x1C82, 0x1C82, -6212),
        (0x1C83, 0x1C84, -6210),
        (0x1C85, 0x1C85, -6211),
        (0x1C86, 0x1C86, -6204),
        (0x1C87, 0x1C87, -6180),
        (0x1C88, 0x1C88, 35267),
        (0x1E9B, 0x1E9B, -58),
        (0x1FBE, 0x1FBE, -7173),
        (0x1FD3, 0x1FD3, -7235),
        (0x1FE3, 0x1FE3, -7219),
        (0xA7DD, 0xA7DD, -42342),
        (0xA7E2, 0xA7E2, -42342),
        (0xAB6C, 0xAB6D, -33),
        (0xAB70, 0xABBF, -38864),
        (0xFB05, 0xFB05, 1),
        (0x1DF40, 0x1DF40, 1),
        (0x1DF48, 0x1DF48, 1),
        (0x1DF4A, 0x1DF4A, 1),
        (0x1DF4D, 0x1DF4D, 1),
        (0x1DF51, 0x1DF51, 1),
        (0x1DF68, 0x1DF68, 1),
        (0x1DF6A, 0x1DF6A, 1),
        (0x1DF6C, 0x1DF6C, 1),
        (0x1DF6E, 0x1DF6E, 1),
        (0x1DF72, 0x1DF72, 1),
        (0x1DF74, 0x1DF74, 1),
        (0x1DF76, 0x1DF76, 1),
        (0x1DF78, 0x1DF78, 1),
        (0x1DF7A, 0x1DF7A, 1),
        (0x1DF7C, 0x1DF7C, 1),
        (0x1DF7E, 0x1DF7E, 1),
        (0x1DF95, 0x1DF95, -122550),
    ]
}

/// The currencies that a currency parser reads (CombinedCurrencyMatcher and uprv_parseCurrency of ICU4C): the
/// formatter's currency by its symbol (case sensitive) and its ISO code, and every currency of the locale's data by its
/// symbols, ISO codes and names (decision 219: the currencies that the app's data has). A final class of lets.
package final class CurrencyParseNames: Sendable {
    /// The codes; 0 is the formatter's currency.
    let codes: [String]
    let symbol: [UInt16], isoCode: [UInt16]
    /// The text between a currency and a number (CLDR's currency spacing: a no-break space).
    let insert: [UInt16] = [0xA0]
    /// ICU4C's sorted lists: the names in capitals (each at the length of the name before, as ICU4C keeps it) and the
    /// symbols with the ISO codes and their equivalents; with the index of their code.
    let names: [(units: [UInt16], code: Int)]
    let symbols: [(units: [UInt16], code: Int)]
    var hasEmptySymbol: Bool { symbol.isEmpty }

    /// `currencies`: the currencies of the locale's data, each with its symbol, name and plural names; the formatter's
    /// currency is `code` with `symbol`.
    package init(code: String, symbol: String, currencies: [(code: String, symbol: String?, name: String?, plurals: [String])]) {
        var codes = [code]
        var index: [String: Int] = [code: 0]
        func number(_ code: String) -> Int {
            if let found = index[code] { return found }
            codes.append(code)
            index[code] = codes.count - 1
            return codes.count - 1
        }
        var names: [(units: [UInt16], code: Int)] = [], symbols: [(units: [UInt16], code: Int)] = []
        for currency in currencies {
            let at = number(currency.code)
            if let symbol = currency.symbol {
                symbols.append((Array(symbol.utf16), at))
                for other in CurrencyParseNames.equivalents(symbol) { symbols.append((Array(other.utf16), at)) }
            }
            if let name = currency.name { names.append((CurrencyParseNames.upper(name), at)) }
            symbols.append((Array(currency.code.utf16), at))
            for plural in currency.plurals { names.append((CurrencyParseNames.upper(plural), at)) }
        }
        func before(_ a: (units: [UInt16], code: Int), _ b: (units: [UInt16], code: Int)) -> Bool {
            for i in 0..<min(a.units.count, b.units.count) where a.units[i] != b.units[i] { return a.units[i] < b.units[i] }
            return a.units.count < b.units.count
        }
        self.codes = codes
        self.names = names.sorted(by: before)
        self.symbols = symbols.sorted(by: before)
        self.symbol = Array(symbol.utf16)
        isoCode = Array(code.utf16)
    }

    /// The name in capitals, at its length before (ICU4C's toUpperCase in collectCurrencyNames keeps the length of the
    /// name; what is beyond the capitals is zero here).
    static func upper(_ name: String) -> [UInt16] {
        let length = name.utf16.count
        var units = Array(name.uppercased().utf16.prefix(length))
        while units.count < length { units.append(0) }
        return units
    }

    /// The symbols that ICU4C takes as the same (root's parse sets of currencies: getCurrSymbolsEquiv).
    static func equivalents(_ symbol: String) -> [String] {
        let groups = [["$", "\u{FF04}", "\u{FE69}"], ["\u{A3}", "\u{FFE1}", "\u{20A4}"], ["\u{20B9}", "Rp", "Rs", "\u{20A8}"],
                      ["\u{A5}", "\u{FFE5}"], ["\u{20A9}", "\u{FFE6}"]]
        guard let group = groups.first(where: { $0.contains(symbol) }) else { return [] }
        return group.filter { $0 != symbol }
    }

    /// searchCurrencyName of ICU4C: the longest name of a sorted list that the text starts with, by its binary search
    /// for each character and a linear search when fewer than 10 names are left.
    static func search(_ list: [(units: [UInt16], code: Int)], _ text: [UInt16], _ textLength: Int) -> (length: Int, index: Int) {
        var maxLength = 0, maxIndex = -1
        var begin = 0, end = list.count - 1
        for index in 0..<textLength {
            let key = index < text.count ? text[index] : 0
            let match = binarySearch(list, index, key, &begin, &end)
            if begin == -1 { break }
            if match != -1 { (maxLength, maxIndex) = (index + 1, match) }
            if end - begin < 10 {
                for candidate in begin...max(begin, end) where candidate <= end {
                    let name = list[candidate].units
                    if name.count > maxLength && name.count <= textLength && name.count <= text.count
                        && Array(text[0..<name.count]) == name {
                        (maxLength, maxIndex) = (name.count, candidate)
                    }
                }
                break
            }
        }
        return (maxLength, maxIndex)
    }

    static func binarySearch(_ list: [(units: [UInt16], code: Int)], _ index: Int, _ key: UInt16, _ begin: inout Int, _ end: inout Int) -> Int {
        var first = begin, last = end
        while first <= last {
            let mid = (first + last) / 2
            let name = list[mid].units
            if index >= name.count {
                first = mid + 1
            } else if key > name[index] {
                first = mid + 1
            } else if key < name[index] {
                last = mid - 1
            } else {
                var l = begin, r = mid
                while l < r {
                    let m = (l + r) / 2
                    if index >= list[m].units.count || list[m].units[index] < key { l = m + 1 } else { r = m }
                }
                begin = l
                l = mid
                r = end
                while l < r {
                    let m = (l + r) / 2
                    if list[m].units.count < index {
                        l = m + 1
                    } else if index < list[m].units.count && list[m].units[index] > key {
                        r = m
                    } else {
                        l = m + 1
                    }
                }
                end = index < list[r].units.count && list[r].units[index] > key ? r - 1 : r
                return list[begin].units.count == index + 1 ? begin : -1
            }
        }
        begin = -1
        end = -1
        return -1
    }
}

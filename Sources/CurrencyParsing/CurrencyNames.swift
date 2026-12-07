// The currencies that a currency parser reads (overnight T21, decision 228): CombinedCurrencyMatcher and
// uprv_parseCurrency of ICU4C (i18n/numparse_currency.cpp, common/ucurr.cpp), behind NumberParsing's CurrencyMatching,
// so that a parser of plain numbers carries none of it.

import ParsingCore
import NumberParsing

/// The currencies that a currency parser reads (CombinedCurrencyMatcher and uprv_parseCurrency of ICU4C): the
/// formatter's currency by its symbol (case sensitive) and its ISO code, and every currency of the locale's data by its
/// symbols, ISO codes and names (decision 219: the currencies that the app's data has). A final class of lets.
package final class CurrencyParseNames: CurrencyMatching {
    /// The codes; 0 is the formatter's currency.
    package let codes: [String]
    let symbol: [UInt16], isoCode: [UInt16]
    /// ICU4C's sorted lists: the names in capitals (each at the length of the name before, as ICU4C keeps it) and the
    /// symbols with the ISO codes and their equivalents; with the index of their code.
    let names: [(units: [UInt16], code: Int)]
    let symbols: [(units: [UInt16], code: Int)]
    package var hasEmptySymbol: Bool { symbol.isEmpty }
    /// The ASCII characters that start a name or a symbol: bits 0–63 and 64–127.
    let asciiStarts: (UInt64, UInt64)

    func startsSome(_ unit: UInt16) -> Bool {
        unit < 64 ? asciiStarts.0 & (1 << UInt64(unit)) != 0 : asciiStarts.1 & (1 << UInt64(unit - 64)) != 0
    }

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
        var starts: (UInt64, UInt64) = (0, 0)
        for entry in self.names + self.symbols {
            guard let unit = entry.units.first, unit < 0x80 else { continue }
            if unit < 64 { starts.0 |= 1 << UInt64(unit) } else { starts.1 |= 1 << UInt64(unit - 64) }
        }
        asciiStarts = starts
    }

    /// CombinedCurrencyMatcher::matchCurrency: the formatter's symbol (case sensitive), its ISO code, then the
    /// currencies of the data (uprv_parseCurrency: the names in capitals, the symbols as they are).
    package func match(_ text: [UInt16], _ start: Int, _ end: Int) -> (length: Int, currency: Int)? {
        let length = end - start
        guard length > 0 else { return nil }
        if !symbol.isEmpty && symbol.count <= length && Array(text[start..<start + symbol.count]) == symbol { return (symbol.count, 0) }
        if !isoCode.isEmpty && isoCode.count <= length
            && (0..<isoCode.count).allSatisfy({ ParseText.equalFolded(UInt32(text[start + $0]), UInt32(isoCode[$0])) }) {
            return (isoCode.count, 0)
        }
        // An ASCII character that starts no name (in capitals) and no symbol: no search ("1" before a number).
        let first = text[start]
        if first < 0x80 {
            let upper = first >= 0x61 && first <= 0x7A ? first - 0x20 : first
            if !startsSome(first) && !startsSome(upper) { return nil }
        }
        let input = Array(text[start..<min(end, start + 100)])
        let upper = Array(String(decoding: input, as: UTF16.self).uppercased().utf16.prefix(100))
        let textLength = min(100, upper.count)
        let (nameLength, nameIndex) = CurrencyParseNames.search(names, upper, textLength)
        let (symbolLength, symbolIndex) = CurrencyParseNames.search(symbols, input, textLength)
        if nameLength >= symbolLength && nameIndex != -1 && nameLength > 0 { return (nameLength, names[nameIndex].code) }
        if symbolLength >= nameLength && symbolIndex != -1 && symbolLength > 0 { return (symbolLength, symbols[symbolIndex].code) }
        return nil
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

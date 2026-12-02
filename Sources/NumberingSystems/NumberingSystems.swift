// The kind "numbers", first part: the numbering system of a locale and its digits.
// A key is a numbering system (0: none), a set and an item (see DataBuild/tables.py).

import CData
import Core

/// The digits of one numbering system, and the minus sign of the locale for it.
package struct Digits: Sendable {
    /// The name of the system, for example "latn".
    package let system: String
    /// The 10 digits, from 0 to 9. nil for the digits of ASCII.
    package let digits: [String]?
    /// The minus sign of the locale for the system. In Arabic it has a mark for the direction of the text.
    package var minusSign = "-"
    /// For a system written by rules ("hant", "armn"): the rules, and the symbols of the locale for the decimal
    /// patterns in them (decimal, group, minus, with a tab between them). nil for any other system.
    package var rules: (text: String, symbols: String)?

    /// A whole number, with the minus sign of the locale when it is below 0.
    package func signed(_ value: Int, minimum: Int = 1) -> String {
        value < 0 ? minusSign + text(-value, minimum: minimum) : text(value, minimum: minimum)
    }
    /// True when this version can write numbers in the system.
    /// Digits by place (latn, arab, thai, ...), not numbers by a rule (roman, hebr).
    package var isPositional: Bool { digits != nil || system == "latn" }
    package var isSupported: Bool { digits != nil || rules != nil || ["latn", "roman", "romanlow", "jpanyear", "hebr", "hanidays"].contains(system) }

    // Decision 91.
    /// A number written by the rules of a system, through the engine of the product RuleNumbers.
    /// nil when the app has no engine (its data has no such system) or the rules cannot be read.
    package static func byRules(_ value: Double, rules: String, symbols: String) -> String? {
        guard let engine = icu4s_rule_numbers_hook() else { return nil }
        var buffer = [CChar](repeating: 0, count: 256)
        var length = engine(rules, symbols, value, &buffer, Int32(buffer.count))
        if length < 0 { return nil }
        if Int(length) >= buffer.count {
            buffer = [CChar](repeating: 0, count: Int(length) + 1)
            length = engine(rules, symbols, value, &buffer, Int32(buffer.count))
        }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// A number in Hebrew letters, as the rules of CLDR for "hebr" write it: a geresh after one letter,
    /// gershayim before the last of more letters; 15 and 16 are 9 + 6 and 9 + 7; the last of more letters
    /// has its final form; the thousands come first, with a geresh after them; 298, 304, 344, 698, 744 in CLDR's other
    /// order (found 2026-12-02 by CLDR's test data). From 0 to 999,999.
    static func hebrew(_ value: Int) -> String? {
        // 0: the item 0 (gershayim) and a geresh, as the rule "0: =%hebrew-item=׳" of CLDR.
        if value == 0 { return "\u{05F4}\u{05F3}" }
        guard value >= 1 && value <= 999_999 else { return nil }
        /// The letters of a number from 1 to 999, with the marks. A single letter gets a geresh only when `alone`.
        func letters(_ value: Int, alone: Bool) -> String {
            // The numbers whose letters would spell a word of ill omen, which CLDR's rules write in another order (298
            // not "רצח", 344 not "שמד", ...), with the gershayim and without a final form.
            if let reordered = [298: "רח״צ", 304: "ד״ש", 344: "שד״מ", 698: "תרח״צ", 744: "תשד״מ"][value] { return reordered }
            let hundreds = ["", "ק", "ר", "ש", "ת", "תק", "תר", "תש", "תת", "תתק"]
            let tens = ["", "י", "כ", "ל", "מ", "נ", "ס", "ע", "פ", "צ"]
            let ones = ["", "א", "ב", "ג", "ד", "ה", "ו", "ז", "ח", "ט"]
            let finals: [UnicodeScalar: UnicodeScalar] = ["כ": "ך", "מ": "ם", "נ": "ן", "פ": "ף", "צ": "ץ"]
            let rest = value % 100
            let text = hundreds[value / 100] + (rest == 15 ? "טו" : rest == 16 ? "טז" : tens[rest / 10] + ones[rest % 10])
            var scalars = Array(text.unicodeScalars)
            if scalars.count == 1 { return text + (alone ? "\u{05F3}" : "") }
            if let final = finals[scalars[scalars.count - 1]] { scalars[scalars.count - 1] = final }
            var out = ""
            for (index, scalar) in scalars.enumerated() {
                if index == scalars.count - 1 { out += "\u{05F4}" }
                out.unicodeScalars.append(scalar)
            }
            return out
        }
        if value < 1000 { return letters(value, alone: true) }
        return letters(value / 1000, alone: false) + "\u{05F3}" + (value % 1000 == 0 ? "" : letters(value % 1000, alone: true))
    }

    package static let latin = Digits(system: "latn", digits: nil)

    /// A day of a month of the Chinese calendar, as the rules of CLDR for "hanidays" write it:
    /// 初一 to 初十, 十一 to 二十, 廿一 to 廿九, 三十, 卅一. nil above 99: then the digits of ASCII.
    static func chineseDay(_ value: Int) -> String? {
        let digits = ["〇", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
        /// The spelled number of the rules, 1 to 99.
        func spelled(_ value: Int) -> String {
            if value < 10 { return digits[value] }
            return (value < 20 ? "" : digits[value / 10]) + "十" + (value % 10 == 0 ? "" : digits[value % 10])
        }
        switch value {
        case 0: return "〇"
        case 1...10: return "初" + spelled(value)
        case 11...20, 30, 40, 50...99: return spelled(value)
        case 21...29: return "廿" + digits[value - 20]
        case 31...39: return "卅" + digits[value - 30]
        case 41...49: return "卌" + digits[value - 40]
        default: return nil
        }
    }

    /// A number in roman numerals, as ICU4C's rules %roman-upper and %roman-lower write it (data/rbnf/root.txt):
    /// 0 is "N"; the upper rule writes up to 399,999 with the signs ↁ (5,000), ↂ (10,000), ↇ (50,000), ↈ (100,000);
    /// the lower rule writes up to 4,999 ("mmmm" is 4,000). A greater number has the digits of ASCII with groups.
    static func roman(_ value: Int, lower: Bool = false) -> String {
        guard value >= 0 else { return String(value) }
        if value == 0 { return lower ? "n" : "N" }
        if value >= (lower ? 5000 : 400_000) {
            var digits = String(value), out = ""
            while digits.count > 3 { out = "," + digits.suffix(3) + out; digits.removeLast(3) }
            return digits + out
        }
        let ones = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]
        let tens = ["", "X", "XX", "XXX", "XL", "L", "LX", "LXX", "LXXX", "XC"]
        let hundreds = ["", "C", "CC", "CCC", "CD", "D", "DC", "DCC", "DCCC", "CM"]
        let thousands = lower ? ["", "M", "MM", "MMM", "MMMM"] : ["", "M", "MM", "MMM", "M\u{2181}", "\u{2181}", "\u{2181}M", "\u{2181}MM", "\u{2181}MMM", "M\u{2182}"]
        let tenThousands = ["", "\u{2182}", "\u{2182}\u{2182}", "\u{2182}\u{2182}\u{2182}", "\u{2182}\u{2187}", "\u{2187}", "\u{2187}\u{2182}",
                            "\u{2187}\u{2182}\u{2182}", "\u{2187}\u{2182}\u{2182}\u{2182}", "\u{2182}\u{2188}"]
        let hundredThousands = ["", "\u{2188}", "\u{2188}\u{2188}", "\u{2188}\u{2188}\u{2188}"]
        let text = hundredThousands[value / 100_000] + tenThousands[value / 10_000 % 10] + thousands[value / 1000 % 10]
            + hundreds[value / 100 % 10] + tens[value / 10 % 10] + ones[value % 10]
        return lower ? text.lowercased() : text
    }

    /// A whole number that is not negative, with at least `minimum` digits.
    package func text(_ value: Int, minimum: Int = 1) -> String {
        if system == "roman" { return Digits.roman(value) }
        if system == "romanlow" { return Digits.roman(value, lower: true) }
        if system == "hebr", let hebrew = Digits.hebrew(value) { return hebrew }
        // The first year of a Japanese era is written with the sign for "origin".
        if system == "jpanyear", value == 1 { return "元" }
        if system == "hanidays", let day = Digits.chineseDay(value) { return day }
        if let rules, let text = Digits.byRules(Double(value), rules: rules.text, symbols: rules.symbols) { return text }
        var plain = String(value)
        if plain.count < minimum { plain = String(repeating: "0", count: minimum - plain.count) + plain }
        guard let digits else { return plain }
        var out = ""
        for byte in plain.utf8 { out += byte >= 48 && byte <= 57 ? digits[Int(byte) - 48] : String(UnicodeScalar(byte)) }
        return out
    }
}

package struct NumbersTable: Sendable {
    package let table: TableReader

    package init(table: TableReader) { self.table = table }

    /// The default numbering system of a locale, with its digits.
    package func defaultDigits(from start: Int?) -> Digits {
        guard let found = table.find(from: start, key: 0) else { return digits(of: "latn", from: start) }
        return digits(of: table.string(found.reference), from: start)
    }

    /// The numbering system of a locale with its keyword `nu` (NumberingSystem::createInstance of ICU4C): a system
    /// that the keyword names ("thai"); or a system of the locale that it names ("native", "traditional", "finance",
    /// "default"; traditional falls back to native, native and finance to default); or the default system.
    package func system(keyword: String?, from start: Int?) -> String {
        var item = 0
        switch keyword {
        case "native": item = 1
        case "traditional", "traditio": item = 2    // "traditio": the form of BCP 47 (a subtag has up to 8 letters)
        case "finance": item = 3
        case let name? where numberingSystemCode(name) != nil: return name
        default: item = 0
        }
        while true {
            if let found = table.find(from: start, key: item) { return table.string(found.reference) }
            if item == 0 { return "latn" }
            item = item == 2 ? 1 : 0
        }
    }

    /// A symbol of the locale for a numbering system (item 5 is the minus sign; see DataBuild/tables.py).
    /// A system with no symbol of its own in the locale and its parents has the symbol of "latn".
    package func symbol(_ item: Int, system: String, from start: Int?) -> String? {
        for name in system == "latn" ? ["latn"] : [system, "latn"] {
            guard let code = numberingSystemCode(name) else { continue }
            if let found = table.find(from: start, key: code << 24 | 2 << 16 | item) { return table.string(found.reference) }
        }
        return nil
    }

    /// The rules of a numbering system that is written by rules ("hant", "armn"; set 6 in root). nil for a system with
    /// digits, one written by hand, or one whose rules a cut left out.
    package func ruleText(of system: String) -> String? {
        guard let code = numberingSystemCode(system), let root = table.locales.locale("und".utf8),
              let reference = table.reference(locale: root, key: code << 24 | 6 << 16) else { return nil }
        return table.string(reference)
    }

    /// A number in a numbering system written by rules, through the engine of the product RuleNumbers (decision
    /// 91), with the symbols of the locale for the decimal patterns in the rules (those of "latn", as ICU4C's
    /// DecimalFormatSymbols for such a system). nil when the system has no rules in the data, or the app has no engine.
    package func formatByRules(_ value: Double, system: String, from start: Int?) -> String? {
        guard let rules = ruleText(of: system) else { return nil }
        return Digits.byRules(value, rules: rules, symbols: ruleSymbols(from: start))
    }

    /// The symbols of the locale for the decimal patterns of rules: those of "latn", as ICU4C's DecimalFormatSymbols
    /// for a system written by rules.
    func ruleSymbols(from start: Int?) -> String {
        [(0, "."), (1, ","), (5, "-")].map { symbol($0.0, system: "latn", from: start) ?? $0.1 }.joined(separator: "\t")
    }

    /// The digits of a system, with the minus sign of the locale. A system with no digits (roman numerals, ...)
    /// gives the digits of ASCII, or its own rule (see `Digits.text`).
    package func digits(of system: String, from start: Int?) -> Digits {
        var result = Digits(system: system, digits: nil)
        if system != "latn", let code = numberingSystemCode(system), let root = table.locales.locale("und".utf8),
           let reference = table.reference(locale: root, key: code << 24 | 1 << 16) {
            let digits = table.string(reference).map(String.init)
            if digits.count == 10 { result = Digits(system: system, digits: digits) }
        }
        result.minusSign = symbol(5, system: system, from: start) ?? "-"
        if result.digits == nil, let rules = ruleText(of: system) { result.rules = (rules, ruleSymbols(from: start)) }
        return result
    }
}

/// The names of the numbering systems, in the order of their codes (1 is adlm). The same list as in DataBuild/tables.py.
/// A code never changes.
private let numberingSystemNames = """
        adlm ahom arab arabext armn armnlow bali beng bhks brah cakm cham cyrl deva diak ethi fullwide gara geor gong
        gonm grek greklow gujr gukh guru hanidays hanidec hans hansfin hant hantfin hebr hmng hmnp java jpan jpanfin
        jpanyear kali kawi khmr knda krai lana lanatham laoo latn lepc limb mathbold mathdbl mathmono mathsanb
        mathsans mlym modi mong mroo mtei mymr mymrepka mymrpao mymrshan mymrtlng nagm newa nkoo olck onao orya osma
        outlined rohg roman romanlow saur segment shrd sind sinh sora sund sunu takr talu taml tamldec telu thai tibt
        tirh tnsa tols vaii wara wcho
        """

/// The names of the list, each as one number: its bytes (at most 8) from the lowest byte up. Made once, at the first use.
private let numberingSystemKeys: [UInt64] = {
    var keys: [UInt64] = [], key: UInt64 = 0, shift: UInt64 = 0
    for byte in numberingSystemNames.utf8 {
        if byte == 0x20 || byte == 0x0A {
            if shift > 0 { keys.append(key) }
            (key, shift) = (0, 0)
        } else {
            key |= UInt64(byte) << shift
            shift += 8
        }
    }
    if shift > 0 { keys.append(key) }
    return keys
}()

/// The code of a numbering system: its place in the list, from 1. A search of the names as numbers, with no dictionary
/// (the rule on code size in CLAUDE.md). nil for a name that is not in the list.
package func numberingSystemCode(_ name: String) -> Int? {
    var key: UInt64 = 0, shift: UInt64 = 0
    for byte in name.utf8 {
        guard shift < 64, byte != 0 else { return nil }
        key |= UInt64(byte) << shift
        shift += 8
    }
    guard shift > 0 else { return nil }
    return numberingSystemKeys.firstIndex(of: key).map { $0 + 1 }
}

/// A whole number in decimal digits, with an optional sign ("12", "-3", "+4"), as `Int(_: String)` reads it; nil for
/// any other text or a number too large. A loop of its own, so that an app does not carry the generic parser of the
/// standard library.
package func decimalInteger(_ bytes: ArraySlice<UInt8>) -> Int? {
    var index = bytes.startIndex
    var negative = false
    if index < bytes.endIndex, bytes[index] == 0x2B || bytes[index] == 0x2D {
        negative = bytes[index] == 0x2D
        index += 1
    }
    guard index < bytes.endIndex else { return nil }
    var value = 0
    while index < bytes.endIndex {
        let byte = bytes[index]
        guard byte >= 0x30 && byte <= 0x39 else { return nil }
        let (times, overflow1) = value.multipliedReportingOverflow(by: 10)
        let (next, overflow2) = negative ? times.subtractingReportingOverflow(Int(byte - 0x30)) : times.addingReportingOverflow(Int(byte - 0x30))
        if overflow1 || overflow2 { return nil }
        value = next
        index += 1
    }
    return value
}

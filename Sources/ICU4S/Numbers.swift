// The kind "numbers", first part: the numbering system of a locale and its digits.
// A key is a numbering system (0: none), a set and an item (see DataBuild/tables.py).

/// The digits of one numbering system, and the minus sign of the locale for it.
package struct Digits: Sendable {
    /// The name of the system, for example "latn".
    package let system: String
    /// The 10 digits, from 0 to 9. nil for the digits of ASCII.
    package let digits: [String]?
    /// The minus sign of the locale for the system. In Arabic it has a mark for the direction of the text.
    var minusSign = "-"

    /// A whole number, with the minus sign of the locale when it is below 0.
    func signed(_ value: Int, minimum: Int = 1) -> String {
        value < 0 ? minusSign + text(-value, minimum: minimum) : text(value, minimum: minimum)
    }
    /// True when this version can write numbers in the system.
    var isSupported: Bool { digits != nil || ["latn", "roman", "romanlow", "jpanyear", "hebr", "hanidays"].contains(system) }

    /// A number in Hebrew letters, as the rules of CLDR for "hebr" write it: a geresh after one letter,
    /// gershayim before the last of more letters; 15 and 16 are 9 + 6 and 9 + 7; the last of more letters
    /// has its final form; the thousands come first, with a geresh after them. From 1 to 999,999.
    static func hebrew(_ value: Int) -> String? {
        guard value >= 1 && value <= 999_999 else { return nil }
        /// The letters of a number from 1 to 999, with the marks. A single letter gets a geresh only when `alone`.
        func letters(_ value: Int, alone: Bool) -> String {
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

    static let latin = Digits(system: "latn", digits: nil)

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

    /// A number in roman numerals, as the rules of CLDR for "roman" write it (1 to 3999; else the digits of ASCII).
    static func roman(_ value: Int) -> String? {
        guard value >= 1 && value <= 3999 else { return nil }
        let parts: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"),
                                      (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var left = value, out = ""
        for (amount, letters) in parts {
            while left >= amount { out += letters; left -= amount }
        }
        return out
    }

    /// A whole number that is not negative, with at least `minimum` digits.
    func text(_ value: Int, minimum: Int = 1) -> String {
        if system == "roman", let roman = Digits.roman(value) { return roman }
        if system == "romanlow", let roman = Digits.roman(value) { return roman.lowercased() }
        if system == "hebr", let hebrew = Digits.hebrew(value) { return hebrew }
        // The first year of a Japanese era is written with the sign for "origin".
        if system == "jpanyear", value == 1 { return "元" }
        if system == "hanidays", let day = Digits.chineseDay(value) { return day }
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

    /// A symbol of the locale for a numbering system (item 5 is the minus sign; see DataBuild/tables.py).
    /// A system with no symbol of its own in the locale and its parents has the symbol of "latn".
    package func symbol(_ item: Int, system: String, from start: Int?) -> String? {
        for name in system == "latn" ? ["latn"] : [system, "latn"] {
            guard let code = numberingSystemCodes[name] else { continue }
            if let found = table.find(from: start, key: code << 24 | 2 << 16 | item) { return table.string(found.reference) }
        }
        return nil
    }

    /// The digits of a system, with the minus sign of the locale. A system with no digits (roman numerals, ...)
    /// gives the digits of ASCII, or its own rule (see `Digits.text`).
    package func digits(of system: String, from start: Int?) -> Digits {
        var result = Digits(system: system, digits: nil)
        if system != "latn", let code = numberingSystemCodes[system], let root = table.locales.locale("und".utf8),
           let reference = table.reference(locale: root, key: code << 24 | 1 << 16) {
            let digits = table.string(reference).map(String.init)
            if digits.count == 10 { result = Digits(system: system, digits: digits) }
        }
        result.minusSign = symbol(5, system: system, from: start) ?? "-"
        return result
    }
}

/// The codes of the numbering systems. The same list as in DataBuild/tables.py. A code never changes.
package let numberingSystemCodes: [String: Int] = {
    let names = """
        adlm ahom arab arabext armn armnlow bali beng bhks brah cakm cham cyrl deva diak ethi fullwide gara geor gong
        gonm grek greklow gujr gukh guru hanidays hanidec hans hansfin hant hantfin hebr hmng hmnp java jpan jpanfin
        jpanyear kali kawi khmr knda krai lana lanatham laoo latn lepc limb mathbold mathdbl mathmono mathsanb
        mathsans mlym modi mong mroo mtei mymr mymrepka mymrpao mymrshan mymrtlng nagm newa nkoo olck onao orya osma
        outlined rohg roman romanlow saur segment shrd sind sinh sora sund sunu takr talu taml tamldec telu thai tibt
        tirh tnsa tols vaii wara wcho
        """.split(whereSeparator: { $0 == " " || $0 == "\n" })
    return Dictionary(uniqueKeysWithValues: names.enumerated().map { (String($1), $0 + 1) })
}()

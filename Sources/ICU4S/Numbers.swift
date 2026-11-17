// The kind "numbers", first part: the numbering system of a locale and its digits.
// A key is a numbering system (0: none), a set and an item (see DataBuild/tables.py).

/// The digits of one numbering system.
struct Digits: Sendable {
    /// The name of the system, for example "latn".
    let system: String
    /// The 10 digits, from 0 to 9. nil for the digits of ASCII.
    let digits: [String]?
    /// True when this version can write numbers in the system.
    var isSupported: Bool { digits != nil || ["latn", "roman", "romanlow", "jpanyear", "hebr"].contains(system) }

    /// A number in Hebrew letters, as the rules of CLDR for "hebr" write it: a geresh after one letter,
    /// gershayim before the last of more letters; 15 and 16 are 9 + 6 and 9 + 7. From 1 to 999 here.
    static func hebrew(_ value: Int) -> String? {
        guard value >= 1 && value <= 999 else { return nil }
        let hundreds = ["", "ק", "ר", "ש", "ת", "תק", "תר", "תש", "תת", "תתק"]
        let tens = ["", "י", "כ", "ל", "מ", "נ", "ס", "ע", "פ", "צ"]
        let ones = ["", "א", "ב", "ג", "ד", "ה", "ו", "ז", "ח", "ט"]
        let rest = value % 100
        var letters = hundreds[value / 100]
        letters += rest == 15 ? "טו" : rest == 16 ? "טז" : tens[rest / 10] + ones[rest % 10]
        let scalars = Array(letters.unicodeScalars)
        if scalars.count == 1 { return letters + "\u{05F3}" }
        var out = ""
        for (index, scalar) in scalars.enumerated() {
            if index == scalars.count - 1 { out += "\u{05F4}" }
            out.unicodeScalars.append(scalar)
        }
        return out
    }

    static let latin = Digits(system: "latn", digits: nil)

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
        var plain = String(value)
        if plain.count < minimum { plain = String(repeating: "0", count: minimum - plain.count) + plain }
        guard let digits else { return plain }
        var out = ""
        for byte in plain.utf8 { out += byte >= 48 && byte <= 57 ? digits[Int(byte) - 48] : String(UnicodeScalar(byte)) }
        return out
    }
}

struct NumbersTable: Sendable {
    let table: TableReader

    /// The default numbering system of a locale, with its digits.
    func defaultDigits(from start: Int?) -> Digits {
        guard let found = table.find(from: start, key: 0) else { return .latin }
        return digits(of: table.string(found.reference))
    }

    /// The digits of a system. A system with no digits (roman numerals, ...) gives the digits of ASCII for now.
    func digits(of system: String) -> Digits {
        guard system != "latn", let code = numberingSystemCodes[system], let root = table.locales.locale("und".utf8),
              let reference = table.reference(locale: root, key: code << 24 | 1 << 16) else { return Digits(system: system, digits: nil) }
        let digits = table.string(reference).map(String.init)
        return Digits(system: system, digits: digits.count == 10 ? digits : nil)
    }
}

/// The codes of the numbering systems. The same list as in DataBuild/tables.py. A code never changes.
let numberingSystemCodes: [String: Int] = {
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

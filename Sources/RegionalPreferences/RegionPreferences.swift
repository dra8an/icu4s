// The preferences of regions for dates, for the keyword rg of a locale ("en-US-u-rg-gbzzzz": English with the
// week, the hour cycle and the calendar of the United Kingdom). The kind regions/preferences; see
// DataBuild/kind_region_preferences.py. A locale without the keyword has these values in dates/names already.
//
// A cut of the data has the regions that the configuration of the app lists. With none, the table is empty, and
// the keyword changes nothing.

import CData
import Core

package struct RegionPreferences {
    let table: TableReader
    let root: Int?
    /// The table's bytes, for the hook of the likely regions (the offsets of a table count from its start).
    let pointer: UnsafePointer<UInt8>

    package init(table pointer: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>) {
        self.pointer = pointer
        table = TableReader(table: pointer, locales: locales, kind: 19, name: "regions/preferences")
        root = table.locales.locale("und".utf8)
    }

    /// The number of a region in a key: "AA" is 1, "001" is 678.
    static func number(_ region: String) -> Int? {
        let bytes = Array(region.utf8)
        if bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) { return 1 + (Int(bytes[0]) - 65) * 26 + Int(bytes[1]) - 65 }
        if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) { return 677 + Int(region)! }
        return nil
    }

    func text(_ key: Int) -> String? {
        guard let root, let reference = table.reference(locale: root, key: key) else { return nil }
        return table.string(reference)
    }

    func text(_ region: String, _ item: Int) -> String? {
        RegionPreferences.number(region).flatMap { text($0 << 2 | item) }
    }

    /// The region of a value of the keyword rg, as ICU4C accepts it (GetRegionFromKey): 3 to 6 characters whose
    /// first 2 are letters that name a valid region ("gbzzzz" is GB). nil for any other value, and when the data has
    /// no regions.
    package func region(ofKeyword value: String?) -> String? {
        guard let value, let bits = text(0).map({ Array($0.utf8) }) else { return nil }
        let bytes = Array(value.uppercased().utf8)
        guard (3...6).contains(bytes.count), bytes[0] >= 65, bytes[0] <= 90, bytes[1] >= 65, bytes[1] <= 90 else { return nil }
        let index = (Int(bytes[0]) - 65) * 26 + Int(bytes[1]) - 65
        guard index / 4 < bits.count else { return nil }
        let digit = bits[index / 4]
        let nibble = digit >= 97 ? Int(digit) - 87 : Int(digit) - 48
        guard nibble >> (index % 4) & 1 == 1 else { return nil }
        return String(decoding: bytes[0..<2], as: UTF8.self)
    }

    /// The region whose preferences a locale identifier has, when they are not those of a locale of the data
    /// (ulocimp_getRegionForSupplementalData of ICU4C): the region of the keyword rg; else the region subtag of an
    /// identifier that the list of locales does not have ("fr-TH": Thailand, not France); else, with `subdivision`
    /// (for the week and the calendar, not the hour cycle) and no region subtag, the region of the keyword sd ("usca"
    /// is US). nil: the locale's own data.
    package func region(of identifier: String, keywords: LocaleKeywords, isExact: Bool, subdivision: Bool) -> String? {
        if let region = region(ofKeyword: keywords["rg"]) { return region }
        let parts: [String] = canonicalLocale(identifier).split(separator: "-").map(String.init)
        if let subtag = parts.dropFirst().first(where: { part in
            (part.count == 2 && part.allSatisfy(\.isLetter)) || (part.count == 3 && part.allSatisfy(\.isNumber))
        }) {
            guard !isExact else { return nil }
            // A region that the table has (a cut has the regions of the app's configuration); or a subtag that is not a
            // valid region ("XZ"), which has the values of the world in ICU4C. A valid region that a cut left out: nil.
            if hasRegion(subtag) { return subtag }
            if text(0) != nil, region(ofKeyword: subtag.lowercased() + "zzzz") == nil { return subtag }
            return nil
        }
        if subdivision, let region = region(ofKeyword: keywords["sd"]) { return region }
        // The likely region (overnight T5, decision 202): ICU4C maximizes an identifier with no region (addLikelySubtags)
        // to find its region. The data's own locales have that region's values already; an identifier that the data does
        // not have exactly ("dv", "und-Hira", "en-Shaw") gets those of its likely region, and so does root with keywords,
        // which ICU4C reads as an empty language ("und-u-rg-zzzzzz" has the week of the US). Only with the likely regions
        // in the data and the product LikelySubtags (the hook), and only a region that the table has.
        // (`parts` is of the canonical form, which has no extensions: root with keywords is longer than "und".)
        guard !isExact || (parts.first == "und" && identifier.utf8.count > 4), let likely = likelyRegion(identifier) else { return nil }
        return hasRegion(likely) ? likely : nil
    }

    /// True when the table has a value of the region.
    @inline(never)
    func hasRegion(_ region: String) -> Bool { (0...3).contains(where: { text(region, $0) != nil }) }

    /// The likely region of an identifier (CLDR's likely subtags, key 1), through the hook that the app's data defines
    /// (the product LikelySubtags). nil when the data does not have them, or the app does not link the product.
    @inline(never)
    func likelyRegion(_ identifier: String) -> String? {
        guard let engine = icu4s_likely_subtags_hook(), let root, let reference = table.reference(locale: root, key: 1) else { return nil }
        var packed = UInt32(identifier.withCString { engine(pointer + table.value(reference).at, $0) })
        guard packed > 0 else { return nil }
        var region = ""
        while packed != 0 {
            region.unicodeScalars.append(Unicode.Scalar(UInt8(packed & 255)))
            packed >>= 8
        }
        return region
    }

    /// The week rule of a region, else of the world (Calendar::setWeekData).
    package func weekRule(_ region: String) -> (firstWeekday: Int, minimalDays: Int)? {
        guard let digits = (text(region, 0) ?? text("001", 0)).map({ Array($0.utf8) }), digits.count == 2 else { return nil }
        return (Int(digits[0]) - 48, Int(digits[1]) - 48)
    }

    /// The hour cycle of a language in a region ("H|H h hB"), as DateTimePatternGenerator::getAllowedHourFormats finds it:
    /// for the language in the region, else for the region, else "H|H".
    package func hourCycle(language: String, region: String) -> String {
        if let list = text(region, 2) {
            for part in list.split(separator: ";") where part.hasPrefix(language + "=") { return String(part.dropFirst(language.count + 1)) }
        }
        return text(region, 1) ?? "H|H"
    }

    /// The first calendar that a region prefers, else the one that the world prefers.
    /// The calendars that a region prefers, in order, else those of the world.
    package func calendars(_ region: String) -> [String]? {
        (text(region, 3) ?? text("001", 3)).map { $0.split(separator: " ").map(String.init) }
    }
}

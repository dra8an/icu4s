// The keys that the data tool ships for a value that the app takes at run time and that nothing lists (decision 112):
// the user never needs to know how the data is cut. They come from the regions of the app's locales, all read from the
// full pack:
//
//   the region of a locale     its own ("de-AT" is AT), else CLDR's likely subtags (zones/names, set 0, item 8: "en" is US)
//   currencies                 the currency of each region (currencies, sets 6 to 8), as ICU4C's ucurr_forLocale takes it
//   zones                      the zones of each region (zones/names, set 18: the region of a zone)
//   units                      the units of CLDR's unit preferences for each region and for the world (units/conversion)
//   calendars                  the calendars that each locale prefers (dates/names, key 4), and the Gregorian calendar
//
// Measured for decision 112 (Verification/measure_defaults.py): an app of "de" gets 26 KB of data in all, of "en" 51 KB,
// of 8 locales 185 KB.

struct Defaults {
    let full: DataSet
    /// The locales of the app (canonical identifiers; no "*").
    let locales: [String]

    func text(_ kind: String, _ locale: String, _ key: Int) -> String? {
        full.tables[kind]?.lookup(full.locales, full.locales.start(locale), key).map { String(decoding: $0.text, as: UTF8.self) }
    }

    /// The region of each locale, and the world (001) for root.
    var regions: Set<String> {
        var result: Set<String> = []
        for locale in locales {
            let parts = locale.split(separator: "-").map(String.init)
            if let own = parts.dropFirst().first(where: { ($0.count == 2 && $0.allSatisfy(\.isUppercase)) || ($0.count == 3 && $0.allSatisfy(\.isNumber)) }) {
                result.insert(own)
            } else if let likely = text("zones/names", locale, 8), !likely.isEmpty {
                result.insert(likely)
            }
        }
        return result
    }

    /// The currency of each region.
    func currencies(_ regions: Set<String>) -> [String] {
        var result: Set<String> = []
        for region in regions where region.count == 2 {
            let letters = Array(region.utf8).map { Int($0) - 65 }
            let number = 26 * letters[0] + letters[1]
            if let code = text("currencies", "und", (6 + number / 256) << 8 | number % 256), code.count == 3 { result.insert(code) }
        }
        return result.sorted(by: byBytes)
    }

    /// The zones of the regions (zones/names, set 18 in root: "DE", or "DE!" for the zone that stands for the region).
    func zones(_ regions: Set<String>) -> [String] {
        guard let table = full.tables["zones/names"], let root = table.entries["und"] else { return [] }
        var result: [String] = []
        for (key, value) in root where key >> 16 == 18 {
            let region = String(decoding: value, as: UTF8.self).replacingOccurrences(of: "!", with: "")
            let index = key & 0xFFFF
            if regions.contains(region), index < table.strings.count { result.append(table.strings[index]) }
        }
        return result.sorted(by: byBytes)
    }

    /// The units of the unit preferences of the regions and of the world, for every usage ("length person-height US\t
    /// foot-and-inch,3,;inch,,"): each unit of a mixed unit counts.
    func units(_ regions: Set<String>) -> [String] {
        guard let root = full.tables["units/conversion"]?.entries["und"] else { return [] }
        let wanted = regions.union(["001"])
        var result: Set<String> = []
        for (key, value) in root where key & 0xF000_0000 == 0x4000_0000 {
            let text = String(decoding: value, as: UTF8.self)
            let parts = text.split(separator: "\t", maxSplits: 1).map(String.init)
            guard parts.count == 2, let region = parts[0].split(separator: " ").last, wanted.contains(String(region)) else { continue }
            for choice in parts[1].split(separator: ";") {
                guard let unit = choice.split(separator: ",", omittingEmptySubsequences: false).first else { continue }
                for part in unit.components(separatedBy: "-and-") where !part.isEmpty { result.insert(part) }
            }
        }
        return result.sorted(by: byBytes)
    }

    /// The calendars that the locales prefer, and the Gregorian calendar.
    var calendars: [String] {
        var result: Set<String> = ["gregorian"]
        for locale in locales {
            for name in (text("dates/names", locale, 4) ?? "").split(separator: " ") where Registry.calendars[String(name)] != nil {
                result.insert(String(name))
            }
        }
        return result.sorted(by: byBytes)
    }
}

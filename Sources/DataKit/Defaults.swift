// The keys that the data tool ships for a value that the app takes at run time and that nothing lists (decision 112):
// the user never needs to know how the data is cut. They come from the regions of the app's locales, all read from the
// full pack:
//
//   the region of a locale     its own ("de-AT" is AT), else CLDR's likely subtags (zones/names, set 0, item 8: "en" is US)
//   currencies                 the currency of each region (currencies, sets 6 to 8), as ICU4C's ucurr_forLocale takes it
//   zones                      the zones of each region (zones/names, set 18: the region of a zone)
//   units                      the units of CLDR's unit preferences of the default use of the everyday quantities (length,
//                              mass, temperature, volume, speed, area, duration), for each region and for the world
//                              (units/conversion; decision 113)
//   calendars                  the calendars that each locale prefers (dates/names, key 4), and the Gregorian calendar
//
// Measured for decisions 112 and 113 (Verification/measure_defaults.py): the units of an app of "de" are 5.7 KB (23 units),
// of "en" 8.0 KB (37), of 8 locales 41 KB (37).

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

    // Decision 113.
    /// The quantities of everyday life, whose units are the default.
    static let everydayQuantities: Set<Substring> = ["length", "mass", "temperature", "volume", "speed", "area", "duration"]

    /// The units of the unit preferences of the regions and of the world, for the default use of the everyday quantities
    /// ("length default US\tmile,,;foot,,"): each unit of a mixed unit counts.
    func units(_ regions: Set<String>) -> [String] {
        guard let root = full.tables["units/conversion"]?.entries["und"] else { return [] }
        let wanted = regions.union(["001"])
        var result: Set<String> = []
        for (key, value) in root where key & 0xF000_0000 == 0x4000_0000 {
            let text = String(decoding: value, as: UTF8.self)
            let parts = text.split(separator: "\t", maxSplits: 1).map(String.init)
            let words = parts.first?.split(separator: " ") ?? []
            guard parts.count == 2, words.count == 3, Defaults.everydayQuantities.contains(words[0]), words[1] == "default",
                  wanted.contains(String(words[2])) else { continue }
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

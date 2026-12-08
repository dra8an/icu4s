// The data set format and the cut.

import Foundation
import Testing
@testable import DataKit

let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
let fullPackBytes = [UInt8](FileManager.default.contents(atPath: checkout + "/Data/full.pack")!)
let full = try! DataSet(bytes: fullPackBytes)

/// The sets of all calendars of a list: calendar * 256 + set.
func groups(_ calendars: [String]) -> [Int] {
    calendars.flatMap { name in (0..<40).map { Registry.calendars[name]! << 8 | $0 } }
}

@Suite struct FormatTests {
    @Test func crc() {
        #expect(crc32(Array("123456789".utf8)) == 0xCBF4_3926)
    }

    @Test func fullPack() throws {
        #expect(full.locales.count == 1000)
        #expect(full.kinds == ["names/regions", "dates/names", "numbers", "dates/patterns", "zones/rules", "zones/names", "plurals", "numbers/compact", "currencies", "units", "units/conversion", "names/languages", "names/scripts", "names/locales", "converters", "converters/names", "dates/relative", "dates/intervals", "regions/preferences", "lists", "normalization", "normalization/compat", "segmentation/grapheme", "segmentation/word", "segmentation/sentence", "casemap", "casemap/title", "segmentation/line", "segmentation/line/styles", "collation", "collation/types", "bidi", "idna", "spoof", "alphaindex", "charsetdetection", "gender", "stringprep/rfc3491", "stringprep/rfc3530cs", "stringprep/rfc3530csci", "stringprep/rfc3530mixp", "stringprep/rfc3722", "stringprep/rfc3920node", "stringprep/rfc3920res", "stringprep/rfc4011", "stringprep/rfc4013", "stringprep/rfc4505", "stringprep/rfc4518", "stringprep/rfc4518ci", "stringprep/unicode32", "transliteration", "unicodeset/patterns", "alphaindex/english", "collation/implicithan", "segmentation/dictionaries", "segmentation/sentence/abbreviations", "names/person", "locales/transforms", "numbers/spellout"] + Registry.propertyKinds.map(\.kind))
        // The time zones: 639 identifiers, 359 zones with rules and 280 aliases, all in root. Their values are bytes.
        #expect(full.tables["zones/rules"]!.strings.count == 639 && full.tables["zones/rules"]!.entries.keys.sorted() == ["und"])
        #expect(full.tables["zones/rules"]!.entries["und"]!.keys.filter { $0 >> 16 == 0 }.count == 359)
        #expect(full.tables["names/regions"]!.entries.count == 315)
        #expect(full.tables["dates/names"]!.calendars.count == 19)
        // 509 aliases of root, and 3 inheritances: the eras of the Japanese calendar, in 3 widths.
        #expect(full.tables["dates/names"]!.fallbacks.count == 582)
        #expect(full.tables["dates/patterns"]!.calendars.count == 19)
        #expect(full.tables["dates/patterns"]!.strings.contains("yMMMd"))
        #expect(full.tables["dates/patterns"]!.strings == full.tables["dates/patterns"]!.strings.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) })
        // Writing gives the bytes that the data build wrote.
        #expect(try full.bytes() == fullPackBytes)
    }

    @Test func parents() {
        #expect(full.locales.chain("es-AR") == ["es-AR", "es-419", "es", "und"])
        #expect(full.locales.chain("zh-Hant-HK") == ["zh-Hant-HK", "zh-Hant", "und"])
        #expect(full.locales.start("de-DE-x") == "de-DE")
        #expect(full.locales.start("xx-YY") == "und")
    }

    @Test func refusals() throws {
        var bad = fullPackBytes
        bad[0] = 0
        #expect(throws: FormatError.self) { try DataSet(bytes: bad) }
        // A table with the list of another data set.
        let other = full.cut(["names/regions": CutRequest(locales: ["de"])]).data
        let table = try full.tables["names/regions"]!.bytes(full.locales)
        #expect(throws: FormatError.self) { try Table(bytes: table, locales: other.locales) }
        // A list with a changed byte: the stamp does not fit.
        var list = full.locales.bytes()
        list[list.count - 8] ^= 1
        #expect(throws: FormatError.self) { try LocaleList(bytes: list) }
    }

    @Test func lookups() {
        let regions = full.tables["names/regions"]!, dates = full.tables["dates/names"]!
        func text(_ found: (text: [UInt8], source: String)?) -> String? { found.map { String(decoding: $0.text, as: UTF8.self) } }
        #expect(text(regions.lookup(full.locales, "de-AT", 82)) == "Deutschland")      // DE
        #expect(regions.lookup(full.locales, "de-AT", 82)?.source == "de")
        let monthsWide = Registry.calendars["buddhist"]! << 8 | 0
        // The months of the Buddhist calendar are the months of the Gregorian calendar, in the locale that was asked.
        #expect(text(dates.lookup(full.locales, "de-AT", monthsWide << 16)) == "Jänner")
        #expect(dates.items(monthsWide) == Array(0..<12))
        #expect(dates.items(Registry.calendars["hebrew"]! << 8 | 0).count == 14)
        #expect(dates.items(Registry.calendars["japanese"]! << 8 | 3 << 3 | 1) == [0, 1, 232, 233, 234, 235, 236])
        #expect(text(dates.lookup(full.locales, "en", (Registry.calendars["japanese"]! << 8 | 3 << 3 | 0) << 16 | 1)) == "Anno Domini")
    }
}

/// One cut of the check, with what the data build of Python gives for it (Tests/Golden/cuts.json,
/// written by DataBuild/cut_reference.py): the bytes of the list and of each table, the helper records.
struct CutCase: Sendable, CustomStringConvertible {
    var requests: [String: CutRequest] = [:]
    var list = 0, helpers = 0, locales = 0, crc = 0
    var tables: [String: Int] = [:]
    var description: String {
        requests.keys.sorted().map { kind in
            let request = requests[kind]!
            var parts: [String] = [request.calendars.map { $0.count == 19 ? "all calendars" : $0.joined(separator: " ") } ?? ""]
            for (label, list) in [("zones", request.zones), ("currencies", request.currencies), ("units", request.units), ("converters", request.converters)] {
                if let list { parts.append(" \(label): " + list.joined(separator: " ")) }
            }
            let calendars = parts.joined()
            return "\(kind): \(request.locales.map { $0.isEmpty ? "root only" : $0.joined(separator: " ") } ?? "all locales") \(calendars)"
        }.joined(separator: " | ")
    }
}

let cutCases: [CutCase] = {
    let data = FileManager.default.contents(atPath: checkout + "/Tests/Golden/cuts.json")!
    let items = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
    return items.map { item in
        var one = CutCase()
        for (kind, value) in item["requests"] as! [String: [String: Any]] {
            one.requests[kind] = CutRequest(locales: value["locales"] as? [String], calendars: value["calendars"] as? [String], zones: value["zones"] as? [String],
                                                    currencies: value["currencies"] as? [String], units: value["units"] as? [String],
                                                    converters: value["converters"] as? [String], regions: value["regions"] as? [String])
            one.requests[kind]!.recentZones = value["recent_zones"] as? [String]
            one.requests[kind]!.collationTypes = value["types"] as? [String]
            one.requests[kind]!.transliterators = value["ids"] as? [String]
            one.requests[kind]!.collationRoot = value["root"] as? String
            one.requests[kind]!.likelySubtags = value["likely"] as? Bool
            one.requests[kind]!.spelloutStyles = value["styles"] as? [String]
        }
        one.list = item["list"] as! Int
        one.helpers = item["helpers"] as! Int
        one.locales = item["locales"] as! Int
        one.crc = item["crc"] as! Int
        one.tables = item["tables"] as! [String: Int]
        return one
    }
}()
let five = ["de", "en", "ja", "sv", "es-MX"]

@Suite struct CutTests {
    /// For a cut, a kind and a locale, a lookup reports "complete" or "not complete", as the library does.
    /// When it reports "complete", every text is the same as with the full data. When it reports
    /// "not complete", every text comes from the locale that the full data would use for it, if that
    /// locale is in the cut.
    @Test(arguments: cutCases) func cutAgainstFullData(_ one: CutCase) throws {
        let (cutData, helpers) = full.cut(one.requests)
        // The same numbers as the implementation in Python, and the same bytes.
        #expect(helpers == one.helpers)
        #expect(cutData.locales.count == one.locales)
        #expect(cutData.locales.bytes().count == one.list)
        for (kind, size) in one.tables { #expect(try cutData.tables[kind]!.bytes(cutData.locales).count == size, "\(kind)") }
        let bytes = try cutData.bytes()
        #expect(crc32(bytes) == one.crc)
        // Through the bytes, as an app reads it.
        let cut = try DataSet(bytes: bytes)

        for kind in one.requests.keys.sorted() {
            var table = full.tables[kind]!
            let smaller = cut.tables[kind]!
            // ICU4C's other root (decision 168): the cut is compared with the full table with that root.
            if kind == "collation", one.requests[kind]!.collationRoot == "implicithan" {
                table = table.withCollationRoot(full.tables["collation/implicithan"]!.entries["und"]![0]!)
            }
            // The spelled-out numbers cut by style (overnight T25): compared with the full table cut by the same styles (that
            // cut writes every number as the full rules do: SpelloutCutTests).
            if kind == "numbers/spellout", let styles = one.requests[kind]!.spelloutStyles { table = table.cutSpellout(styles) }
            var keys: [Int]
            if Registry.calendarKinds.contains(kind) {
                // Every set and every item of the calendars of the cut (all calendars: every third locale below).
                let calendars = one.requests[kind]!.calendars ?? Registry.calendars.keys.sorted()
                keys = groups(calendars).flatMap { group in table.items(group).map { group << 16 | $0 } } + (kind == "dates/names" ? [0] : [])
            } else if Registry.zoneKinds.contains(kind) {
                // The keys of a cut have other numbers than the keys of the full table: the zones are compared in another test.
                keys = []
            } else if kind == "numbers" {
                // What belongs to the locale. The digits of a system are in root, and a cut keeps only the systems in use.
                keys = Set(table.entries.values.flatMap(\.keys)).filter { $0 >> 24 == 0 }.sorted()
            } else if Registry.currencyKinds.contains(kind) {
                // The currencies of the cut, and what belongs to no currency; the currency of a region only for the regions of the locales.
                let codes = one.requests[kind]!.currencies.map { Set($0.compactMap(Registry.currencyCode) + [0]) }
                let regions = one.requests[kind]!.locales.map { Set($0.compactMap { DataSet.region(ofIdentifier: $0) }.compactMap(Registry.currencyRegionKey)) }
                let regionSets = Registry.currencyRegionSet...Registry.currencyRegionSet + 2
                keys = Set(table.entries.values.flatMap(\.keys)).filter { key in
                    if let codes, !codes.contains(key >> 16) { return false }
                    if let regions, key >> 16 == 0, regionSets.contains(key >> 8), !regions.contains(key) { return false }
                    return true
                }.sorted()
            } else if Registry.regionKinds.contains(kind), let regions = one.requests[kind]!.regions {
                // The regions of the cut, the world and the list of valid regions; nothing when the cut has no region.
                let numbers = Set(regions.compactMap(Registry.regionNumber) + [Registry.regionNumber("001")!, 0])
                keys = regions.isEmpty ? [] : Set(table.entries.values.flatMap(\.keys)).filter { numbers.contains($0 >> 2) }.sorted()
                if regions.isEmpty { #expect(smaller.entries.isEmpty) }
            } else if Registry.converterKinds.contains(kind), let converters = one.requests[kind]!.converters {
                // The converters of the cut.
                let numbers = Set(converters.map(Registry.converterNumber))
                keys = Set(table.entries.values.flatMap(\.keys)).filter { numbers.contains($0) }.sorted()
            } else if kind == "collation/types", let types = one.requests[kind]!.collationTypes {
                // The collation types of the cut.
                let numbers = Set(types.compactMap { Registry.collationTypes.firstIndex(of: $0) })
                keys = Set(table.entries.values.flatMap(\.keys)).filter { numbers.contains($0) }.sorted()
            } else if kind == "transliteration", one.requests[kind]!.transliterators != nil {
                // The values that the identifiers need.
                keys = Set(smaller.entries.values.flatMap(\.keys)).sorted()
            } else if Registry.unitKinds.contains(kind), let units = one.requests[kind]!.units {
                // The units of the cut.
                let numbers = Set(units.flatMap { [Registry.unitNumber($0), Registry.unitNumber(String($0.split(separator: "-", maxSplits: 1).last!))] })
                keys = Set(table.entries.values.flatMap(\.keys)).filter { numbers.contains($0 >> 16) }.sorted()
            } else {
                keys = Set(table.entries.values.flatMap(\.keys)).sorted()
            }
            // The likely regions (key 1 of regions/preferences, overnight T5): only in a cut that asks for them.
            if Registry.regionKinds.contains(kind), one.requests[kind]!.likelySubtags == false {
                keys.removeAll { $0 == 1 }
                #expect(smaller.entries.values.allSatisfy { $0[1] == nil })
            }
            let sparse = keys.count > 20_000
            var wrong = 0, compared = 0
            for (index, locale) in full.locales.locales.enumerated() where !sparse || index % 3 == 0 {
                let start = cut.locales.start(locale)
                let complete = cut.isComplete(kind, locale)
                for key in keys {
                    let expected = table.lookup(full.locales, locale, key)
                    let got = smaller.lookup(cut.locales, start, key)
                    compared += 1
                    if complete {
                        if got?.text != expected?.text { wrong += 1 }
                    } else if let source = expected?.source, smaller.entries[source] != nil, got?.text != expected?.text {
                        wrong += 1
                    }
                }
            }
            #expect(wrong == 0, "\(kind): \(wrong) of \(compared) names are wrong")
        }
    }

    @Test func helperRecords() {
        let cut = full.cut(["names/regions": CutRequest(locales: five), "dates/names": CutRequest(locales: five, calendars: ["gregorian"])]).data
        #expect(cut.kinds == ["names/regions", "dates/names"])
        // Kept, with its data.
        #expect(cut.isComplete("names/regions", "de"))
        // A helper record: no entries of its own, and the data of its parent is all there.
        #expect(cut.locales.contains("de-DE") && cut.isComplete("dates/names", "de-DE"))
        // Its own data was cut.
        #expect(!cut.locales.contains("de-AT") && !cut.isComplete("dates/names", "de-AT"))
        // A helper record for the right parent: without it the lookup would start at es.
        #expect(cut.locales.parent(of: "es-AR") == "es-419" && !cut.isComplete("names/regions", "es-AR"))
        // Not in the data at all.
        #expect(cut.locales.start("fr") == "und" && !cut.isComplete("names/regions", "fr"))
    }

    @Test func calendarCutFollowsTheFallbacks() {
        let gregorian = Registry.calendars["gregorian"]!, japanese = Registry.calendars["japanese"]!, buddhist = Registry.calendars["buddhist"]!
        func isEras(_ group: Int, _ calendar: Int) -> Bool { group >> 8 == calendar && (group & 255) >> 3 == 3 }
        // The Buddhist calendar uses the Gregorian months, and not the Gregorian eras.
        var dates = full.tables["dates/names"]!.cutCalendars(["buddhist"])
        var kept = Set(dates.entries["und"]!.keys.map { $0 >> 16 })
        #expect(dates.calendars == [buddhist])
        #expect(kept.contains(gregorian << 8 | 0))            // the months of the Gregorian calendar: format, wide
        #expect(!kept.contains { isEras($0, gregorian) } && kept.contains { isEras($0, buddhist) })
        // The Japanese calendar has its own eras, and it inherits the Gregorian eras.
        dates = full.tables["dates/names"]!.cutCalendars(["japanese"])
        kept = Set(dates.entries["und"]!.keys.map { $0 >> 16 })
        #expect(kept.contains { isEras($0, gregorian) } && kept.contains { isEras($0, japanese) })
        #expect(dates.fallbacks[japanese << 8 | 3 << 3 | 1 | Table.inherits] == gregorian << 8 | 3 << 3 | 1)
        // What belongs to no calendar stays: the rule of the day periods.
        #expect(dates.entries["ja"]?[0] != nil)
    }

    /// Decision 188: a calendar's cut keeps its sets above the 40 sets of names: the year names of a cycle (set 40), the
    /// leap month patterns (41-47). They were left out of every app's data before 2026-11-24.
    @Test func calendarCutKeepsTheYearNamesAndLeapPatterns() {
        let chinese = Registry.calendars["chinese"]!
        let dates = full.tables["dates/names"]!.cutCalendars(["chinese"])
        let kept = Set(dates.entries.values.flatMap { $0.keys.map { $0 >> 16 } })
        #expect(kept.contains { $0 >> 8 == chinese && $0 & 255 == 40 })
        #expect(kept.contains { $0 >> 8 == chinese && (41...47).contains($0 & 255) })
    }

    /// A cut of converters by any name of ICU4C: aliases, options, "x-"; an extension-only converter brings its base.
    @Test func converterCutByAnyName() {
        let aliases = full.tables["converters/names"]!.entries["und"]![0]!
        #expect(Registry.converterName(in: aliases, "windows-1252") == "ibm-5348_P100-1997" && Registry.converterName(in: aliases, "no-such") == nil)
        #expect(Registry.converterName(in: aliases, "ibm-1047-s390") == "ibm-1047_P100-1995,swaplfnl")
        let table = full.tables["converters"]!.cutConverters(["windows-1252", "Shift_JIS", "x-UTF-8", "ibm-1047-s390", "ibm-939_P120-1999", "ibm-1390,swaplfnl", "no-such"], aliases: aliases)
        let expected = ["ibm-5348_P100-1997", "ibm-943_P15A-2003", "ibm-1047_P100-1995", "ibm-939_P120-1999", "ibm-930_P120-1999", "ibm-1390_P110-2003"]
        #expect(Set(table.entries["und"]!.keys) == Set(expected.map(Registry.converterNumber)))
    }

    /// The alias table of an app that ships some converters (overnight T15, decision 213): every name of a converter that
    /// stays opens the same converter as in the whole table, every name of another converter opens none, and the table is
    /// much smaller; through the cut of a data set, the converters with no table (UTF-8, ISO-2022, ...) stay.
    @Test func aliasTableCut() {
        let aliases = full.tables["converters/names"]!.entries["und"]![0]!
        // Every alias of the whole table (its section 2: offsets into the strings).
        func u32(_ at: Int) -> Int { Int(aliases[at]) | Int(aliases[at + 1]) << 8 | Int(aliases[at + 2]) << 16 | Int(aliases[at + 3]) << 24 }
        func unit(_ index: Int) -> Int { Int(aliases[2 * index]) | Int(aliases[2 * index + 1]) << 8 }
        let sizes = (1...9).map { u32(4 * $0) }
        var starts: [Int] = [], at = 20
        for size in sizes { starts.append(at); at += size }
        let names = (0..<sizes[2]).map { i in
            String(decoding: aliases[(2 * (starts[7] + unit(starts[2] + i)))...].prefix { $0 != 0 }, as: UTF8.self)
        }
        #expect(names.count > 1000)
        let kept: Set<String> = ["ibm-5348_P100-1997", "UTF-8", "ISO-8859-1"]
        let cut = Registry.cutAliasTable(aliases) { kept.contains($0) }
        #expect(cut.count < aliases.count / 10, "\(cut.count) of \(aliases.count)")
        var same = 0
        for name in names {
            let whole = Registry.converterName(in: aliases, name)
            let expected = whole.flatMap { kept.contains($0) ? $0 : nil }
            #expect(Registry.converterName(in: cut, name) == expected, "\(name)")
            if expected != nil { same += 1 }
        }
        #expect(same > 20)
        #expect(Registry.converterName(in: cut, "cp1252") == "ibm-5348_P100-1997" && Registry.converterName(in: cut, "Shift_JIS") == nil)
        // Through the data cut: windows-1252's names, the converters without a table, not Shift_JIS.
        let data = full.cut(["converters": CutRequest(locales: ["und"], converters: ["windows-1252"]),
                             "converters/names": CutRequest(locales: ["und"])]).data
        let shipped = data.tables["converters/names"]!.entries["und"]![0]!
        #expect(shipped.count < 12_000, "\(shipped.count)")
        for (name, canonical) in [("windows-1252", "ibm-5348_P100-1997"), ("utf8", "UTF-8"), ("ISO-2022-JP", "ISO_2022,locale=ja,version=0"),
                                  ("SCSU", "SCSU"), ("latin1", "ISO-8859-1"), ("Shift_JIS", nil), ("ibm-1047", nil)] as [(String, String?)] {
            #expect(Registry.converterName(in: shipped, name) == canonical, "\(name)")
        }
    }

    @Test func theDigitsOfACut() {
        func systems(_ data: DataSet) -> Set<String> {
            // The systems whose digits are in the data (the set 1 of a system, in root).
            Set((data.tables["numbers"]!.entries["und"] ?? [:]).keys.filter { $0 >> 24 != 0 && $0 >> 16 & 255 == 1 }.map { key in Registry.numberingSystems.first { $0.value == key >> 24 }!.key })
        }
        func cut(_ locales: [String], _ calendars: [String], more: [String]? = nil) -> DataSet {
            full.cut(["dates/patterns": CutRequest(locales: locales, calendars: calendars),
                      "numbers": CutRequest(locales: locales, numberingSystems: more)]).data
        }
        #expect(systems(full).count == 78)
        // German uses the digits of ASCII, which need no data.
        #expect(systems(cut(["de"], ["gregorian"])) == [])
        // Arabic of Egypt has "arab" as its default. Hawaiian writes the month of a short date in roman numerals.
        #expect(systems(cut(["ar-EG", "de"], ["gregorian"])) == ["arab"])
        #expect(systems(cut(["haw"], ["gregorian"])) == [])   // roman numerals have rules, not digits
        // A pattern of the Chinese calendar in ja names "hanidec". With the Gregorian calendar alone, it does not ship.
        #expect(systems(cut(["ja"], ["chinese"])) == ["hanidec"])
        #expect(systems(cut(["ja"], ["gregorian"])) == [])
        #expect(systems(cut(["de"], ["gregorian"], more: ["thai"])) == ["thai"])
        // The symbols: those of "latn" always stay, those of another system only when the system is in use.
        func symbols(_ data: DataSet, _ locale: String) -> Set<String> {
            Set((data.tables["numbers"]!.entries[locale] ?? [:]).keys.filter { $0 >> 16 & 255 == 2 }.map { key in Registry.numberingSystems.first { $0.value == key >> 24 }!.key })
        }
        #expect(symbols(full, "ar") == ["arab", "arabext", "latn"])
        #expect(symbols(cut(["ar"], ["gregorian"]), "ar") == ["latn"])           // the default of "ar" is "latn"
        #expect(symbols(cut(["ar-EG"], ["gregorian"]), "ar") == ["arab", "latn"])  // the default of "ar-EG" is "arab"
    }
}

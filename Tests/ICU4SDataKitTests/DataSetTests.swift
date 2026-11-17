// The data set format and the cut.

import Foundation
import Testing
@testable import ICU4SDataKit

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
        #expect(full.locales.count == 907)
        #expect(full.kinds == ["names/regions", "dates/names"])
        #expect(full.tables["names/regions"]!.entries.count == 314)
        #expect(full.tables["dates/names"]!.entries.count == 329)
        #expect(full.tables["dates/names"]!.calendars.count == 19)
        #expect(full.tables["dates/names"]!.fallbacks.count == 509)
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
        #expect(dates.items(Registry.calendars["japanese"]! << 8 | 3 << 3 | 1) == [232, 233, 234, 235, 236])
    }
}

/// One cut of the check: the locales of each kind, the calendars, and what the data build of
/// Python gives for it (the bytes of the data set, the helper records).
struct CutCase: Sendable, CustomStringConvertible {
    let regions: [String], dates: [String], calendars: [String], bytes: Int, helpers: Int
    var description: String { "regions \(regions) dates \(dates) x \(calendars.count == 19 ? ["all"] : calendars)" }
}

let allCalendars = Registry.calendars.keys.sorted()
let five = ["de", "en", "ja", "sv", "es-MX"]
let cutCases = [
    CutCase(regions: five, dates: five, calendars: ["gregorian"], bytes: 33313, helpers: 49),
    CutCase(regions: ["ja"], dates: ["ja"], calendars: ["gregorian", "japanese"], bytes: 9129, helpers: 1),
    CutCase(regions: ["ar", "he"], dates: ["ar", "he"], calendars: ["hebrew", "islamic-umalqura"], bytes: 20681, helpers: 29),
    CutCase(regions: ["zh-Hant-HK"], dates: ["zh-Hant-HK"], calendars: ["chinese", "dangi"], bytes: 9795, helpers: 3),
    CutCase(regions: ["th", "en-GB", "es-419"], dates: ["th", "en-GB", "es-419"], calendars: ["buddhist"], bytes: 29538, helpers: 151),
    CutCase(regions: ["de", "ja"], dates: ["de", "ja"], calendars: allCalendars, bytes: 23485, helpers: 6),
    CutCase(regions: [], dates: [], calendars: ["gregorian"], bytes: 858, helpers: 0),
    // The 2 kinds ask for different locales, and they still share one list.
    CutCase(regions: ["de", "fr", "es-AR"], dates: ["ja", "pt-PT"], calendars: ["japanese"], bytes: 20102, helpers: 87),
    CutCase(regions: ["en"], dates: ["en-GB", "de-CH"], calendars: ["gregorian"], bytes: 10346, helpers: 126),
]

@Suite struct CutTests {
    /// For a cut, a kind and a locale, a lookup reports "complete" or "not complete", as the library does.
    /// When it reports "complete", every text is the same as with the full data. When it reports
    /// "not complete", every text comes from the locale that the full data would use for it, if that
    /// locale is in the cut.
    @Test(arguments: cutCases) func cutAgainstFullData(_ one: CutCase) throws {
        let (cutData, helpers) = full.cut(["names/regions": CutRequest(locales: one.regions),
                                           "dates/names": CutRequest(locales: one.dates, calendars: one.calendars)])
        #expect(helpers == one.helpers)
        // Through the bytes, as an app reads it.
        let bytes = try cutData.bytes()
        let cut = try DataSet(bytes: bytes)
        let size = cut.locales.bytes().count + (try cut.tables.values.reduce(0) { $0 + (try $1.bytes(cut.locales).count) })
        #expect(size == one.bytes)

        for kind in ["names/regions", "dates/names"] {
            let table = full.tables[kind]!, smaller = cut.tables[kind]!
            let keys: [Int]
            if kind == "names/regions" {
                keys = Set(table.entries.values.flatMap(\.keys)).sorted()
            } else {
                keys = groups(one.calendars).flatMap { group in table.items(group).map { group << 16 | $0 } }
            }
            var wrong = 0, compared = 0
            for locale in full.locales.locales {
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
        let dates = full.tables["dates/names"]!.cutCalendars(["japanese"])
        let gregorian = Registry.calendars["gregorian"]!, japanese = Registry.calendars["japanese"]!
        #expect(dates.calendars == [japanese])
        let kept = Set(dates.entries["und"]!.keys.map { $0 >> 16 })
        // The Japanese calendar uses the Gregorian months, and not the Gregorian eras.
        #expect(kept.contains(gregorian << 8 | 0))            // the months of the Gregorian calendar: format, wide
        #expect(!kept.contains { $0 >> 8 == gregorian && ($0 & 255) >> 3 == 3 })
        #expect(kept.contains { $0 >> 8 == japanese && ($0 & 255) >> 3 == 3 })
    }
}

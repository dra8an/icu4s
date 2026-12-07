// Time zones: the offset of a zone from UTC at a point in time.

import Foundation
import Testing
@testable import Core
@testable import DatePatterns
import DataKit
import TestSupport

@Suite struct TimeZoneTests {
    func zone(_ identifier: String) throws -> TimeZoneRules { try #require(full.timeZones.zone(identifier: identifier)) }

    @Test func someOffsets() throws {
        let berlin = try zone("Europe/Berlin")
        #expect(berlin.offset(atSecondsSince1970: seconds(2024, 1, 15)) == (3600, 0))
        #expect(berlin.offset(atSecondsSince1970: seconds(2024, 7, 15)) == (3600, 3600))
        #expect(berlin.totalOffset(atSecondsSince1970: seconds(2024, 7, 15)) == 7200)
        // The change of 31 March 2024 is at 01:00 UTC.
        #expect(berlin.offset(atSecondsSince1970: seconds(2024, 3, 31, 0, 59, 59)) == (3600, 0))
        #expect(berlin.offset(atSecondsSince1970: seconds(2024, 3, 31, 1)) == (3600, 3600))
        // A year after the last transition of the data: the rule of the zone.
        #expect(berlin.offset(atSecondsSince1970: seconds(2100, 7, 15)) == (3600, 3600))
        #expect(berlin.offset(atSecondsSince1970: seconds(2100, 12, 15)) == (3600, 0))
        // Before the first transition: the local mean time of the place.
        #expect(berlin.offset(atSecondsSince1970: seconds(1850, 1, 1)) == (3208, 0))
        // The southern half of the world: summer is at the turn of the year.
        let sydney = try zone("Australia/Sydney")
        #expect(sydney.offset(atSecondsSince1970: seconds(2030, 1, 15)) == (36000, 3600))
        #expect(sydney.offset(atSecondsSince1970: seconds(2030, 7, 15)) == (36000, 0))
        // Zones with a part of an hour, and a zone with no daylight saving.
        #expect(try zone("Asia/Kolkata").totalOffset(atSecondsSince1970: 0) == 19800)
        #expect(try zone("Asia/Kathmandu").totalOffset(atSecondsSince1970: seconds(2024, 1, 1)) == 20700)
        #expect(try zone("Australia/Lord_Howe").offset(atSecondsSince1970: seconds(2030, 1, 15)) == (37800, 1800))
        #expect(try zone("UTC").offset(atSecondsSince1970: seconds(2024, 1, 1)) == (0, 0))
    }

    @Test func identifiers() throws {
        // An alias has the rules of its zone.
        let alias = try zone("Europe/Busingen")
        #expect(alias.identifier == "Europe/Busingen" && alias.rulesIdentifier == "Europe/Zurich")
        #expect(try zone("US/Pacific").rulesIdentifier == "America/Los_Angeles")
        #expect(full.timeZones.zone(identifier: "Mars/Olympus_Mons") == nil)
        #expect(full.timeZones.zone(identifier: "europe/berlin") == nil)
        let all = full.timeZones.identifiers
        #expect(all.count == 639 && all.contains("Europe/Berlin") && all.contains("Etc/GMT+5"))
    }

    /// The changes of the offset that ICU4C 80 (tz 2026f) finds for 23 zones, at each third hour from 1880 to 2045.
    @Test func againstICU4C() throws {
        var expected: [String: [(Int, Int, Int)]] = [:]
        for line in golden("zone-offsets-icu4c.txt") {
            let fields = line.split(separator: "\t")
            expected[String(fields[0]), default: []].append((Int(fields[1])!, Int(fields[2])!, Int(fields[3])!))
        }
        #expect(expected.count == 23)
        for (identifier, changes) in expected {
            let zone = try zone(identifier)
            var found: [(Int, Int, Int)] = []
            var before: (standard: Int, daylight: Int)? = nil
            var time = -2_840_140_800
            while time <= 2_366_841_600 {
                let offset = zone.offset(atSecondsSince1970: Double(time))
                if before == nil || before! != offset {
                    found.append((time, offset.standard, offset.daylight))
                    before = offset
                }
                time += 10_800
            }
            #expect(found.count == changes.count && zip(found, changes).allSatisfy { $0 == $1 }, "\(identifier)")
        }
    }
}

@Suite struct TimeZoneFormatTests {
    func text(_ pattern: String, _ locale: String, _ zone: String, _ when: Double) throws -> String {
        let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
        return formatter.format(secondsSince1970: when, in: try #require(full.timeZones.zone(identifier: zone)))
    }

    @Test func aZoneInAPattern() throws {
        let winter = seconds(2024, 1, 5, 9, 7), summer = seconds(2024, 7, 14, 12)
        // The time is the time of the zone.
        #expect(try text("HH:mm", "en", "Europe/Berlin", winter) == "10:07" && text("HH:mm", "en", "Europe/Berlin", summer) == "14:00")
        #expect(try text("d MMM, HH:mm", "en", "Pacific/Apia", seconds(2024, 1, 5, 12)) == "6 Jan, 01:00")
        // The names of the zone at that time.
        #expect(try text("zzzz", "en", "Europe/Berlin", winter) == "Central European Standard Time")
        #expect(try text("zzzz", "en", "Europe/Berlin", summer) == "Central European Summer Time")
        #expect(try text("zzzz", "de", "America/Los_Angeles", summer) == "Nordamerikanische Westküsten-Sommerzeit")
        #expect(try text("z", "en", "America/Los_Angeles", winter) == "PST" && text("z", "en", "America/Los_Angeles", summer) == "PDT")
        // English of the world has no "PST": the short name is the offset.
        #expect(try text("z", "en-GB", "America/Los_Angeles", winter) == "GMT-8")
        #expect(try text("z", "en", "Europe/Berlin", winter) == "GMT+1")
        // An identifier of the tz database that has another identifier in CLDR.
        #expect(try text("zzzz", "en", "Asia/Kolkata", winter) == "India Standard Time")
        #expect(try text("zzzz", "en", "UTC", winter) == "Coordinated Universal Time")
        // Before 1970 a zone has no metazone, unless CLDR says so: the offset.
        #expect(try text("zzzz", "en", "Europe/Berlin", seconds(1900, 6, 15)) == "GMT+01:00")
        #expect(try text("zzzz", "en", "Europe/Berlin", seconds(1880, 6, 15)) == "GMT+00:53:28")
    }

    @Test func offsets() throws {
        let winter = seconds(2024, 1, 5, 9, 7)
        #expect(try text("Z | ZZZZ | ZZZZZ", "en", "Europe/Berlin", winter) == "+0100 | GMT+01:00 | +01:00")
        #expect(try text("O | OOOO", "en", "Asia/Kolkata", winter) == "GMT+5:30 | GMT+05:30")
        #expect(try text("O | OOOO", "fr", "America/New_York", winter) == "UTC−5 | UTC−05:00")
        #expect(try text("X | XX | XXX | XXXX | XXXXX", "en", "Asia/Kolkata", winter) == "+0530 | +0530 | +05:30 | +0530 | +05:30")
        #expect(try text("X | XX | XXX | x | xx | xxx", "en", "UTC", winter) == "Z | Z | Z | +00 | +0000 | +00:00")
        #expect(try text("X | x", "en", "America/New_York", winter) == "-05 | -05")
        // An offset with seconds, from the time before standard time.
        #expect(try text("ZZZZZ | XXX | XXXXX | O", "en", "Europe/Berlin", seconds(1880, 1, 1)) == "+00:53:28 | +00:53 | +00:53:28 | GMT+0:53:28")
        // The digits of the locale.
        #expect(try text("OOOO", "ar-EG", "Africa/Cairo", winter) == "غرينتش+٠٢:٠٠")
        #expect(ZoneOffsets.iso8601(-45, extended: true, zulu: true, short: false, seconds: false) == "Z")
        #expect(ZoneOffsets.iso8601(-45, extended: true, zulu: true, short: false, seconds: true) == "-00:00:45")
    }

    @Test func identifiersAndCities() throws {
        let winter = seconds(2024, 1, 5, 9, 7)
        #expect(try text("V | VV | VVV", "en", "Europe/Berlin", winter) == "deber | Europe/Berlin | Berlin")
        #expect(try text("V | VV | VVV", "ja", "Asia/Kolkata", winter) == "inccu | Asia/Kolkata | コルカタ")
        #expect(try text("VVV", "en", "America/Indiana/Knox", winter) == "Knox, Indiana")
        #expect(try text("VVV", "de", "America/Sao_Paulo", winter) == "São Paulo")
    }

    /// With no zone, a zone field is the offset in the words of root.
    @Test func noZone() throws {
        let formatter = try #require(full.dateFormat.formatter(pattern: "HH:mm z | zzzz | XXX", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "de"))
        #expect(formatter.format(secondsSince1970: 0, offsetFromUTC: 19800) == "05:30 GMT+5:30 | GMT+05:30 | +05:30")
        #expect(formatter.format(secondsSince1970: 0) == "00:00 GMT+0 | GMT+00:00 | Z")
    }

    /// 17 forms of a zone in a pattern, as ICU4C 80 writes them: 24 zones, 7 points in time, 13 locales.
    @Test func againstICU4C() throws {
        var same = 0, different: [String] = []
        var formatters: [String: DatePatternFormatter] = [:]
        var zones: [String: TimeZoneRules] = [:]
        for line in golden("zones-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let locale = String(fields[0]), identifier = String(fields[1])
            if formatters[locale] == nil {
                formatters[locale] = try #require(full.dateFormat.formatter(pattern: String(fields[2]), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            }
            if zones[identifier] == nil { zones[identifier] = try #require(full.timeZones.zone(identifier: identifier)) }
            if formatters[locale]!.format(secondsSince1970: Double(fields[3])!, in: zones[identifier]!) == fields[4] { same += 1 } else { different.append(String(line)) }
        }
        #expect(same > 2000)
        #expect(different.isEmpty, "\(different.prefix(2))")
    }
}

@Suite struct TimeZoneCutTests {
    /// A cut to some zones: a kept zone formats as with the full data, in the kept locales. Another zone is not there.
    @Test func theLibraryOnACutToZones() throws {
        let locales = ["de", "ja", "en-GB"]
        let zones = ["Asia/Kolkata", "US/Pacific", "Europe/Busingen", "UTC", "America/Indiana/Knox"]
        let cutSet = full.data.cut([
            "dates/names": CutRequest(locales: locales, calendars: ["gregorian"]),
            "dates/patterns": CutRequest(locales: locales, calendars: ["gregorian"]),
            "numbers": CutRequest(locales: locales),
            "zones/rules": CutRequest(locales: [], zones: zones),
            "zones/names": CutRequest(locales: locales, zones: zones),
        ]).data
        let cut = try LoadedData(cutSet)
        // The identifiers that the cut has: the zones, the zones that have the rules of the aliases, and the
        // zones that a generic name is compared with ("Central Time" is the name of America/Indiana/Knox when
        // its offset is that of America/Chicago; Europe/Busingen is compared with Europe/Berlin in German,
        // and with Europe/Paris in the other locales).
        #expect(cut.timeZones.identifiers == ["America/Chicago", "America/Indiana/Knox", "America/Los_Angeles", "America/New_York", "Asia/Kolkata",
                                              "Etc/UTC", "Europe/Berlin", "Europe/Busingen", "Europe/Paris", "Europe/Zurich", "US/Pacific", "UTC"])
        #expect(cut.timeZones.zone(identifier: "Asia/Tokyo") == nil)
        let pattern = "y-MM-dd HH:mm z | zzzz | ZZZZ | O | XXX | V | VV | VVV | VVVV | v | vvvv"
        var compared = 0
        for locale in locales {
            let small = try #require(cut.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            let whole = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            for identifier in zones {
                let smallZone = try #require(cut.timeZones.zone(identifier: identifier)), wholeZone = try #require(full.timeZones.zone(identifier: identifier))
                for when in [seconds(2024, 1, 5, 9, 7), seconds(2024, 7, 14, 12), seconds(1991, 10, 27, 8), seconds(1900, 6, 15), seconds(2090, 7, 1)] {
                    #expect(small.format(secondsSince1970: when, in: smallZone) == whole.format(secondsSince1970: when, in: wholeZone), "\(locale) \(identifier)")
                    compared += 1
                }
            }
        }
        #expect(compared == 75)
    }
}

@Suite struct GenericZoneNameTests {
    func text(_ pattern: String, _ zone: String, _ locale: String, _ when: Double = seconds(2024, 1, 5, 9, 7)) throws -> String {
        let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
        return formatter.format(secondsSince1970: when, in: try #require(full.timeZones.zone(identifier: zone)))
    }

    /// The expected values are those of ICU4C 80.
    @Test func genericNames() throws {
        // The name of the metazone, the same in winter and in summer.
        #expect(try text("v | vvvv", "America/Los_Angeles", "en") == "PT | Pacific Time")
        #expect(try text("v | vvvv", "America/Los_Angeles", "en", seconds(2024, 7, 14)) == "PT | Pacific Time")
        #expect(try text("vvvv", "Europe/Berlin", "de") == "Mitteleuropäische Zeit")
        // A zone with no daylight saving time: the standard name.
        #expect(try text("vvvv", "Asia/Tokyo", "en") == "Japan Standard Time")
        #expect(try text("vvvv", "Asia/Kolkata", "en") == "India Standard Time")
        // A zone with another offset than the zone of the metazone for the region of the locale: the place is added.
        #expect(try text("vvvv", "America/Phoenix", "en", seconds(2024, 7, 14)) == "Mountain Standard Time")
        #expect(try text("vvvv", "America/Vancouver", "en") == "Pacific Time")
        #expect(try text("v | vvvv", "America/Edmonton", "en", 688_546_800) == "MT (Canada) | Mountain Time (Canada)")
        #expect(try text("vvvv", "America/Boise", "en", 688_546_800) == "Mountain Time (Boise)")
        // No name of the metazone in the locale: the place of the zone.
        #expect(try text("v", "Europe/Berlin", "en") == "Germany Time")
        #expect(try text("v", "America/Sao_Paulo", "en") == "São Paulo Time")
        // A zone in no region: the offset.
        #expect(try text("v | vvvv", "Etc/GMT+5", "en") == "GMT-5 | GMT-05:00")
    }

    @Test func thePlaceOfAZone() throws {
        // A zone that stands for its region: the name of the region. Another zone: its city.
        #expect(try text("VVVV", "Europe/Berlin", "en") == "Germany Time" && text("VVVV", "Europe/Berlin", "de") == "Deutschland (Ortszeit)")
        #expect(try text("VVVV", "America/Los_Angeles", "en") == "Los Angeles Time" && text("VVVV", "Europe/Busingen", "en") == "Büsingen Time")
        #expect(try text("VVVV", "Asia/Tokyo", "ja") == "日本時間")
        #expect(try text("VVVV", "UTC", "en") == "GMT+00:00")
    }

    @Test func theChangesOfAZone() throws {
        let berlin = try #require(full.timeZones.zone(identifier: "Europe/Berlin"))
        // The last change before 5 January 2024: 29 October 2023, 01:00 UTC, from daylight saving time.
        let before = try #require(berlin.previousChange(atOrBefore: Int(seconds(2024, 1, 5)), days: 184))
        #expect(before.time == Int(seconds(2023, 10, 29, 1)) && before.daylightBefore == 3600)
        let after = try #require(berlin.nextChange(after: Int(seconds(2024, 1, 5)), days: 184))
        #expect(after.time == Int(seconds(2024, 3, 31, 1)) && after.daylightAfter == 3600)
        let tokyo = try #require(full.timeZones.zone(identifier: "Asia/Tokyo"))
        #expect(tokyo.previousChange(atOrBefore: Int(seconds(2024, 1, 5)), days: 184) == nil && tokyo.nextChange(after: 0, days: 184) == nil)
        // A time of the clock: 02:30 on 31 March 2024 is not on the clock in Berlin; it is taken with the offset before
        // the change. 02:30 on 27 October 2024 is on the clock twice; it is taken with the offset after the change.
        #expect(berlin.offset(atLocalSeconds: Int(seconds(2024, 3, 31, 2, 30))).daylight == 0)
        #expect(berlin.offset(atLocalSeconds: Int(seconds(2024, 3, 31, 3))).daylight == 3600)
        #expect(berlin.offset(atLocalSeconds: Int(seconds(2024, 10, 27, 1, 59))).daylight == 3600)
        #expect(berlin.offset(atLocalSeconds: Int(seconds(2024, 10, 27, 2, 30))).daylight == 0)
        #expect(berlin.offset(atLocalSeconds: Int(seconds(2040, 7, 1))) == (3600, 3600) && berlin.offset(atLocalSeconds: Int(seconds(2040, 1, 1))) == (3600, 0))
    }
}

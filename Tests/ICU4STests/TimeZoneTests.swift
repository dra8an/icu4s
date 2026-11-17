// Time zones: the offset of a zone from UTC at a point in time.

import Foundation
import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct TimeZoneTests {
    func zone(_ identifier: String) throws -> ICUTimeZone { try #require(full.timeZones.zone(identifier: identifier)) }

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

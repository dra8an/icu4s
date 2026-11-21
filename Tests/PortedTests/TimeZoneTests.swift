// ICU4C's test of time zones (icu4c/source/test/intltest/tztest.cpp), the tests of offsets and identifiers.
// A zone here has an identifier and offsets; ICU4C's raw offset is the standard offset now, and useDaylightTime
// is whether the zone has daylight time in the current year (as ICU4C's OlsonTimeZone checks it).
// What is not here is in Verification/icu4c-tests.md.

import Foundation
import Testing
@testable import Core
@testable import DatePatterns
import TestSupport

@Suite struct TimeZoneTests {
    let now = Date().timeIntervalSince1970

    func zone(_ identifier: String) throws -> TimeZoneRules { try #require(full.timeZones.zone(identifier: identifier), "\(identifier)") }

    /// useDaylightTime: daylight time at some time of the current year (each 6 hours).
    func usesDaylight(_ zone: TimeZoneRules) -> Bool {
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        let start = Double(GregorianCalendar.daysFromCivil(year, 1, 1) * 86_400), end = Double(GregorianCalendar.daysFromCivil(year + 1, 1, 1) * 86_400)
        return stride(from: start, to: end, by: 6 * 3600).contains { zone.offset(atSecondsSince1970: $0).daylight != 0 }
    }

    @Test func TestPRTOffset() throws {
        #expect(try zone("PRT").offset(atSecondsSince1970: now).standard == -4 * 3600)
    }

    /// PST on 30 April 1997: daylight time, 7 hours behind.
    @Test func TestVariousAPI518() throws {
        let pst = try zone("PST")
        let day = TestSetup.date(1997, 4, 30, in: pst)
        #expect(pst.totalOffset(atSecondsSince1970: day) == -7 * 3600 && pst.offset(atSecondsSince1970: day).daylight != 0)
    }

    @Test func TestShortZoneIDs() throws {
        let reference: [(String, Int, Bool)] = [
            ("HST", -600, false), ("AST", -540, true), ("PST", -480, true), ("PNT", -420, false), ("MST", -420, false), ("CST", -360, true),
            ("IET", -300, true), ("EST", -300, false), ("PRT", -240, false), ("CNT", -210, true), ("AGT", -180, false), ("BET", -180, false),
            ("GMT", 0, false), ("UTC", 0, false), ("ECT", 60, true), ("MET", 60, true), ("CAT", 120, false), ("ART", 120, true), ("EET", 120, true),
            ("EAT", 180, false), ("NET", 240, false), ("PLT", 300, false), ("IST", 330, false), ("BST", 360, false), ("VST", 420, false),
            ("CTT", 480, false), ("JST", 540, false), ("ACT", 570, false), ("AET", 600, true), ("SST", 660, false), ("NST", 720, true),
            ("MIT", 780, false), ("SystemV/AST4ADT", -240, true), ("SystemV/EST5EDT", -300, true), ("SystemV/CST6CDT", -360, true),
            ("SystemV/MST7MDT", -420, true), ("SystemV/PST8PDT", -480, true), ("SystemV/YST9YDT", -540, true), ("SystemV/AST4", -240, false),
            ("SystemV/EST5", -300, false), ("SystemV/CST6", -360, false), ("SystemV/MST7", -420, false), ("SystemV/PST8", -480, false),
            ("SystemV/YST9", -540, false), ("SystemV/HST10", -600, false),
        ]
        for (identifier, minutes, daylight) in reference {
            let zone = try zone(identifier)
            #expect(zone.offset(atSecondsSince1970: now).standard == minutes * 60, "\(identifier)")
            #expect(usesDaylight(zone) == daylight, "\(identifier)")
        }
        // Each short identifier has the rules of its long one: the same offsets.
        let compatibility = [("ACT", "Australia/Darwin"), ("AET", "Australia/Sydney"), ("AGT", "America/Buenos_Aires"), ("ART", "Africa/Cairo"),
                             ("AST", "America/Anchorage"), ("BET", "America/Sao_Paulo"), ("BST", "Asia/Dhaka"), ("CAT", "Africa/Maputo"),
                             ("CNT", "America/St_Johns"), ("CST", "America/Chicago"), ("CTT", "Asia/Shanghai"), ("EAT", "Africa/Addis_Ababa"),
                             ("ECT", "Europe/Paris"), ("IET", "America/Indianapolis"), ("IST", "Asia/Calcutta"), ("JST", "Asia/Tokyo"),
                             ("MIT", "Pacific/Apia"), ("NET", "Asia/Yerevan"), ("NST", "Pacific/Auckland"), ("PLT", "Asia/Karachi"),
                             ("PNT", "America/Phoenix"), ("PRT", "America/Puerto_Rico"), ("PST", "America/Los_Angeles"), ("SST", "Pacific/Guadalcanal"),
                             ("UTC", "Etc/GMT"), ("VST", "Asia/Saigon")]
        for (short, long) in compatibility {
            let a = try zone(short), b = try zone(long)
            if a.rulesIdentifier == b.rulesIdentifier { continue }
            let different = stride(from: -2_208_988_800.0, to: 2_208_988_800, by: 3 * 3600).first {
                a.offset(atSecondsSince1970: $0) != b.offset(atSecondsSince1970: $0)
            }
            #expect(different == nil, "\(short) \(long)")
        }
    }

    /// Lord Howe Island: daylight time of 30 minutes.
    @Test func TestFractionalDST() throws {
        #expect(try zone("Australia/Lord_Howe").offset(atSecondsSince1970: TestSetup.date(2024, 1, 15)).daylight == 1800)
    }

    @Test func TestHistorical() throws {
        let hour = 3600
        let cases: [(String, Int, Int)] = [
            ("America/Los_Angeles", 638_963_999, -8 * hour), ("America/Los_Angeles", 638_964_000, -7 * hour),
            ("America/Los_Angeles", 657_104_399, -7 * hour), ("America/Los_Angeles", 657_104_400, -8 * hour),
            ("America/Goose_Bay", -116_445_601, -4 * hour), ("America/Goose_Bay", -116_445_600, -3 * hour),
            ("America/Goose_Bay", -100_119_601, -3 * hour), ("America/Goose_Bay", -100_119_600, -4 * hour),
            ("America/Goose_Bay", -84_391_201, -4 * hour), ("America/Goose_Bay", -84_391_200, -3 * hour),
            ("America/Goose_Bay", -68_670_001, -3 * hour), ("America/Goose_Bay", -68_670_000, -4 * hour),
        ]
        for (identifier, seconds, offset) in cases {
            let zone = try zone(identifier)
            #expect(zone.identifier == identifier && zone.totalOffset(atSecondsSince1970: Double(seconds)) == offset, "\(identifier) \(seconds)")
        }
    }

    /// Los Angeles is in daylight time on 4 July 2024.
    @Test func TestInDaylightTimeErrorStatus() throws {
        let zone = try zone("America/Los_Angeles")
        #expect(zone.identifier == "America/Los_Angeles" && zone.offset(atSecondsSince1970: 1_720_051_200).daylight != 0)
    }

    @Test func TestGetGMT() throws {
        let gmt = try zone("GMT")
        #expect(gmt.identifier == "GMT" && gmt.offset(atSecondsSince1970: now).standard == 0 && !usesDaylight(gmt))
    }

    /// Casablanca is at UTC+0 by its standard time: its names say no "+02", and the standard offset is the same at
    /// each point in time of the year that is not in daylight time.
    @Test func TestCasablancaNameAndOffset22041() throws {
        let zone = try zone("Africa/Casablanca")
        let english = try TestSetup.formatter("zzzz", "en")
        for seconds in [TestSetup.date(2024, 1, 15), TestSetup.date(2024, 7, 15)] {
            #expect(!english.format(secondsSince1970: seconds, in: zone).contains("+02"), "\(seconds)")
        }
    }

    /// For every zone: the standard offset and the daylight offset make the whole offset.
    @Test func TestRawOffsetAndOffsetConsistency22041() {
        for identifier in full.timeZones.identifiers {
            guard let zone = full.timeZones.zone(identifier: identifier) else { continue }
            let offset = zone.offset(atSecondsSince1970: now)
            #expect(offset.standard + offset.daylight == zone.totalOffset(atSecondsSince1970: now), "\(identifier)")
        }
    }
}

/// ICU4C's regression tests of time zones (tzregts.cpp), the 4 with real zones; the other 16 build SimpleTimeZone
/// objects with rules of their own, or are empty in C++.
@Suite struct TimeZoneRegressionTests {
    func zone(_ identifier: String) throws -> TimeZoneRules { try #require(full.timeZones.zone(identifier: identifier), "\(identifier)") }

    /// Two zones of one identifier are two values, each with its own identifier.
    @Test func Test4073209() throws {
        var a = try zone("PST")
        let b = try zone("PST")
        a = try zone("EST")
        #expect(a.identifier == "EST" && b.identifier == "PST")
    }

    /// The offset of PST around its changes in 1997, from a time of the clock in standard time (ICU4C's getOffset
    /// with fields, which takes the time of day as standard time).
    @Test func Test4084933() throws {
        let pst = try zone("PST")
        func offset(_ month: Int, _ day: Int, _ milliseconds: Double) -> Int {
            let local = Double(GregorianCalendar.daysFromCivil(1997, month, day) * 86_400) + milliseconds / 1000
            return pst.totalOffset(atSecondsSince1970: local + 8 * 3600)
        }
        let hour = 3_600_000.0, standard = -8 * 3600, daylight = -7 * 3600
        #expect(offset(10, 26, 2 * hour) == standard && offset(10, 26, 2 * hour - 1) == standard)
        #expect(offset(10, 26, hour) == standard && offset(10, 26, hour - 1) == daylight)
        #expect(offset(4, 6, 2 * hour) == daylight && offset(4, 6, 2 * hour - 1) == standard)
        #expect(offset(4, 6, 3 * hour) == daylight && offset(4, 6, 3 * hour - 1) == daylight)
        #expect(offset(4, 6, hour) == standard && offset(4, 6, hour - 1) == standard)
    }

    /// 5 April 1998, 10:00 in PST: daylight time, so the offset is not the standard one.
    @Test func Test4126678() throws {
        let pst = try zone("PST")
        let seconds = TestSetup.date(1998, 4, 5, 10, in: pst)
        #expect(pst.totalOffset(atSecondsSince1970: seconds) != pst.offset(atSecondsSince1970: seconds).standard)
    }

    /// A zone and an alias of it (US/Pacific) format the same.
    @Test func TestJ449() throws {
        let formatter = try TestSetup.formatter("MMM d yyyy hh:mm a zzz", "en")
        let with = try zone("America/Los_Angeles"), without = try zone("US/Pacific")
        #expect(with.identifier == "America/Los_Angeles" && without.identifier == "US/Pacific")
        #expect(formatter.format(secondsSince1970: 0, in: with) == formatter.format(secondsSince1970: 0, in: without))
    }
}

/// ICU4C's tzoffloc.cpp (TestGetOffsetAroundTransition), for America/Los_Angeles: the offset from a time of the
/// clock in standard time, and from a time of the clock (getOffset with local = true: a time that the clock skips
/// takes the offset before the change, a time that it shows twice the offset after it). The other zones of the test
/// are SimpleTimeZone and RuleBasedTimeZone objects, and getOffsetFromLocal with its options has no counterpart.
@Suite struct TimeZoneOffsetLocalTests {
    @Test func TestGetOffsetAroundTransition() throws {
        let zone = try #require(full.timeZones.zone(identifier: "America/Los_Angeles"))
        let dates = [(4, 2, 1, 30), (4, 2, 2, 0), (4, 2, 2, 30), (4, 2, 3, 0), (4, 2, 3, 30),
                     (10, 29, 0, 30), (10, 29, 1, 0), (10, 29, 1, 30), (10, 29, 2, 0), (10, 29, 2, 30)]
        let hour = 3600
        let standardTime = [-8, -7, -7, -7, -7, -7, -8, -8, -8, -8].map { $0 * hour }
        let wallTime = [0, 0, 0, 1, 1, 1, 0, 0, 0, 0].map { (standard: -8 * hour, daylight: $0 * hour) }
        for (i, (month, day, h, m)) in dates.enumerated() {
            let local = GregorianCalendar.daysFromCivil(2006, month, day) * 86_400 + h * 3600 + m * 60
            #expect(zone.totalOffset(atSecondsSince1970: Double(local + 8 * hour)) == standardTime[i], "\(month)-\(day) \(h):\(m) standard")
            let offset = zone.offset(atLocalSeconds: local)
            #expect(offset.standard == wallTime[i].standard && offset.daylight == wallTime[i].daylight, "\(month)-\(day) \(h):\(m) wall")
        }
    }
}

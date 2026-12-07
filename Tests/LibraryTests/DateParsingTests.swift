// The machine forms of the date values (overnight T20, decision 227): the cases of ICU4X's ixdtf
// (utils/ixdtf/src/parsers/tests.rs, version 2.4.0) and of its values (components/calendar/src/ixdtf.rs,
// components/time/src/ixdtf.rs), the values in their calendars and zones, and round trips.

import Testing
import CalendarCore
import CalendarSimple
@testable import DateParsing
import ZonedDateParsing
import DateTimeFormats
import Dates
import TestSupport

private func gregorian(_ year: Int32, _ month: UInt8, _ day: UInt8) throws -> PlainDate<Gregorian> {
    try PlainDate(year: .extended(year), month: .new(month), day: day, calendar: Gregorian())
}

@Suite struct DateParsingTests {
    /// ixdtf: texts that its date-time grammar (`parse`) reads.
    @Test func readsDateTimes() {
        let texts = [
            "20201108", "2020-11-08", "+002020-11-08T12:28:32.329402834[!America/Argentina/ComodRivadavia][!u-ca=iso8601]",
            "2020-04-08[America/Chicago]", "+002020-11-08", "-002020-11-08",
            "2020-11-08[!America/Argentina/ComodRivadavia][u-ca=iso8601][foo=bar]", "+0020201108[!u-ca=iso8601][f-1a2b=a0sa-2l4s]",
            "2020-11-11[!u-ca=iso8601][u-ca=iso8601]", "2020-11-11[u-ca=iso8601][!u-ca=iso8601]",
            "2021-01-29 02:12:48+01:00:00[u-ca=japanese][u-ca=iso8601][u-ca=gregorian]",
            "1970-01-01T00:00+00:00[!Africa/Abidjan]", "1970-01-01T00:00+00:00[UTC]", "1970-01-01T00:00Z[!Europe/Vienna]",
            "2022-11-08", "20220605", "2022-06-05T04", "2022-06-05t04:34", "2022-06-05 04:34:22", "2022-06-05 04:34:22.000",
            "2022-06-05 043422.000", "2024-08-24T14:00:00-05[-05]", "2024-08-24T14:00:00-05", "2024-08-24T14:00:00Z[America/Chicago]",
            "2024-08-24T14:00:00Z", "2025-01-15T15:23:30.1", "2025-01-15T15:23:30.12345678", "2025-01-15T15:23:30.123456789",
            "2020-01-01[Asia/Kolkata]", "2020-01-01[asia/kolkata]", "2020-01-01[cet]", "2021-01-29 02:12:48+01:00:00[u][u-ca=iso8601]",
            "2020-01-01[u-ca=foo]", "2020-01-01[c-et=foo]", "2020-01-01[cet=foo]",
        ]
        for text in texts { #expect(ISOText(text, time: false) != nil, "\(text)") }
    }

    /// ixdtf: texts that its date-time grammar does not read.
    @Test func rejectsDateTimes() {
        let texts = [
            "2020-04-08(America/Chicago]", "2020-04-08[America/Chicago)", "2020-04-08[America/ Chicago)", "2020-04-08[Amer",
            "2020-04-08[u-ca=iso8601][Europe/London]", "-000000-11-08", "-1000000-11-08", "+10000001108",
            "2021-02-29", "1900-02-29", "2021-04-31", "2021-04-00", "2021-00-29", "1900-13-29",
            "2021-01-29 02:12:48+01:00:00(u-ca=iso8601]", "2021-01-29 02:12:48+01:00:00[u-ca=iso8601)",
            "2021-01-29 02:12:48+01:00:00[u-ca=iso8601][!foo=bar]", "2021-01-29 02:12:48+01:00:00[!u-ca=iso8601][u-ca=japanese]",
            "2021-01-29 02:12:48+01:00:00[u-ca=japanese][u-ca=iso8601][!u-ca=gregorian]",
            "2020-01-00", "2020-01-32", "2020-02-30", "2021-02-29", "2020-00-01", "2020-13-01", "2020-01-01T", "2020-01-01T25:00:00",
            "2020-01-01T01:60:00", "2020-01-01T01:60:61", "2020-01-01junk", "2020-01-01T00:00:00junk", "2020-01-01T00:00:00+00:00junk",
            "2020-01-01T00:00:00+00:00[UTC]junk", "2020-01-01T00:00:00+00:00[UTC][u-ca=iso8601]junk", "02020-01-01", "2020-001-01",
            "2020-01-001", "2020-01-01T001", "2020-01-01T01:001", "2020-01-01T01:01:001", "2020-W01-1", "2020-001", "+0002020-01-01",
            "2020-01", "+002020-01", "01-01", "2020-W01",
            "-2022-06-05", "20-06-05", "2022-0605", "202206-05", "2022-06-05e",
            "2022-06-05  043422.000", "2022-06-05 04:3422.000", "2022-06-05 0434:22.000", "2022-06-05 03422.000", "2022-06-05 3:42:22.000",
            "2022-06-05 03:42:22;000",
            "2024-08-24T14:00:00-05:00[-05:00.123456789]", "2024-08-24T14:00:00-05:00[-05:00.123456]", "2024-08-24T14:00:00-05:00[-05:00.1]",
            "2024-08-24T14:00:00-05:00:60", "2024-08-24T14:00:00-050060", "2024-08-24T14:00:00-05:0060", "2024-08-24T14:00:00-05:00[-05:00:60]",
        ]
        for text in texts { #expect(ISOText(text, time: false) == nil, "\(text)") }
    }

    /// ixdtf: its time grammar (`parse_time`), with Temporal's ambiguity rule.
    @Test func times() {
        let good = ["T12:01:04", "12:01:04", "12:01:04[u-ca=iso8601]", "12:01:04[+04:00][u-ca=iso8601]",
                    "12:01:04-05:00[America/from_str_York][u-ca=iso8601]",
                    "2021-13", "202113", "2021-13[-13:00]", "202113[-13:00]", "0000-00", "000000", "0000-00[UTC]", "000000[UTC]",
                    "1314", "13-14", "1232", "0230", "0631", "0000", "00-00",
                    "15:23:30.1234567", "15:23:30.123456789", "15:23:30.1234567890", "15:23:30.123456789876"]
        for text in good { #expect(ISOText(text, time: true) != nil, "\(text)") }
        let bad = ["20240801", "24-12-08", "T19-12-08", "T19:12-089", "T19:120-08", "15:23:30.",
                   "1208-10", "2021-12", "2021-12[-12:00]", "1214", "0229", "1130", "12-14", "12-14[-14:00]", "202112", "202112[UTC]"]
        for text in bad { #expect(ISOText(text, time: true) == nil, "\(text)") }
    }

    /// The records: the fields, the offsets, the zone and the calendar as ixdtf's tests have them.
    @Test func records() throws {
        let max = try #require(ISOText("+002020-11-08T12:28:32.329402834[!America/Argentina/ComodRivadavia][!u-ca=iso8601]", time: false))
        #expect((max.record.year, max.record.month, max.record.day) == (2020, 11, 8))
        #expect((max.record.hour, max.record.minute, max.record.second, max.record.nanosecond) == (12, 28, 32, 329_402_834))
        #expect(max.zoneName == "America/Argentina/ComodRivadavia" && max.calendar == "iso8601")
        #expect(try #require(ISOText("-002020-11-08", time: false)).record.year == -2020)
        // The first calendar is kept when none is critical.
        #expect(try #require(ISOText("2021-01-29 02:12:48+01:00:00[u-ca=japanese][u-ca=iso8601][u-ca=gregorian]", time: false)).calendar == "japanese")
        let hour = try #require(ISOText("2024-08-24T14:00:00-05[-05]", time: false))
        #expect(hour.record.offset == ISORecord.offset && hour.record.offsetSeconds == -18_000)
        #expect(hour.record.zone == ISORecord.offset && hour.record.zoneOffsetSeconds == -18_000)
        let zulu = try #require(ISOText("2024-08-24T14:00:00Z[America/Chicago]", time: false))
        #expect(zulu.record.offset == ISORecord.utc && zulu.zoneName == "America/Chicago")
        let seconds = try #require(ISOText("2024-08-24T14:00:00-00:00:30", time: false))
        #expect(seconds.record.offsetSeconds == -30 && seconds.record.offsetHasSeconds)
        #expect(try #require(ISOText("2022-06-05 043422.000", time: false)).record.fractionDigits == 3)
    }

    /// The values: in their calendars (ICU4X: the date in the text is ISO's, the annotation must name the calendar).
    @Test func plainValues() throws {
        #expect(PlainDate(iso8601: "2025-01-05", calendar: Gregorian()) == (try gregorian(2025, 1, 5)))
        #expect(PlainDate(iso8601: "20250105[u-ca=gregory]", calendar: Gregorian()) == (try gregorian(2025, 1, 5)))
        #expect(PlainDate(iso8601: "2025-01-05T23:59:59Z[Asia/Tokyo]", calendar: Gregorian()) == (try gregorian(2025, 1, 5)))
        #expect(PlainDate(iso8601: "2025-01-01T00:00:00[u-ca=foo]", calendar: Gregorian()) == nil)    // ICU4X's invalid_calendar
        #expect(PlainDate(iso8601: "2025-01-05[u-ca=hebrew]", calendar: Gregorian()) == nil)
        #expect(PlainDate(iso8601: "2025-01-05[u-ca=Gregory]", calendar: Gregorian()) == nil)
        let hebrew = try #require(PlainDate(iso8601: "2025-01-05[u-ca=hebrew]", calendar: Hebrew()))
        #expect(hebrew == (try gregorian(2025, 1, 5)).converting(to: Hebrew()))
        #expect(PlainDate(iso8601: "2025-01-05", calendar: Hebrew()) == hebrew)
        #expect(PlainDate(iso8601: "2025-01-05[u-ca=iso8601]", calendar: Iso())?.extendedYear == 2025)
        #expect(PlainDate(iso8601: "-002020-11-08", calendar: Gregorian())?.extendedYear == -2020)
        #expect(PlainDate(iso8601: "2025-02-29", calendar: Gregorian()) == nil)

        #expect(PlainTime(iso8601: "10:07:03.5") == (try PlainTime(hour: 10, minute: 7, second: 3, nanosecond: 500_000_000)))
        #expect(PlainTime(iso8601: "T10:07") == (try PlainTime(hour: 10, minute: 7)))
        #expect(PlainTime(iso8601: "T100703,25") == (try PlainTime(hour: 10, minute: 7, second: 3, nanosecond: 250_000_000)))
        #expect(PlainTime(iso8601: "100703") == nil)    // ICU4X: "1007" at the start could be a month and day
        #expect(PlainTime(iso8601: "23:59:60") == (try PlainTime(hour: 23, minute: 59, second: 59)))
        #expect(PlainTime(iso8601: "15:23:30.1234567890") == nil)    // ICU4X's ExcessivePrecision
        #expect(PlainTime(iso8601: "1214") == nil)

        let dateTime = try #require(PlainDateTime(iso8601: "2025-01-05T10:07:03.5+01:00[Europe/Berlin]", calendar: Gregorian()))
        let (day, time) = (try gregorian(2025, 1, 5), try PlainTime(hour: 10, minute: 7, second: 3, nanosecond: 500_000_000))
        #expect(dateTime.date == day && dateTime.time == time)
        #expect(PlainDateTime(iso8601: "2025-01-05", calendar: Gregorian()) == nil)    // ICU4X's MissingFields
    }

    /// RFC 9557 to ZonedDateTime: the offset against the zone's rules (Temporal's "reject"), "Z", no offset.
    @Test func zoned() throws {
        let berlin = try #require(full.timeZones.zone(identifier: "Europe/Berlin"))
        func zoned(_ text: String) -> ZonedDateTime<Gregorian>? {
            guard let read = ISOText(text, time: false), let name = read.zoneName else { return nil }
            #expect(name == "Europe/Berlin")
            return ZonedDateTime(read: read, zoneIdentifier: name, zone: berlin, calendar: Gregorian())
        }
        let summer = ZonedDateTime(PlainDateTime(date: try gregorian(2024, 8, 8), time: try PlainTime(hour: 12, minute: 8, second: 19)), zone: berlin)
        #expect(zoned("2024-08-08T12:08:19+02:00[Europe/Berlin]")?.secondsSince1970 == summer.secondsSince1970)
        #expect(zoned("2024-08-08T12:08:19[Europe/Berlin]")?.secondsSince1970 == summer.secondsSince1970)
        #expect(zoned("2024-08-08T10:08:19Z[Europe/Berlin]")?.secondsSince1970 == summer.secondsSince1970)
        #expect(zoned("2024-08-08T12:08:19+01:00[Europe/Berlin]") == nil)    // Berlin is not at +01:00 then
        // The time that Berlin has twice (27 October 2024, 2:30): the offset chooses.
        #expect(zoned("2024-10-27T02:30+02:00[Europe/Berlin]")?.offsetSeconds == 7200)
        #expect(zoned("2024-10-27T02:30+01:00[Europe/Berlin]")?.offsetSeconds == 3600)
        #expect(zoned("2024-10-27T02:30[Europe/Berlin]")?.offsetSeconds == 7200)
        #expect(zoned("2024-08-08T12:08:19+02:00[+02:00]") == nil)
        #expect(zoned("2024-08-08[Europe/Berlin]") == nil)    // no time
        #expect(zoned("2024-08-08T12:08:19+23:59:59.999999999[Europe/Berlin]") == nil)    // ICU4X's max_possible_rfc_9557_utc_offset
        let hebrew = try #require(ISOText("2024-08-08T12:08:19+02:00[Europe/Berlin][u-ca=hebrew]", time: false))
        #expect(ZonedDateTime(read: hebrew, zoneIdentifier: "Europe/Berlin", zone: berlin, calendar: Gregorian()) == nil)
        #expect(ZonedDateTime(read: hebrew, zoneIdentifier: "Europe/Berlin", zone: berlin, calendar: Hebrew())?.secondsSince1970
                == summer.secondsSince1970)
    }

    /// Round trips: the ISO form (proleptic Gregorian, as ISO 8601 and Temporal) of 9,994 days from year -9999 to 9999,
    /// every 731 days, read back as the same day. `Gregorian` and `Iso` are ICU4C's calendars, Julian before 1582-10-15:
    /// the fields of such a day differ from the text's (decision 227). Before 4717 BCE this found a bug of
    /// swift-foundation's day numbers, fixed in icu4s (Docs/Swift-Foundation-bugs/main/
    /// Gregorian-before-4717-BCE-a-day-late-2026-12-06.md).
    @Test func roundTrips() throws {
        func padded(_ value: Int, _ width: Int) -> String {
            let digits = String(abs(value))
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        for day in stride(from: Int64(-3_652_059), through: 3_652_059, by: 731) {
            let (year, month, dayOfMonth) = GregorianArithmetic.gregorianFromFixed(RataDie(day))
            let yearText = (0...9999).contains(year) ? padded(Int(year), 4) : (year < 0 ? "-" : "+") + padded(Int(year), 6)
            let text = "\(yearText)-\(padded(Int(month), 2))-\(padded(Int(dayOfMonth), 2))"
            #expect(PlainDate(iso8601: text, calendar: Iso())?.rataDie == RataDie(day), "\(text)")
            #expect(PlainDate(iso8601: text, calendar: Gregorian())?.rataDie == RataDie(day), "\(text)")
            if day >= 577_736 {    // 1582-10-15: the fields are the text's
                let date = try #require(PlainDate(iso8601: text, calendar: Iso()))
                #expect((date.extendedYear, date.month.number, date.day) == (year, month, dayOfMonth), "\(text)")
            }
        }
        for second in stride(from: 0, to: 86_400, by: 997) {
            let time = PlainTime(secondOfDay: second, nanosecond: second * 1_003)
            #expect(PlainTime(iso8601: time.description) == time, "\(time)")
        }
    }

    /// The fix of swift-foundation's day numbers before 4717 BCE: every 7th day of the years -9999 to -4700 comes back
    /// as the same day in `Gregorian`, `Iso` and `Julian` (they are the Julian calendar then).
    @Test func daysBefore4717BCE() {
        let first = GregorianArithmetic.fixedFromGregorian(year: -9999, month: 1, day: 1).dayNumber
        let last = GregorianArithmetic.fixedFromGregorian(year: -4700, month: 12, day: 31).dayNumber
        var wrong = 0
        for day in stride(from: first, through: last, by: 7) {
            let gregorian = PlainDate.fromRataDie(RataDie(day), calendar: Gregorian())
            let julian = PlainDate.fromRataDie(RataDie(day), calendar: Julian())
            if gregorian.rataDie.dayNumber != day || PlainDate.fromRataDie(RataDie(day), calendar: Iso()).rataDie.dayNumber != day
                || (gregorian.extendedYear, gregorian.month.number, gregorian.day) != (julian.extendedYear, julian.month.number, julian.day) {
                wrong += 1
            }
        }
        #expect(wrong == 0)
    }
}

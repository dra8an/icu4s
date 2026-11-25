// ICU4X's date range tests (components/datetime/tests/range.rs, ICU4X at d39c574) on DateRangeFormatter: the texts of
// test_date_range_gregorian, test_date_range_any_calendar_dynamic_conversion, test_date_range_hebrew_leap,
// test_minute_optional_hour_cycle, test_date_range_ej and test_root_fallback_issues_field_order. The library's range
// formats are ICU4C's DateIntervalFormat with the field set's skeleton (the bar is ICU4C), so where ICU4X's text is
// another, the test has ICU4C's, with the reason (checked with Verification/oracle/icu_date_intervals.cpp, 2026-11-25).
// Not ported: the tests that only check that ICU4X panics (names not loaded), the parts, and the zone test (ICU4X's
// offsets without a zone).

import Testing
import Core
import Dates
@testable import DateIntervals
import DateTimeFormats
import TestSupport

@Suite struct ICU4XDateRangeTests {
    private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }
    private func date(_ y: Int32, _ m: UInt8, _ d: UInt8) throws -> PlainDate<Gregorian> {
        try PlainDate(year: .extended(y), month: .new(m), day: d, calendar: Gregorian())
    }
    private func dateTime(_ y: Int32, _ m: UInt8, _ d: UInt8, _ hour: Int, _ minute: Int = 0) throws -> PlainDateTime<Gregorian> {
        PlainDateTime(date: try date(y, m, d), time: try PlainTime(hour: hour, minute: minute, second: 0, nanosecond: 0))
    }
    private func range<FS: FieldSet>(_ fieldSet: FS, _ locale: String, _ calendar: String = "gregorian") -> DateRangeFormatter<FS> {
        full.dateIntervalFormat.dateRangeFormatter(fieldSet, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)!
    }

    @Test func gregorian() throws {
        let start = try dateTime(2023, 12, 22, 9), sameDay = try dateTime(2023, 12, 22, 17)
        let nextDay = try dateTime(2023, 12, 23, 17), nextMonth = try dateTime(2024, 1, 5, 17)
        let ymd = range(DateFieldSet.yearMonthDay(.medium), "en")
        #expect(same(ymd.format(start, sameDay), "Dec 22, 2023"))
        #expect(same(ymd.format(start, nextDay), "Dec 22\u{2009}–\u{2009}23, 2023"))
        #expect(same(ymd.format(start, nextMonth), "Dec 22, 2023\u{2009}–\u{2009}Jan 5, 2024"))

        let hm = range(TimeFieldSet.time(.minute), "en")
        #expect(same(hm.format(start.time, sameDay.time), "9:00\u{202F}AM\u{2009}–\u{2009}5:00\u{202F}PM"))
        #expect(same(hm.format(start.time, try PlainTime(hour: 11, minute: 0, second: 0, nanosecond: 0)), "9:00\u{2009}–\u{2009}11:00\u{202F}AM"))

        let ymdt = range(DateFieldSet.yearMonthDay(.medium).withTime(.second), "en")
        // ICU4X writes the seconds only where the dates differ ("9:00 AM – 5:00 PM" on one day); ICU4C's interval
        // pattern for yMMMdjms keeps them.
        #expect(same(ymdt.format(start, sameDay), "Dec 22, 2023, 9:00:00\u{202F}AM\u{2009}–\u{2009}5:00:00\u{202F}PM"))
        #expect(same(ymdt.format(start, nextDay), "Dec 22, 2023, 9:00:00\u{202F}AM\u{2009}–\u{2009}Dec 23, 2023, 5:00:00\u{202F}PM"))
    }

    @Test func buddhistInThai() throws {
        let f = range(DateFieldSet.yearMonthDay(.medium), "th-u-ca-buddhist", "buddhist")
        let start = try date(2023, 12, 22).converting(to: Buddhist()), end = try date(2023, 12, 23).converting(to: Buddhist())
        #expect(same(f.format(start, end), "22–23 ธ.ค. 2566"))
    }

    @Test func hebrewLeapMonths() throws {
        let f = range(DateFieldSet.yearMonthDay(.medium), "en", "hebrew")
        let start = try date(2011, 3, 4).converting(to: Hebrew()), end = try date(2011, 4, 3).converting(to: Hebrew())
        #expect(same(f.format(start, end), "28 Adar I\u{2009}–\u{2009}28 Adar II 5771"))
    }

    /// A time with the minutes left out where they are 0 (ICU4X's MinuteOptional), by the hour cycle of the locale and
    /// of the keyword hc.
    @Test func minuteOptionalHourCycle() throws {
        let seven = try PlainTime(hour: 7, minute: 0, second: 0, nanosecond: 0), eight = try PlainTime(hour: 8, minute: 0, second: 0, nanosecond: 0)
        let quarter = try PlainTime(hour: 7, minute: 15, second: 0, nanosecond: 0)
        let twelve = ("7\u{2009}–\u{2009}8\u{202F}AM", "7:00\u{2009}–\u{2009}7:15\u{202F}AM")
        let twentyFour = ("07:00\u{2009}–\u{2009}08:00", "07:00\u{2009}–\u{2009}07:15")
        // The values c12 and c24 of hc: ICU4C 80 does not know them and takes the locale's hour cycle (en-US 12, fr 24);
        // ICU4X reads them as h12 and h23.
        for (locale, expected) in [("en-US", twelve), ("fr", twentyFour), ("en-US-u-hc-h23", twentyFour), ("fr-u-hc-h12", twelve),
                                   ("fr-u-hc-h11", twelve), ("en-US-u-hc-c24", twelve), ("fr-u-hc-c12", twentyFour)] {
            let f = range(TimeFieldSet.time(.minuteOptional), locale)
            #expect(same(f.format(seven, eight), expected.0), "\(locale)")
            #expect(same(f.format(seven, quarter), expected.1), "\(locale)")
        }
    }

    @Test func weekdayWithTime() throws {
        let start = try dateTime(2024, 8, 9, 20, 40), sameDay = try dateTime(2024, 8, 9, 21, 50), nextDay = try dateTime(2024, 8, 10, 21, 50)
        let f = range(DateFieldSet.weekday(.short).withTime(.minute), "en-US")
        // ICU4C's DateIntervalFormat for Ejm (ICU4X: "Fri 8:40 PM – Fri 9:50 PM" and "Fri 8:40 PM – Sat 9:50 PM"): en's
        // interval patterns for Ejm keep the weekday once on one day, and on 2 days fall back to the pattern of the day
        // ("d E"), so the day of the month shows.
        #expect(same(f.format(start, sameDay), "Fri, 8:40\u{2009}–\u{2009}9:50\u{202F}PM"))
        #expect(same(f.format(start, nextDay), "9 Fri, 8:40\u{202F}PM\u{2009}–\u{2009}10 Sat, 9:50\u{202F}PM"))
    }

    /// German in the Buddhist and Hebrew calendars, which have no patterns of their own in German: root's.
    @Test func rootFallbackFieldOrder() throws {
        let start = try date(2023, 12, 22), end = try date(2023, 12, 23)
        let buddhist = range(DateFieldSet.yearMonthDay(.medium), "de-u-ca-buddhist", "buddhist")
        #expect(same(buddhist.format(start.converting(to: Buddhist()), end.converting(to: Buddhist())), "BE 2566-12-22\u{2009}–\u{2009}2566-12-23"))
        let hebrew = range(DateFieldSet.yearMonthDay(.medium), "de-u-ca-hebrew", "hebrew")
        #expect(same(hebrew.format(start.converting(to: Hebrew()), end.converting(to: Hebrew())), "AM 5784-04-10\u{2009}–\u{2009}5784-04-11"))
    }
}

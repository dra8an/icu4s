// The examples of ICU4X's documentation of date formatting (components/datetime/src/options/mod.rs, version 2.4.0), on
// DateTimeFormatter (decision 108). They show ICU4X's rules for the field sets and their options; the patterns come from
// ICU4C's pattern generator (the bar for the text is ICU4C, checked in Scripts/verify-icu4c.sh dates).

import Testing
import Core
@testable import DateTimeFormats
import Dates
import TestSupport

private func gregorian(_ year: Int32, _ month: UInt8, _ day: UInt8) throws -> PlainDate<Gregorian> {
    try PlainDate(year: .extended(year), month: .new(month), day: day, calendar: Gregorian())
}

private func formatter<FS: FieldSet>(_ fieldSet: FS, _ locale: String = "en-US") throws -> DateTimeFormatter<FS> {
    try #require(full.dateFormat.dateTimeFormatter(fieldSet, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
}

@Suite struct DateTimeFormatterTests {
    /// The example of Length.
    @Test func lengths() throws {
        let date = try gregorian(2000, 1, 1)
        #expect(try formatter(DateFieldSet.yearMonthDay(.short)).format(date) == "1/1/00")
        #expect(try formatter(DateFieldSet.yearMonthDay(.medium)).format(date) == "Jan 1, 2000")
        #expect(try formatter(DateFieldSet.yearMonthDay(.long)).format(date) == "January 1, 2000")
    }

    /// A field set by a leading dot, where the function takes any field set.
    @Test func leadingDot() throws {
        let date = try gregorian(2025, 1, 5)
        #expect(full.dateFormat.dateTimeFormatter(.yearMonthDayWeekday(.long), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "de")?.format(date)
                == "Sonntag, 5. Januar 2025")
        #expect(full.dateFormat.dateTimeFormatter(.yearMonth(.long), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en")?.format(date)
                == "January 2025")
        #expect(full.dateFormat.dateTimeFormatter(.time(.hour), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "de")?
            .format(try PlainTime(hour: 15)) == "15 Uhr")
    }

    /// The example of Alignment.
    @Test func alignment() throws {
        let date = try gregorian(2025, 1, 1)
        #expect(try formatter(DateFieldSet.yearMonthDay(.short)).format(date) == "1/1/25")
        #expect(try formatter(DateFieldSet.yearMonthDay(.short, alignment: .column)).format(date) == "01/01/25")
    }

    /// The examples of YearStyle (Auto, Full, WithEra).
    @Test func yearStyles() throws {
        let ancient = try gregorian(-1000, 1, 1), now = try gregorian(2025, 1, 1)
        let auto = try formatter(DateFieldSet.yearMonthDay(.short, yearStyle: .auto))
        #expect(auto.format(ancient) == "1/1/1001 BC")
        #expect(auto.format(now) == "1/1/25")
        let fullYear = try formatter(DateFieldSet.yearMonthDay(.short, yearStyle: .full))
        #expect(fullYear.format(ancient) == "1/1/1001 BC")
        #expect(fullYear.format(now) == "1/1/2025")
        #expect(try formatter(DateFieldSet.yearMonthDay(.short, yearStyle: .withEra)).format(now) == "1/1/2025 AD")
        // A year that needs its century: 1900 is not "00".
        #expect(auto.format(try gregorian(1900, 1, 1)) == "1/1/1900")
    }

    /// The example of TimePrecision: 5 precisions × 3 times.
    @Test func timePrecision() throws {
        let times = [try PlainTime(hour: 7), try PlainTime(hour: 7, second: 10), try PlainTime(hour: 7, minute: 12, second: 20, nanosecond: 543_200_000)]
        let expected: [(TimePrecision, [String])] = [
            (.hour, ["7 AM", "7 AM", "7 AM"]),
            (.minute, ["7:00 AM", "7:00 AM", "7:12 AM"]),
            (.second, ["7:00:00 AM", "7:00:10 AM", "7:12:20 AM"]),
            (.subsecond(digits: 2), ["7:00:00.00 AM", "7:00:10.00 AM", "7:12:20.54 AM"]),
            (.minuteOptional, ["7 AM", "7 AM", "7:12 AM"]),
        ]
        for (precision, texts) in expected {
            let format = try formatter(TimeFieldSet.time(precision))
            #expect(times.map(format.format) == texts.map { $0.replacingOccurrences(of: " ", with: "\u{202F}") }, "\(precision)")
        }
        // The example of SubsecondDigits: 4:12:20.54 PM.
        #expect(try formatter(TimeFieldSet.time(.subsecond(digits: 2))).format(try PlainTime(hour: 16, minute: 12, second: 20, nanosecond: 543_200_000))
                == "4:12:20.54\u{202F}PM")
    }

    /// A date in another calendar is the same day in the calendar of the formatter; a ZonedDateTime is its local time.
    @Test func valuesAndZones() throws {
        let hebrew = try PlainDate(year: .extended(5785), month: .new(5), day: 1, calendar: Hebrew())
        #expect(try formatter(DateFieldSet.yearMonthDay(.medium)).format(hebrew) == "Jan 30, 2025")
        let berlin = try #require(full.timeZones.zone(identifier: "Europe/Berlin"))
        let zoned = ZonedDateTime(secondsSince1970: 1_704_445_623, zone: berlin, calendar: Gregorian())
        #expect(zoned.dateTime.description == "gregorian: 2024-M01-5 10:07:03")
        let withZone = try formatter(DateFieldSet.yearMonthDay(.medium).withTime(.minute).withZone(.specificLong), "de")
        #expect(withZone.format(zoned) == "05.01.2024, 10:07 Mitteleuropäische Normalzeit")
        // A local time that the zone skips (the clocks go forward at 2:00 on 31 March 2024) moves forward by the gap.
        let skipped = PlainDateTime(date: try gregorian(2024, 3, 31), time: try PlainTime(hour: 2, minute: 30))
        #expect(ZonedDateTime(skipped, zone: berlin).dateTime.time.description == "03:30:00")
        // A local time that the zone has twice (27 October 2024, 2:30) is the earlier one, in summer time.
        let twice = ZonedDateTime(PlainDateTime(date: try gregorian(2024, 10, 27), time: try PlainTime(hour: 2, minute: 30)), zone: berlin)
        #expect(twice.offsetSeconds == 7200)
    }
}

/// The field sets against ICU4C (Tests/Golden/fieldsets-icu4c.txt: the field sets and instants of
/// Verification/fieldset_cases.py in en, de, ar, ja and 4 calendars). The comparison of all identifiers and calendars is
/// in Scripts/verify-icu4c.sh dates.
@Suite struct FieldSetGoldenTests {
    @Test func againstICU4C() throws {
        var formatters: [String: ((Double) -> String)?] = [:]
        var count = 0, wrong: [String] = []
        for line in golden("fieldsets-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + "|" + f[1] + "|" + f[2]
            if formatters[key] == nil { formatters[key] = fieldSetFormatter(f[2], calendar: f[1], locale: f[0]) }
            let text = formatters[key]!.map { $0(Double(f[3])!) } ?? "ERROR"
            if text != f[4] { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[3]): \(text) | ICU4C \(f[4])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 4 * 4 * 101 * 7)
    }
}

/// The ranges of field sets against ICU4C's DateIntervalFormat with the skeleton of the field set
/// (Tests/Golden/fieldset-ranges-icu4c.txt: the pairs of Verification/fieldset_cases.py in en, de, ar, ja and 4 calendars).
@Suite struct FieldSetRangeGoldenTests {
    @Test func againstICU4C() throws {
        var formatters: [String: ((Double, Double) -> String)?] = [:]
        var count = 0, wrong: [String] = []
        for line in golden("fieldset-ranges-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + "|" + f[1] + "|" + f[2]
            if formatters[key] == nil { formatters[key] = fieldSetRangeFormatter(f[2], calendar: f[1], locale: f[0]) }
            let ends = f[3].split(separator: " ").map { Double($0)! }
            let text = formatters[key]!.map { $0(ends[0], ends[1]) } ?? "ERROR"
            if text != f[4] { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[3]): \(text) | ICU4C \(f[4])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 4 * 4 * 101 * 7)
    }
}

// The date parsers (overnight T22, decision 229): ICU4C's strict SimpleDateFormat parse on the formatters' patterns.

import Testing
@testable import DatePatterns
@testable import DatePatternParsing
import TestSupport

private func formatter(_ date: DateStyle?, _ time: DateStyle?, _ calendar: String, _ locale: String) -> DatePatternFormatter {
    full.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)!
}

@Suite struct DatePatternParsingTests {
    /// What the formatters write, read back: the styles of 8 locales and 11 calendars, 36 moments from 1950 to 2040. A
    /// Chinese year with no related year and no era ("ji-chou", "26": its year in the cycle of 60) is that year of any
    /// cycle: left out (ICU4C takes the current cycle).
    @Test func roundTrips() {
        let moments: [Double] = (0..<36).map { -631_152_000 + Double($0) * 79_123_457 }    // 1950 to 2040, seconds kept
        var failures: [String] = []
        for calendar in ["gregorian", "japanese", "buddhist", "roc", "hebrew", "islamic-civil", "chinese", "persian", "coptic", "ethiopic", "indian"] {
            for locale in ["en", "de", "fr", "ja", "ar", "ru", "zh", "he"] {
                for (date, time) in [(DateStyle.long, DateStyle.medium), (.medium, .medium), (.full, nil), (.short, .short)] {
                    let format = formatter(date, time, calendar, locale)
                    // The window of 2-digit years from the year of 1950-01-01 in the calendar's own years.
                    let start = Int(formatter(nil, nil, calendar, "en").replacingPattern("y").format(secondsSince1970: moments[0], offsetFromUTC: 0))
                    let parser = DatePatternParser(format, twoDigitYearStart: start)
                    guard parser.rules.isSupported else { continue }
                    if (calendar == "chinese" || calendar == "dangi") && !format.pattern.contains("r") && !format.pattern.contains("G") { continue }
                    for moment in moments {
                        let text = format.format(secondsSince1970: moment, offsetFromUTC: 0)
                        // What the pattern shows: the time to the second, or to the minute, or the day.
                        let unit: Double = time == .medium ? 1 : time == .short ? 60 : 86_400
                        let expected = (moment / unit).rounded(.down) * unit
                        let parsed = parser.parse(text)
                        if parsed != expected { failures.append("\(calendar) \(locale) \(format.pattern) | \(text) -> \(parsed.map { String($0) } ?? "nil"), expected \(expected)") }
                    }
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.count) failures; \(failures.prefix(25).joined(separator: "\n"))")
    }

    @Test func strictness() throws {
        let parser = DatePatternParser(formatter(.medium, nil, "gregorian", "en"), twoDigitYearStart: nil)
        #expect(parser.parse("Jan 5, 2025") == 1_736_035_200)
        #expect(parser.parse("jan 5, 2025") == 1_736_035_200)    // names without regard to case
        #expect(parser.parse("Feb 30, 2025") == nil)              // an impossible date
        #expect(parser.parse("Jan 5,2025") == nil)                // the pattern's space
        #expect(parser.parse("Jan 5, 2025 ") == nil)              // the whole text
        let short = DatePatternParser(formatter(.short, nil, "gregorian", "en"), twoDigitYearStart: nil)
        #expect(short.parse("1/5/25") == nil)                     // a year of 2 digits needs a window
        let window = DatePatternParser(formatter(.short, nil, "gregorian", "en"), twoDigitYearStart: 1950)
        #expect(window.parse("1/5/25") == 1_736_035_200)
        #expect(window.parse("1/5/49") == 2_493_417_600)          // 2049
    }
}

import CalendarCore
import Dates
import DateTimeFormats
@testable import DateTimeParsing

@Suite struct DateTimeParsingTests {
    /// The field sets' values read back: dates, times and both, in 3 lengths, 6 locales, the Gregorian calendar.
    @Test func roundTrips() throws {
        var failures: [String] = []
        var dates: [PlainDate<Gregorian>] = [], times: [PlainTime] = []
        for i in 0..<24 {
            let year = Int32(1951 + i * 4), month = UInt8(1 + i % 12), day = UInt8(1 + i % 28)
            dates.append(try PlainDate(year: .extended(year), month: .new(month), day: day, calendar: Gregorian()))
            times.append(try PlainTime(hour: i, minute: (i * 7) % 60, second: (i * 13) % 60))
        }
        for locale in ["en", "de", "fr", "ja", "ar", "ru"] {
            for length in [FieldSetLength.long, .medium, .short] {
                let dateFormat = try #require(full.dateFormat.dateTimeFormatter(DateFieldSet.yearMonthDay(length), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
                let dateParser = DateTimeParser(dateFormat, twoDigitYearStart: 1950)
                for date in dates {
                    let text = dateFormat.format(date)
                    let parsed: PlainDate<Gregorian>? = dateParser.parse(text, calendar: Gregorian())
                    if parsed != date { failures.append("\(locale) \(length) \(text)") }
                }
                let timeFormat = try #require(full.dateFormat.dateTimeFormatter(TimeFieldSet.time(.second), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
                let timeParser = DateTimeParser(timeFormat, twoDigitYearStart: nil)
                for time in times where timeParser.parse(timeFormat.format(time)) != time {
                    failures.append("\(locale) time \(timeFormat.format(time))")
                }
                let bothFormat = try #require(full.dateFormat.dateTimeFormatter(DateFieldSet.yearMonthDay(length).withTime(.second), calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
                let bothParser = DateTimeParser(bothFormat, twoDigitYearStart: 1950)
                for (date, time) in zip(dates, times) {
                    let value = PlainDateTime(date: date, time: time)
                    let text = bothFormat.format(value)
                    let parsed: PlainDateTime<Gregorian>? = bothParser.parse(text, calendar: Gregorian())
                    if parsed?.date != date || parsed?.time != time { failures.append("\(locale) \(length) both \(text)") }
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.count): \(failures.prefix(12).joined(separator: "\n"))")
        // Another calendar: the same day.
        let hebrew = try #require(full.dateFormat.dateTimeFormatter(DateFieldSet.yearMonthDay(.long), calendarIdentifier: "hebrew", among: allCalendars, inLocaleIdentifier: "en"))
        let date = try PlainDate(year: .extended(2025), month: .new(1), day: 5, calendar: Gregorian())
        let hebrewParsed: PlainDate<Gregorian>? = DateTimeParser(hebrew, twoDigitYearStart: nil).parse(hebrew.format(date), calendar: Gregorian())
        #expect(hebrewParsed == date)
    }
}

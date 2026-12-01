// The Gregorian calendar as ICU4C has it by default: the Julian calendar before 15 October 1582.

import CData
import Core

/// The fields of a point in time, in one calendar and at one offset from UTC.
// Decision 189: package, not public. Only the formatter makes them; an app formats a `PlainDateTime` or a point in time.
package struct DateFields: Sendable {
    /// 0 is the era before the year 1 (BC), 1 is the era from the year 1 (AD).
    package var era: Int
    /// The year of the era: from 1.
    package var year: Int
    /// The year with no era: 0 is 1 BC, -1 is 2 BC.
    package var extendedYear: Int
    /// From 1.
    package var month: Int
    /// The day of the month, from 1.
    package var day: Int
    /// 0 is Sunday.
    package var weekday: Int
    /// From 1.
    package var dayOfYear: Int
    /// The hour, 0 to 23.
    package var hour: Int
    /// The minute, 0 to 59.
    package var minute: Int
    /// The second, 0 to 59.
    package var second: Int
    /// The millisecond, 0 to 999.
    package var millisecond: Int
    /// The offset from UTC of these fields, in seconds.
    package var offset: Int
    /// The year of the Gregorian calendar in which the year of this calendar starts (the pattern letter r).
    package var relatedYear: Int = 0
    /// The name of the month: its item in the names of the months, from 0. nil: the month number less 1.
    /// The Hebrew calendar needs it: its month 7 has another name in a leap year.
    package var monthName: Int?
    /// A leap month of the Chinese calendar: it has the number of the month before it, and the name with the leap pattern of the locale.
    package var isLeapMonth = false
    /// The days of the year of the date, and of the year before it: for the week of the year. 0: not known.
    package var daysInYear: Int = 0
    /// The days of the year before the date's year; 0: not known.
    package var daysInPreviousYear: Int = 0
    /// The week rule of the calendar itself, in place of the rule of the locale: the first day of the week
    /// (0 is Sunday) and the days that the first week of a year must have. nil: the rule of the locale.
    package var weekRule: (firstWeekday: Int, minimalDays: Int)?
}

extension DateFields {
    /// A point in time in whole milliseconds, from seconds. A time with milliseconds is seldom exact as seconds
    /// (16:36:31.567 is 31.566999... seconds), so a time that is less than half a microsecond before a
    /// millisecond is that millisecond. Without this, such a time would show 566 milliseconds.
    package static func milliseconds(_ secondsSince1970: Double) -> Double {
        (secondsSince1970 * 1000 + 0.0005).rounded(.down)
    }
}

enum GregorianCalendar {
    /// 15 October 1582, as days from 1 January 1970.
    static let cutover = -141_427

    static func floorDivide(_ a: Int, _ b: Int) -> (quotient: Int, remainder: Int) {
        let quotient = a >= 0 ? a / b : -((-a + b - 1) / b)
        return (quotient, a - quotient * b)
    }

    /// The year, the month (from 1) and the day of a day number (days from 1 January 1970), in the Gregorian calendar.
    static func gregorianDate(_ days: Int) -> (year: Int, month: Int, day: Int) {
        // The algorithm with eras of 400 years, from 1 March of the year 0.
        let shifted = days + 719_468
        let (era, dayOfEra) = floorDivide(shifted, 146_097)
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthIndex = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * monthIndex + 2) / 5 + 1
        let month = monthIndex < 10 ? monthIndex + 3 : monthIndex - 9
        return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, day)
    }

    /// The same in the Julian calendar.
    static func julianDate(_ days: Int) -> (year: Int, month: Int, day: Int) {
        // Days from 1 March of the year 0 of the Julian calendar.
        let shifted = days + 719_470
        let (cycle, dayOfCycle) = floorDivide(shifted, 1461)
        let yearOfCycle = min(dayOfCycle / 365, 3)
        let dayOfYear = dayOfCycle - 365 * yearOfCycle
        let monthIndex = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * monthIndex + 2) / 5 + 1
        let month = monthIndex < 10 ? monthIndex + 3 : monthIndex - 9
        return (yearOfCycle + cycle * 4 + (month <= 2 ? 1 : 0), month, day)
    }

    /// The days from 1 January 1970 of a date of the Gregorian calendar, for any year. The month is from 1.
    static func daysFromCivil(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let (era, yearOfEra) = floorDivide(y, 400)
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        return era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear - 719_468
    }

    static func isLeap(_ year: Int, julian: Bool) -> Bool {
        year % 4 == 0 && (julian || year % 100 != 0 || year % 400 == 0)
    }

    /// The fields of a point in time: seconds from 1 January 1970 UTC, at an offset from UTC in seconds.
    static func fields(secondsSince1970: Double, offset: Int) -> DateFields {
        let local = DateFields.milliseconds(secondsSince1970) + Double(offset) * 1000
        let dayNumber = (local / 86_400_000).rounded(.down)
        let millisecondsOfDay = Int(local - dayNumber * 86_400_000)
        let days = Int(dayNumber)
        let julian = days < cutover
        let (year, month, day) = julian ? julianDate(days) : gregorianDate(days)
        let before = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][month - 1]
        var dayOfYear = before + day + (month > 2 && isLeap(year, julian: julian) ? 1 : 0)
        // In the year of the change of calendars, 10 days are missing.
        if year == 1582 && !julian { dayOfYear -= 10 }
        // The days of a year, for the week of the year. 1582, the year of the change of calendars, has 355 days,
        // but ICU4C counts 365 for it here, and so does this code. A year before 1582 is Julian.
        func length(_ year: Int) -> Int { isLeap(year, julian: year < 1582) ? 366 : 365 }
        return DateFields(era: year > 0 ? 1 : 0, year: year > 0 ? year : 1 - year, extendedYear: year, month: month, day: day,
                             weekday: floorDivide(days + 4, 7).remainder, dayOfYear: dayOfYear,
                             hour: millisecondsOfDay / 3_600_000, minute: millisecondsOfDay / 60_000 % 60,
                             second: millisecondsOfDay / 1000 % 60, millisecond: millisecondsOfDay % 1000, offset: offset,
                             relatedYear: year, daysInYear: length(year), daysInPreviousYear: length(year - 1))
    }
}

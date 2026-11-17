// The calendars "islamic" and "islamic-rgsa": a month starts when the new moon was seen.
//
// ICU4C finds the start of a month from the age of the moon (i18n/islamcal.cpp), with formulas of its
// own for the place of the sun and of the moon (Astronomer.swift). This file is a port of it.
// In ICU4C the 2 calendars have the same rules.

import CICU4SData
import Foundation
import ICU4S

enum IslamicByMoon {
    static let hijraMillis = -42521587200000.0     // 16 July 622, 00:00
    static let synodicMonth = 29.530588853
    static let dayMillis = 86_400_000.0
    /// The age of the moon at a time (milliseconds from 1970): the angle from the sun to the moon,
    /// in degrees from -180 to 180. It is 0 at the new moon.
    static func moonAge(_ time: Double) -> Double {
        let age = Astronomer(time: time).moonAge() * 180 / Double.pi
        return age > 180 ? age - 360 : age
    }

    /// The day on which a month starts. The month counts from 0 at the start of the calendar, and so does the day.
    static func monthStart(_ month: Int) -> Int {
        // A guess from the average length of a month, then day by day to the new moon.
        var origin = hijraMillis + (Double(month) * synodicMonth).rounded(.down) * dayMillis
        var age = moonAge(origin)
        if age >= 0 {
            repeat { origin -= dayMillis; age = moonAge(origin) } while age >= 0
        } else {
            repeat { origin += dayMillis; age = moonAge(origin) } while age < 0
        }
        return Int(((origin - hijraMillis) / dayMillis).rounded(.down)) + 1
    }

    static func fields(_ seconds: Double, _ offset: Int32) -> icu4s_date_fields {
        // The time of day and the day of the week are the same in every calendar.
        var fields = icu4s_date_fields()
        icu4s_fields_gregorian(seconds, offset, &fields)
        let time = ICUDateFields.milliseconds(seconds)
        let localDay = Int(((time + Double(offset) * 1000) / dayMillis).rounded(.down))
        // The days from the start of the calendar: the Julian day 1948440 is the day 0, and 1 January 1970 is the Julian day 2440588.
        let days = localDay + 2_440_588 - 1_948_440
        var month = Int((Double(days) / synodicMonth).rounded(.down))
        var start = Int((Double(month) * synodicMonth).rounded(.down))
        // Near the end of a month, with the new moon already past: the next month, and then back.
        if days - start >= 25 && moonAge(time) > 0 { month += 1 }
        while true {
            start = monthStart(month)
            if start <= days { break }
            month -= 1
        }
        let year = month >= 0 ? month / 12 + 1 : (month + 1) / 12
        month = (month % 12 + 12) % 12
        let yearStart = monthStart(12 * (year - 1))
        fields.era = 0
        fields.year = Int32(year)
        fields.extendedYear = Int32(year)
        fields.month = Int32(month + 1)
        fields.monthName = -1
        fields.day = Int32(days - start + 1)
        fields.dayOfYear = Int32(days - yearStart + 1)
        fields.daysInYear = Int32(monthStart(12 * year) - yearStart)
        fields.daysInPreviousYear = Int32(yearStart - monthStart(12 * (year - 2)))
        fields.relatedYear = islamicRelatedYear(Int32(year))
        return fields
    }
}

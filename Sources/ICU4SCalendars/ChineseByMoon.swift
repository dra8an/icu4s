// The calendars "chinese" and "dangi": months by the new moon, years by the winter solstice.
//
// A port of ICU4C's code (i18n/chnsecal.cpp, i18n/dangical.cpp), with its place of the sun and of the
// moon (Astronomer.swift). The 2 calendars have the same rules. They differ in the clock of the days:
// the Chinese calendar counts its days at UTC+8, the Korean one at the offsets that Korea had.
//
// ICU4C keeps the winter solstices and the new years that it found. This code keeps nothing.

import CICU4SData
import Foundation
import ICU4S

struct ChineseByMoon {
    /// The offset from UTC of the days of the calendar at a point in time, both in milliseconds.
    let offset: @Sendable (Double) -> Double

    static let chinese = ChineseByMoon(offset: { _ in 8 * 3_600_000.0 })

    /// As ICU4C has it: UTC+8, then 7 hours from 1897, 8 hours from 1898, 9 hours from 1912. A year is
    /// 365 days in these starts ("some days of error is not a problem here"), and a start is at a time of the clock before it.
    static let dangi = ChineseByMoon(offset: { time in
        let hour = 3_600_000.0, year = 365 * 86_400_000.0
        if time >= Double(1912 - 1970) * year - 8 * hour { return 9 * hour }
        if time >= Double(1898 - 1970) * year - 7 * hour { return 8 * hour }
        if time >= Double(1897 - 1970) * year - 8 * hour { return 7 * hour }
        return 8 * hour
    })

    private static let dayMillis = 86_400_000.0
    /// Days after a new moon that are surely in the month after it, and not 2 months after it.
    private static let synodicGap = 25

    private func millis(ofDay days: Double) -> Double {
        let millis = days * ChineseByMoon.dayMillis
        return millis - offset(millis)
    }

    private func day(ofMillis millis: Double) -> Double {
        ((millis + offset(millis)) / ChineseByMoon.dayMillis).rounded(.down)
    }

    /// 1 January 1970 is the day 0. The Gregorian calendar, also before 1582.
    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    private static func yearAndMonth(ofDay days: Int) -> (year: Int, month: Int) {
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let dayOfEra = z - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let index = (5 * dayOfYear + 2) / 153
        let month = index < 10 ? index + 3 : index - 9
        return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month)
    }

    /// The day of the winter solstice of a Gregorian year.
    func winterSolstice(_ year: Int) -> Int {
        var astronomer = Astronomer(time: millis(ofDay: Double(ChineseByMoon.day(year, 12, 1))))
        return Int(day(ofMillis: astronomer.sunTime(Double.pi * 3 / 2, next: true)))
    }

    /// The day of the new moon after a day, or before it.
    func newMoon(near days: Int, after: Bool) -> Int {
        var astronomer = Astronomer(time: millis(ofDay: Double(days)))
        return Int(day(ofMillis: astronomer.moonTime(0, next: after)))
    }

    static func monthsBetween(_ day1: Int, _ day2: Int) -> Int {
        let months = Double(day2 - day1) / Astronomer.synodicMonth
        return Int(months + (months >= 0 ? 0.5 : -0.5))
    }

    /// The major solar term of a day, 1 to 12: the 12th of the year that the sun is in.
    func majorSolarTerm(_ days: Int) -> Int {
        let astronomer = Astronomer(time: millis(ofDay: Double(days)))
        let term = (Int(6 * astronomer.sunLongitude() / Double.pi) + 2) % 12
        return term < 1 ? term + 12 : term
    }

    /// A month in which the sun does not enter a new 12th of the year: it can be a leap month.
    func hasNoMajorSolarTerm(_ newMoon: Int) -> Bool {
        majorSolarTerm(newMoon) == majorSolarTerm(self.newMoon(near: newMoon + ChineseByMoon.synodicGap, after: true))
    }

    func isLeapMonthBetween(_ newMoon1: Int, _ newMoon2: Int) -> Bool {
        var moon = newMoon2
        while moon >= newMoon1 {
            if hasNoMajorSolarTerm(moon) { return true }
            moon = newMoon(near: moon - ChineseByMoon.synodicGap, after: false)
        }
        return false
    }

    /// The day of the new year that is in a Gregorian year.
    func newYear(_ year: Int) -> Int {
        let solsticeBefore = winterSolstice(year - 1)
        let solsticeAfter = winterSolstice(year)
        let newMoon1 = newMoon(near: solsticeBefore + 1, after: true)
        let newMoon2 = newMoon(near: newMoon1 + ChineseByMoon.synodicGap, after: true)
        let newMoon11 = newMoon(near: solsticeAfter + 1, after: false)
        if ChineseByMoon.monthsBetween(newMoon1, newMoon11) == 12 && (hasNoMajorSolarTerm(newMoon1) || hasNoMajorSolarTerm(newMoon2)) {
            return newMoon(near: newMoon2 + ChineseByMoon.synodicGap, after: true)
        }
        return newMoon2
    }

    func fields(_ seconds: Double, _ zoneOffset: Int32) -> icu4s_date_fields {
        // The time of day and the day of the week are the same in every calendar.
        var fields = icu4s_date_fields()
        icu4s_fields_gregorian(seconds, zoneOffset, &fields)
        let time = ICUDateFields.milliseconds(seconds)
        let days = Int(((time + Double(zoneOffset) * 1000) / ChineseByMoon.dayMillis).rounded(.down))
        let (gregorianYear, gregorianMonth) = ChineseByMoon.yearAndMonth(ofDay: days)

        // computeMonthInfo of ICU4C.
        var solsticeBefore: Int
        var solsticeAfter = winterSolstice(gregorianYear)
        if days < solsticeAfter {
            solsticeBefore = winterSolstice(gregorianYear - 1)
        } else {
            solsticeBefore = solsticeAfter
            solsticeAfter = winterSolstice(gregorianYear + 1)
        }
        let firstMoon = newMoon(near: solsticeBefore + 1, after: true)
        let lastMoon = newMoon(near: solsticeAfter + 1, after: false)
        let thisMoon = newMoon(near: days + 1, after: false)
        let hasLeapMonth = ChineseByMoon.monthsBetween(firstMoon, lastMoon) == 12
        var month = ChineseByMoon.monthsBetween(firstMoon, thisMoon)
        var yearStart = newYear(gregorianYear)
        var yearOfStart = gregorianYear
        if days < yearStart {
            yearOfStart -= 1
            yearStart = newYear(yearOfStart)
        }
        if hasLeapMonth && isLeapMonthBetween(firstMoon, thisMoon) { month -= 1 }
        if month < 1 { month += 12 }
        let isLeapMonth = hasLeapMonth && hasNoMajorSolarTerm(thisMoon)
            && !isLeapMonthBetween(firstMoon, newMoon(near: thisMoon - ChineseByMoon.synodicGap, after: false))

        // handleComputeFields of ICU4C. The year is the Gregorian year in which the year of the calendar
        // starts. The era is the cycle of 60 years, and the year of the era is the year of the cycle.
        var year = gregorianYear - 1
        var cycleYear = gregorianYear + 2636
        if month < 11 || gregorianMonth >= 7 {
            year += 1
            cycleYear += 1
        }
        let cycle = (cycleYear - 1 >= 0 ? cycleYear - 1 : cycleYear - 60) / 60
        let yearOfCycle = cycleYear - 1 - cycle * 60
        fields.era = Int32(cycle + 1)
        fields.year = Int32(yearOfCycle + 1)
        fields.extendedYear = Int32(year)
        fields.relatedYear = Int32(year)
        fields.month = Int32(month)
        fields.monthName = -1
        fields.leapMonth = isLeapMonth ? 1 : 0
        fields.day = Int32(days - thisMoon + 1)
        fields.dayOfYear = Int32(days - yearStart + 1)
        fields.daysInYear = Int32(newYear(yearOfStart + 1) - yearStart)
        fields.daysInPreviousYear = Int32(yearStart - newYear(yearOfStart - 1))
        return fields
    }
}

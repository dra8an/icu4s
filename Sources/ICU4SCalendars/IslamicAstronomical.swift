// The calendars "islamic" and "islamic-rgsa": a month starts when the new moon was seen.
//
// ICU4C finds the start of a month from the age of the moon, with formulas of its own for the place
// of the sun and of the moon (i18n/islamcal.cpp, i18n/astro.cpp). This file is a port of them, with the
// same constants and the same order of the operations, because a date must be the same as in ICU4C:
// another way to compute the moon gives another day for some months. In ICU4C the 2 calendars have
// the same rules.

import CICU4SData
import Foundation
import ICU4S

enum IslamicByMoon {
    static let hijraMillis = -42521587200000.0     // 16 July 622, 00:00
    static let synodicMonth = 29.530588853
    static let dayMillis = 86_400_000.0
    private static let julianEpochMillis = -210866760000000.0
    private static let epochJulianDay = 2447891.5
    private static let tropicalYear = 365.242191
    private static let sunLongitudeAtEpoch = 279.403303 * Double.pi / 180
    private static let sunPerigee = 282.768422 * Double.pi / 180
    private static let sunEccentricity = 0.016713
    private static let moonLongitudeAtEpoch = 318.351648 * Double.pi / 180
    private static let moonPerigee = 36.340410 * Double.pi / 180
    private static let moonNode = 318.510107 * Double.pi / 180
    private static let moonInclination = 5.145366 * Double.pi / 180

    private static func normalized(_ angle: Double) -> Double {
        angle - Double.pi * 2.0 * (angle / (Double.pi * 2.0)).rounded(.down)
    }

    private static func trueAnomaly(_ meanAnomaly: Double, _ eccentricity: Double) -> Double {
        var delta = 0.0
        var e = meanAnomaly
        repeat {
            delta = e - eccentricity * sin(e) - meanAnomaly
            e = e - delta / (1 - eccentricity * cos(e))
        } while abs(delta) > 1e-5
        return 2.0 * atan(tan(e / 2) * sqrt((1 + eccentricity) / (1 - eccentricity)))
    }

    /// The age of the moon at a time (milliseconds from 1970): the angle from the sun to the moon,
    /// in degrees from -180 to 180. It is 0 at the new moon.
    static func moonAge(_ time: Double) -> Double {
        let day = (time - julianEpochMillis) / dayMillis - epochJulianDay
        // The sun.
        let epochAngle = normalized(Double.pi * 2.0 / tropicalYear * day)
        let meanAnomalySun = normalized(epochAngle + sunLongitudeAtEpoch - sunPerigee)
        let sunLongitude = normalized(trueAnomaly(meanAnomalySun, sunEccentricity) + sunPerigee)
        // The moon.
        let meanLongitude = normalized(13.1763966 * Double.pi / 180 * day + moonLongitudeAtEpoch)
        var meanAnomalyMoon = normalized(meanLongitude - 0.1114041 * Double.pi / 180 * day - moonPerigee)
        let evection = 1.2739 * Double.pi / 180 * sin(2 * (meanLongitude - sunLongitude) - meanAnomalyMoon)
        let annual = 0.1858 * Double.pi / 180 * sin(meanAnomalySun)
        let a3 = 0.3700 * Double.pi / 180 * sin(meanAnomalySun)
        meanAnomalyMoon += evection - annual - a3
        let center = 6.2886 * Double.pi / 180 * sin(meanAnomalyMoon)
        let a4 = 0.2140 * Double.pi / 180 * sin(2 * meanAnomalyMoon)
        var moonLongitude = meanLongitude + evection + center - annual + a4
        let variation = 0.6583 * Double.pi / 180 * sin(2 * (moonLongitude - sunLongitude))
        moonLongitude += variation
        var nodeLongitude = normalized(moonNode - 0.0529539 * Double.pi / 180 * day)
        nodeLongitude -= 0.16 * Double.pi / 180 * sin(meanAnomalySun)
        let y = sin(moonLongitude - nodeLongitude)
        let x = cos(moonLongitude - nodeLongitude)
        let moonEclipticLongitude = atan2(y * cos(moonInclination), x) + nodeLongitude
        let age = normalized(moonEclipticLongitude - sunLongitude) * 180 / Double.pi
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
        let time = (seconds * 1000).rounded(.down)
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

// The place of the sun and of the moon at a point in time, as ICU4C computes it (i18n/astro.cpp, the
// class CalendarAstronomer). The calendars that follow the moon need it: "islamic", "chinese", "dangi".
// This is a port with the same constants and the same order of the operations, because a date must be
// the same as in ICU4C: another way to compute the moon gives another day for some months.

// The C library, for the functions of mathematics (sin, cos, pow, ...): not Foundation (the library has no Foundation).
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(CRT)
import CRT
#endif

struct Astronomer {
    /// Milliseconds from 1970.
    var time: Double

    static let synodicMonth = 29.530588853
    static let tropicalYear = 365.242191
    static let dayMillis = 86_400_000.0
    private static let julianEpochMillis = -210866760000000.0
    private static let epochJulianDay = 2447891.5
    private static let sunLongitudeAtEpoch = 279.403303 * Double.pi / 180
    private static let sunPerigee = 282.768422 * Double.pi / 180
    private static let sunEccentricity = 0.016713
    private static let moonLongitudeAtEpoch = 318.351648 * Double.pi / 180
    private static let moonPerigee = 36.340410 * Double.pi / 180
    private static let moonNode = 318.510107 * Double.pi / 180
    private static let moonInclination = 5.145366 * Double.pi / 180
    private static let twoPi = Double.pi * 2.0

    /// An angle in the range from 0 to 2 pi.
    private static func normalized(_ angle: Double) -> Double {
        angle - twoPi * (angle / twoPi).rounded(.down)
    }

    /// An angle in the range from -pi to pi.
    private static func aroundZero(_ angle: Double) -> Double {
        normalized(angle + Double.pi) - Double.pi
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

    /// Days from the epoch of the formulas.
    private var day: Double { (time - Astronomer.julianEpochMillis) / Astronomer.dayMillis - Astronomer.epochJulianDay }

    private func sun() -> (longitude: Double, meanAnomaly: Double) {
        let epochAngle = Astronomer.normalized(Astronomer.twoPi / Astronomer.tropicalYear * day)
        let meanAnomaly = Astronomer.normalized(epochAngle + Astronomer.sunLongitudeAtEpoch - Astronomer.sunPerigee)
        return (Astronomer.normalized(Astronomer.trueAnomaly(meanAnomaly, Astronomer.sunEccentricity) + Astronomer.sunPerigee), meanAnomaly)
    }

    /// The longitude of the sun on the ecliptic, in radians from 0 to 2 pi.
    func sunLongitude() -> Double { sun().longitude }

    /// The age of the moon: the angle from the sun to the moon, in radians from 0 to 2 pi. It is 0 at the new moon.
    func moonAge() -> Double {
        let day = self.day
        let (sunLongitude, meanAnomalySun) = sun()
        let meanLongitude = Astronomer.normalized(13.1763966 * Double.pi / 180 * day + Astronomer.moonLongitudeAtEpoch)
        var meanAnomalyMoon = Astronomer.normalized(meanLongitude - 0.1114041 * Double.pi / 180 * day - Astronomer.moonPerigee)
        let evection = 1.2739 * Double.pi / 180 * sin(2 * (meanLongitude - sunLongitude) - meanAnomalyMoon)
        let annual = 0.1858 * Double.pi / 180 * sin(meanAnomalySun)
        let a3 = 0.3700 * Double.pi / 180 * sin(meanAnomalySun)
        meanAnomalyMoon += evection - annual - a3
        let center = 6.2886 * Double.pi / 180 * sin(meanAnomalyMoon)
        let a4 = 0.2140 * Double.pi / 180 * sin(2 * meanAnomalyMoon)
        var moonLongitude = meanLongitude + evection + center - annual + a4
        let variation = 0.6583 * Double.pi / 180 * sin(2 * (moonLongitude - sunLongitude))
        moonLongitude += variation
        var nodeLongitude = Astronomer.normalized(Astronomer.moonNode - 0.0529539 * Double.pi / 180 * day)
        nodeLongitude -= 0.16 * Double.pi / 180 * sin(meanAnomalySun)
        let y = sin(moonLongitude - nodeLongitude)
        let x = cos(moonLongitude - nodeLongitude)
        let moonEclipticLongitude = atan2(y * cos(Astronomer.moonInclination), x) + nodeLongitude
        return Astronomer.normalized(moonEclipticLongitude - sunLongitude)
    }

    /// timeOfAngle of ICU4C: the time, after or before this one, at which an angle has a value.
    /// `period`: the days in which the angle goes around once. The result is exact to a minute.
    private mutating func timeOfAngle(_ angleOf: (Astronomer) -> Double, _ desired: Double, period: Double, next: Bool) -> Double {
        var lastAngle = angleOf(self)
        let deltaAngle = Astronomer.normalized(desired - lastAngle)
        var deltaT = (deltaAngle + (next ? 0.0 : -Astronomer.twoPi)) * (period * Astronomer.dayMillis) / Astronomer.twoPi
        var lastDeltaT = deltaT
        let startTime = time
        time += deltaT.rounded(.up)
        repeat {
            let angle = angleOf(self)
            // Milliseconds for each radian at this point, and the correction from how far off the angle is.
            let factor = abs(deltaT / Astronomer.aroundZero(angle - lastAngle))
            deltaT = Astronomer.aroundZero(desired - angle) * factor
            // The search can run away, for a new moon on the day of the new moon. Then ICU4C starts again
            // an eighth of the period away.
            if abs(deltaT) > abs(lastDeltaT) {
                let delta = (period * Astronomer.dayMillis / 8.0).rounded(.up)
                time = startTime + (next ? delta : -delta)
                return timeOfAngle(angleOf, desired, period: period, next: next)
            }
            lastDeltaT = deltaT
            lastAngle = angle
            time += deltaT.rounded(.up)
        } while abs(deltaT) > 60_000
        return time
    }

    /// The next time, or the last time, at which the sun has a longitude. The winter solstice is 3/2 pi.
    mutating func sunTime(_ longitude: Double, next: Bool) -> Double {
        timeOfAngle({ $0.sunLongitude() }, longitude, period: Astronomer.tropicalYear, next: next)
    }

    /// The next time, or the last time, at which the moon has an age. The new moon is 0.
    mutating func moonTime(_ age: Double, next: Bool) -> Double {
        timeOfAngle({ $0.moonAge() }, age, period: Astronomer.synodicMonth, next: next)
    }
}

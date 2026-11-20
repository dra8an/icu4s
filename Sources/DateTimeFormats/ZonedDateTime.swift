// A point in time in a time zone, with its date and time in a calendar (decision 108): ECMAScript Temporal's
// ZonedDateTime. A value: the instant, the zone, and what they give in the calendar.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import CalendarCore
import ICU4S

/// An instant in a time zone, with the date and time that it is there.
public struct ZonedDateTime<C: CalendarProtocol>: Sendable {
    /// The seconds since 1970-01-01 00:00 UTC.
    public let secondsSince1970: Double
    public let zone: ICUTimeZone
    /// The offset from UTC at the instant, in seconds (with daylight saving time).
    public let offsetSeconds: Int
    /// The date and the time of day in the zone.
    public let dateTime: PlainDateTime<C>

    /// The instant `secondsSince1970` in a zone.
    public init(secondsSince1970: Double, zone: ICUTimeZone, calendar: C) {
        self.secondsSince1970 = secondsSince1970
        self.zone = zone
        offsetSeconds = zone.totalOffset(atSecondsSince1970: secondsSince1970)
        dateTime = ZonedDateTime.local(secondsSince1970 + Double(offsetSeconds), calendar: calendar)
    }

    /// A Foundation date in a zone.
    public init(_ date: Date, zone: ICUTimeZone, calendar: C) {
        self.init(secondsSince1970: date.timeIntervalSince1970, zone: zone, calendar: calendar)
    }

    /// A date and time in a zone, as Temporal's "compatible" disambiguation: a time that the zone has twice (when the
    /// clocks go back) is the earlier one; a time that it skips (when they go forward) is moved forward by the gap.
    public init(_ dateTime: PlainDateTime<C>, zone: ICUTimeZone) {
        let local = Double((dateTime.date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(dateTime.time.secondOfDay))
            + Double(dateTime.time.nanosecond) / 1e9
        // The offsets a day before and a day after: each gives an instant, which is right when the zone has that
        // offset at it.
        let before = zone.totalOffset(atSecondsSince1970: local - 86_400), after = zone.totalOffset(atSecondsSince1970: local + 86_400)
        let candidates = Set([before, after]).map { local - Double($0) }.filter { zone.totalOffset(atSecondsSince1970: $0) == Int(local - $0) }.sorted()
        let instant = candidates.first ?? local - Double(before)
        self.init(secondsSince1970: instant, zone: zone, calendar: dateTime.date.calendar)
    }

    /// The date and time of a number of seconds since 1970-01-01 00:00 in local time.
    static func local(_ seconds: Double, calendar: C) -> PlainDateTime<C> {
        let whole = seconds.rounded(.down)
        let days = Int64((whole / 86_400).rounded(.down))
        let secondOfDay = Int(whole - Double(days) * 86_400)
        let nanosecond = min(Int(((seconds - whole) * 1e9).rounded()), 999_999_999)
        let date = PlainDate.fromRataDie(RataDie(RataDie.unixEpoch.dayNumber + days), calendar: calendar)
        return PlainDateTime(date: date, time: PlainTime(secondOfDay: secondOfDay, nanosecond: nanosecond))
    }
}

// A point in time in a time zone, with its date and time in a calendar (decision 108): ECMAScript Temporal's
// ZonedDateTime. A value: the instant, the zone, and what they give in the calendar.
//
// The zone is given by its identifier ("Europe/Berlin", known at run time or not) or as a value that the code names
// (`.europe_berlin`). A zone whose rules the app's data does not have still works (decision 112): its offset is the
// operating system's, and a formatter writes the zone as that offset ("GMT+05:30"); `isComplete` is then false.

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
    /// The identifier of the zone, as it was given ("Europe/Berlin").
    public let zoneIdentifier: String
    /// The zone in the app's data; nil when the data does not have it.
    public let zone: ICUTimeZone?
    /// The offset from UTC at the instant, in seconds (with daylight saving time).
    public let offsetSeconds: Int
    /// The date and the time of day in the zone.
    public let dateTime: PlainDateTime<C>

    /// Whether the app's data has the zone (else its offset is the operating system's, and it is written as an offset).
    public var isComplete: Bool { zone != nil }

    // MARK: - From an instant

    /// The instant `secondsSince1970` in a zone of the data.
    public init(secondsSince1970: Double, zone: ICUTimeZone, calendar: C) {
        self.init(secondsSince1970: secondsSince1970, zoneIdentifier: zone.identifier, zone: zone, calendar: calendar)
    }

    @usableFromInline
    package init(secondsSince1970: Double, zoneIdentifier: String, zone: ICUTimeZone?, calendar: C) {
        self.secondsSince1970 = secondsSince1970
        self.zoneIdentifier = zoneIdentifier
        self.zone = zone
        offsetSeconds = ZonedDateTime.offset(at: secondsSince1970, zone: zone, identifier: zoneIdentifier)
        dateTime = ZonedDateTime.local(secondsSince1970 + Double(offsetSeconds), calendar: calendar)
    }

    /// The instant in a zone by its identifier, known at run time or not.
    @_alwaysEmitIntoClient
    public init(secondsSince1970: Double, zone: String, calendar: C) {
        self.init(secondsSince1970: secondsSince1970, zoneIdentifier: zone, zone: TimeZones.table.zone(identifier: zone), calendar: calendar)
    }

    /// The instant in a zone that the code names (`.europe_berlin`).
    @_alwaysEmitIntoClient
    public init(secondsSince1970: Double, zone: TimeZoneIdentifier, calendar: C) {
        self.init(secondsSince1970: secondsSince1970, zone: TimeZones.table.zone(zone), calendar: calendar)
    }

    /// A Foundation date in a zone by its identifier.
    @_alwaysEmitIntoClient
    public init(_ date: Date, zone: String, calendar: C) {
        self.init(secondsSince1970: date.timeIntervalSince1970, zone: zone, calendar: calendar)
    }

    /// A Foundation date in a zone of the data.
    public init(_ date: Date, zone: ICUTimeZone, calendar: C) {
        self.init(secondsSince1970: date.timeIntervalSince1970, zone: zone, calendar: calendar)
    }

    // MARK: - From a date and time

    /// A date and time in a zone, as Temporal's "compatible" disambiguation: a time that the zone has twice (when the
    /// clocks go back) is the earlier one; a time that it skips (when they go forward) is moved forward by the gap.
    public init(_ dateTime: PlainDateTime<C>, zone: ICUTimeZone) {
        self.init(dateTime, zoneIdentifier: zone.identifier, zone: zone)
    }

    /// A date and time in a zone by its identifier.
    @_alwaysEmitIntoClient
    public init(_ dateTime: PlainDateTime<C>, zone: String) {
        self.init(dateTime, zoneIdentifier: zone, zone: TimeZones.table.zone(identifier: zone))
    }

    @usableFromInline
    package init(_ dateTime: PlainDateTime<C>, zoneIdentifier: String, zone: ICUTimeZone?) {
        let local = Double((dateTime.date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(dateTime.time.secondOfDay))
            + Double(dateTime.time.nanosecond) / 1e9
        func offset(_ seconds: Double) -> Int { ZonedDateTime.offset(at: seconds, zone: zone, identifier: zoneIdentifier) }
        // The offsets a day before and a day after: each gives an instant, which is right when the zone has that
        // offset at it.
        let before = offset(local - 86_400), after = offset(local + 86_400)
        let candidates = Set([before, after]).map { local - Double($0) }.filter { offset($0) == Int(local - $0) }.sorted()
        let instant = candidates.first ?? local - Double(before)
        self.init(secondsSince1970: instant, zoneIdentifier: zoneIdentifier, zone: zone, calendar: dateTime.date.calendar)
    }

    // MARK: -

    /// The offset of the zone at an instant: from the data, else from the operating system, else 0 (UTC).
    static func offset(at seconds: Double, zone: ICUTimeZone?, identifier: String) -> Int {
        if let zone { return zone.totalOffset(atSecondsSince1970: seconds) }
        return TimeZone(identifier: identifier)?.secondsFromGMT(for: Date(timeIntervalSince1970: seconds)) ?? 0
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

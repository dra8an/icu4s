// A point in time in a time zone, with its date and time in a calendar (decision 108): ECMAScript Temporal's
// ZonedDateTime. A value: the instant, the zone, and what they give in the calendar.
//
// The zone is given by its identifier ("Europe/Berlin", known at run time or not) or as a value that the code names
// (`.europe_berlin`). The library has no Foundation and no other source of zone rules than its data (decision 114). When
// the app takes zones at run time, the data tool ships the rules of every zone, those of other regions than the app's from
// 2020 on (decision 115); an identifier that is no zone at all is taken as UTC, as ICU4C's Etc/Unknown. `zone` is nil
// then; for an instant before the rules that the data has, `zone.hasRules(atSecondsSince1970:)` is false.

import CalendarCore
import Core
import DatePatterns

/// An instant in a time zone, with the date and time that it is there.
public struct ZonedDateTime<C: CalendarProtocol>: Sendable {
    /// The seconds since 1970-01-01 00:00 UTC.
    public let secondsSince1970: Double
    /// The identifier of the zone, as it was given ("Europe/Berlin").
    public let zoneIdentifier: String
    /// The zone in the app's data; nil when the data does not have it (then the offset is 0).
    public let zone: TimeZoneRules?
    /// The offset from UTC at the instant, in seconds (with daylight saving time).
    public let offsetSeconds: Int
    /// The date and the time of day in the zone.
    public let dateTime: PlainDateTime<C>

    // Decision 115.
    /// Whether the app's data has the zone's rules at the instant: false for a zone that the data does not have (the
    /// offset is then 0, UTC), and for an instant before the recent rules of a zone that the data has only from a year on.
    package var isComplete: Bool { zone?.hasRules(atSecondsSince1970: secondsSince1970) ?? false }

    // MARK: - From an instant

    /// The instant `secondsSince1970` in a zone of the data.
    public init(secondsSince1970: Double, zone: TimeZoneRules, calendar: C) {
        self.init(secondsSince1970: secondsSince1970, zoneIdentifier: zone.identifier, zone: zone, calendar: calendar)
    }

    @usableFromInline
    package init(secondsSince1970: Double, zoneIdentifier: String, zone: TimeZoneRules?, calendar: C) {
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

    // MARK: - From a date and time

    /// A date and time in a zone, as Temporal's "compatible" disambiguation: a time that the zone has twice (when the
    /// clocks go back) is the earlier one; a time that it skips (when they go forward) is moved forward by the gap.
    public init(_ dateTime: PlainDateTime<C>, zone: TimeZoneRules) {
        self.init(dateTime, zoneIdentifier: zone.identifier, zone: zone)
    }

    /// A date and time in a zone by its identifier.
    @_alwaysEmitIntoClient
    public init(_ dateTime: PlainDateTime<C>, zone: String) {
        self.init(dateTime, zoneIdentifier: zone, zone: TimeZones.table.zone(identifier: zone))
    }

    @usableFromInline
    package init(_ dateTime: PlainDateTime<C>, zoneIdentifier: String, zone: TimeZoneRules?) {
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

    /// The offset of the zone at an instant: from the data, else 0 (UTC).
    static func offset(at seconds: Double, zone: TimeZoneRules?, identifier: String) -> Int {
        zone?.totalOffset(atSecondsSince1970: seconds) ?? 0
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

// A ZonedDateTime from its machine form, RFC 9557 ("2025-01-05T10:07:03+01:00[Europe/Berlin]"): Temporal's
// `ZonedDateTime.from` with its default `offset: "reject"` (overnight T20, decision 227). A module of its own, so that an
// app that reads only plain dates does not carry DateTimeFormats.

import CalendarCore
import CData
import DatePatterns
import DateParsing
import DateTimeFormats

extension ZonedDateTime {
    /// The instant of a text in RFC 9557, with a time zone of the app's data by its name in brackets
    /// ("2025-01-05T10:07:03+01:00[Europe/Berlin]", "2025-01-05T09:07:03Z[Europe/Berlin]", "2025-01-05T10:07[Europe/Berlin]
    /// [u-ca=hebrew]"), in `calendar`. With an offset, the instant is the one of the local time at that offset, which the
    /// zone must have then (else nil: Temporal's "reject"); with "Z", the instant is the time in UTC; without either, the
    /// local time in the zone (a time that the zone skips is moved forward by the gap, a time that it has twice is the
    /// earlier one, as `init(_:zone:)`). Nil if the text is not in the form, has no time or no zone name (an offset in
    /// brackets, "[+01:00]", is no zone of the data), has an offset beyond ±18 hours, or names another calendar.
    @_alwaysEmitIntoClient
    public init?(rfc9557 text: String, calendar: C) {
        guard let read = ISOText(text, time: false), let name = read.zoneName else { return nil }
        self.init(read: read, zoneIdentifier: name, zone: TimeZones.table.zone(identifier: name), calendar: calendar)
    }

    /// The value of a text that was read, with its zone.
    @usableFromInline
    package init?(read: ISOText, zoneIdentifier: String, zone: TimeZoneRules?, calendar: C) {
        guard read.zoneName != nil, let date = read.date(calendar: calendar), let time = read.time else { return nil }
        let dateTime = PlainDateTime(date: date, time: time)
        let local = Double((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(time.secondOfDay))
            + Double(time.nanosecond) / 1e9
        if read.isUTC {
            self.init(secondsSince1970: local, zoneIdentifier: zoneIdentifier, zone: zone, calendar: calendar)
        } else if let offset = read.offsetSeconds {
            guard abs(offset) <= 18 * 3600 else { return nil }
            self.init(secondsSince1970: local - Double(offset), zoneIdentifier: zoneIdentifier, zone: zone, calendar: calendar)
            guard offsetSeconds == Int(offset) else { return nil }
        } else {
            self.init(dateTime, zoneIdentifier: zoneIdentifier, zone: zone)
        }
    }
}

// Ranges of dates and times with a field set (decision 108; ICU4X's DateRangeFormatter): "Jan 10 – 20, 2025",
// "10:00 – 11:30 AM". The skeleton of the field set is the one of DateTimeFormatter (ICU4X's rules, from the date pattern
// of the locale); the range is ICU4C's DateIntervalFormat for that skeleton (DateIntervalSkeletonFormatter, the lower layer).
// As ICU4X, the year style chooses the pattern by the first date of the range; `.minuteOptional` hides the minutes when
// both ends have none.

import CalendarCore
import DateTimeFormats
import Core
import DatePatterns

/// Formats a range of 2 dates or times with the fields of a field set, in a locale and a calendar.
public struct DateRangeFormatter<FS: FieldSet>: Sendable {
    /// The fields that the formatter shows.
    public let fieldSet: FS
    let variants: [Key: DateIntervalSkeletonFormatter]

    struct Key: Hashable {
        var year: Int
        var minuteHidden: Bool
    }

    init?(fieldSet: FS, make: (FieldSetRequest) -> DateIntervalSkeletonFormatter?) {
        self.fieldSet = fieldSet
        var variants: [Key: DateIntervalSkeletonFormatter] = [:]
        for variant in fieldSet.spec.variants {
            guard let formatter = make(variant.request) else { return nil }
            variants[Key(year: variant.year, minuteHidden: variant.minuteHidden)] = formatter
        }
        self.variants = variants
    }

    /// The text of a range of local times (seconds since 1970-01-01 00:00 with no offset), or of 2 instants in a zone.
    func text(_ from: Double, _ to: Double, minutes: (UInt8, UInt8), zone: TimeZoneRules?, offset: Int = 0) -> String {
        let spec = fieldSet.spec
        let base = variants[Key(year: 0, minuteHidden: false)]!
        var key = Key(year: 0, minuteHidden: false)
        if spec.request.year {
            let fields = zone.map { base.base.fields(secondsSince1970: from, in: $0).0 } ?? base.base.fields(secondsSince1970: from, offsetFromUTC: offset)
            key.year = DateTimeFormatter<FS>.yearVariant(spec.yearStyle, DateTimeFormatter<FS>.ambiguity(calendar: base.base.calendar, fields))
        }
        if spec.precision == .minuteOptional && minutes == (0, 0) {
            if variants[Key(year: 0, minuteHidden: true)]!.base.hasTwelveHourField { key.minuteHidden = true }
        }
        let formatter = variants[key]!
        if let zone { return formatter.format(fromSecondsSince1970: from, toSecondsSince1970: to, in: zone) }
        return formatter.format(fromSecondsSince1970: from, toSecondsSince1970: to, offsetFromUTC: offset)
    }

    static func seconds<C>(_ value: PlainDateTime<C>) -> Double {
        Double((value.date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(value.time.secondOfDay)) + Double(value.time.nanosecond) / 1e9
    }
}

extension DateRangeFormatter where FS: FormatsPlainDate {
    /// A range of 2 dates.
    public func format<C>(_ from: PlainDate<C>, _ to: PlainDate<C>) -> String {
        func seconds(_ date: PlainDate<C>) -> Double { Double((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400) }
        return text(seconds(from), seconds(to), minutes: (0, 0), zone: nil)
    }
}

extension DateRangeFormatter where FS: FormatsPlainTime {
    /// A range of 2 times of day.
    public func format(_ from: PlainTime, _ to: PlainTime) -> String {
        func seconds(_ time: PlainTime) -> Double { Double(time.secondOfDay) + Double(time.nanosecond) / 1e9 }
        return text(seconds(from), seconds(to), minutes: (from.minute, to.minute), zone: nil)
    }
}

extension DateRangeFormatter where FS: FormatsPlainDateTime {
    /// A range of 2 dates and times.
    public func format<C>(_ from: PlainDateTime<C>, _ to: PlainDateTime<C>) -> String {
        text(DateRangeFormatter.seconds(from), DateRangeFormatter.seconds(to), minutes: (from.time.minute, to.time.minute), zone: nil)
    }
}

extension DateRangeFormatter {
    /// A range of 2 instants, in the zone of the first. A zone that the data does not have is written as its offset.
    public func format<C>(_ from: ZonedDateTime<C>, _ to: ZonedDateTime<C>) -> String {
        text(from.secondsSince1970, to.secondsSince1970, minutes: (from.dateTime.time.minute, to.dateTime.time.minute), zone: from.zone,
             offset: from.offsetSeconds)
    }

    // One form of each initializer (decision 112; see Numbers/FormatterInitializers.swift).
    /// A formatter of ranges in a locale that is known only at run time (an identifier such as "de-AT"), in a calendar that the code names (the Gregorian calendar by default).
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: String) {
        self = DateIntervalFormat.tables.dateRangeFormatter(fieldSet, calendar: calendar, inLocaleIdentifier: locale)
    }

    /// A formatter of ranges in a locale and a calendar that the code names: the data tool gives the app their data.
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: LocaleIdentifier) {
        self = DateIntervalFormat.tables.dateRangeFormatter(fieldSet, calendar: calendar, in: locale)
    }

    /// A formatter of ranges with a calendar known only at run time (`calendarIdentifier`), one of `calendars` that the
    /// code names, in a locale that is known only at run time; nil when the identifier is none of them.
    @_alwaysEmitIntoClient
    public init?(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String) {
        guard let made = DateIntervalFormat.tables.dateRangeFormatter(fieldSet, calendarIdentifier: calendarIdentifier, among: calendars,
                                                                      inLocaleIdentifier: locale) else { return nil }
        self = made
    }

}

extension DateIntervalFormat {
    /// A formatter of ranges with a field set, a calendar and a locale that the code names.
    @usableFromInline
    package func dateRangeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, in locale: LocaleIdentifier) -> DateRangeFormatter<FS> {
        rangeFormatter(fieldSet, calendar, String(cString: locale.identifier))
    }

    /// A formatter of ranges with a calendar that the code names, in a locale known only at run time.
    @usableFromInline
    package func dateRangeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> DateRangeFormatter<FS> {
        rangeFormatter(fieldSet, calendar, identifier)
    }

    /// A formatter of ranges with a calendar known only at run time, one of the calendars that the code names; nil when
    /// the identifier is none of them.
    @usableFromInline
    package func dateRangeFormatter<FS: FieldSet>(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier],
                                                 inLocaleIdentifier identifier: String) -> DateRangeFormatter<FS>? {
        dateFormat.chosen(calendarIdentifier, calendars).map { rangeFormatter(fieldSet, $0, identifier) }
    }

    func rangeFormatter<FS: FieldSet>(_ fieldSet: FS, _ calendar: CalendarIdentifier, _ locale: String) -> DateRangeFormatter<FS> {
        let format = dateFormat
        let made = DateRangeFormatter(fieldSet: fieldSet) { request in
            format.skeleton(fieldSet: request, calendar: calendar, locale: locale).flatMap {
                DateIntervalSkeletonFormatter(format: format, intervals: intervals, skeleton: $0, capitalization: .none, calendar: calendar, locale: locale)
            }
        }
        guard let made else { preconditionFailure("date formatting has no data or no code for the calendar \(String(cString: calendar.identifier))") }
        return made
    }
}

// The formatter of a field set (decision 108), as ICU4X's DateTimeFormatter: the locale chooses the pattern for the
// fields; at the time of formatting, the year style and the time precision choose among the patterns of the set (a
// two-digit year or the full year, with the era where the year needs it; the minutes only when they are not 0).
//
// It is built on ICUDateFormatter, which stays public as the lower layer: each pattern is the one that ICU4C's
// DateTimePatternGenerator gives for the skeleton of the field set (FieldSetSkeleton.swift in the core). The checks
// against ICU4C are in Scripts/verify-icu4c.sh dates.

import CalendarCore
import ICU4S

/// Formats dates and times with the fields of a field set, in a locale and a calendar.
///
/// ```swift
/// let formatter = DateFormat.tables.dateTimeFormatter(.ymd(.long), calendar: .gregorian, in: .de)
/// formatter.format(try PlainDate(year: .extended(2025), month: .new(1), day: 5, calendar: Gregorian()))   // "5. Januar 2025"
/// ```
///
/// A date in another calendar is formatted in the calendar of the formatter: the same day.
public struct DateTimeFormatter<FS: FieldSet>: Sendable {
    public let fieldSet: FS
    /// The calendar of the formatter, for example "gregorian".
    public let calendar: String

    /// The patterns, by the year variant (0 as the locale has it, 1 the full year, 2 with the era) and whether the
    /// minutes are shown (for `.minuteOptional`).
    let variants: [Variant: ICUDateFormatter]

    struct Variant: Hashable {
        var year: Int
        var minuteHidden: Bool
    }

    init?(fieldSet: FS, make: (FieldSetRequest) -> ICUDateFormatter?) {
        self.fieldSet = fieldSet
        let spec = fieldSet.spec
        var variants: [Variant: ICUDateFormatter] = [:]
        for variant in spec.variants {
            guard let formatter = make(variant.request) else { return nil }
            variants[Variant(year: variant.year, minuteHidden: variant.minuteHidden)] = formatter
        }
        self.variants = variants
        self.calendar = variants.values.first!.calendar
    }

    /// The pattern for the standard variant (as the locale writes the year; with the minutes).
    public var pattern: String { variants[Variant(year: 0, minuteHidden: false)]!.pattern }

    /// The text of a local time (seconds since 1970-01-01 00:00 with no offset), or of an instant in a zone.
    func text(localSeconds: Double, minute: UInt8, zone: ICUTimeZone?, instant: Double) -> String {
        let spec = fieldSet.spec
        let base = variants[Variant(year: 0, minuteHidden: false)]!
        var variant = Variant(year: 0, minuteHidden: false)
        if spec.request.year {
            let fields = zone.map { base.fields(secondsSince1970: instant, in: $0).0 } ?? base.fields(secondsSince1970: localSeconds, offsetFromUTC: 0)
            variant.year = DateTimeFormatter.yearVariant(spec.yearStyle, DateTimeFormatter.ambiguity(calendar: calendar, fields))
        }
        if spec.precision == .minuteOptional && minute == 0 {
            // Only with a 12-hour clock: "3 PM", but "15:00".
            let time = variants[Variant(year: 0, minuteHidden: true)]!.pattern
            if time.contains("h") || time.contains("K") { variant.minuteHidden = true }
        }
        let formatter = variants[variant]!
        if let zone { return formatter.format(secondsSince1970: instant, in: zone) }
        return formatter.format(secondsSince1970: localSeconds, offsetFromUTC: 0)
    }

    /// ICU4X's resolve_date_variant: the year style and the ambiguity of the year give the variant.
    package static func yearVariant(_ style: YearStyle, _ ambiguity: YearAmbiguity) -> Int {
        switch (style, ambiguity) {
        case (.withEra, _): return 2
        case (.full, .eraAndCenturyRequired), (.full, .eraRequired): return 2
        case (.full, _): return 1
        case (.auto, .unambiguous), (.auto, .eraRequired): return 0
        case (.auto, .centuryRequired): return 1
        case (.auto, .eraAndCenturyRequired): return 2
        }
    }

    /// The ambiguity of the year of a date, as ICU4X's calendars give it (components/calendar/src/cal, 2.4.0): the
    /// Gregorian years 1950 to 2049 need no century; a year before the era of a calendar needs the era and the century;
    /// a calendar without eras (Chinese, Dangi) needs the era (it has none, so the year is shown as it is).
    package static func ambiguity(calendar: String, _ fields: DateFields) -> YearAmbiguity {
        switch calendar {
        case "gregorian":
            if fields.era == 0 || fields.year <= 999 { return .eraAndCenturyRequired }
            return (1950...2049).contains(fields.year) ? .unambiguous : .centuryRequired
        case "iso8601": return .unambiguous
        case "roc": return fields.era == 0 ? .eraAndCenturyRequired : .centuryRequired
        case "chinese", "dangi": return .eraRequired
        default: return .centuryRequired
        }
    }
}

extension DateTimeFormatter where FS: FormatsPlainDate {
    /// A date. In another calendar than the formatter's, it is the same day.
    public func format<C>(_ date: PlainDate<C>) -> String {
        let seconds = Double((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400)
        return text(localSeconds: seconds, minute: 0, zone: nil, instant: seconds)
    }
}

extension DateTimeFormatter where FS: FormatsPlainTime {
    /// A time of day.
    public func format(_ time: PlainTime) -> String {
        let seconds = Double(time.secondOfDay) + Double(time.nanosecond) / 1e9
        return text(localSeconds: seconds, minute: time.minute, zone: nil, instant: seconds)
    }
}

extension DateTimeFormatter where FS: FormatsPlainDateTime {
    /// A date and a time of day. A field set of the date alone shows the date; of the time alone, the time.
    public func format<C>(_ dateTime: PlainDateTime<C>) -> String {
        let seconds = Double((dateTime.date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(dateTime.time.secondOfDay))
            + Double(dateTime.time.nanosecond) / 1e9
        return text(localSeconds: seconds, minute: dateTime.time.minute, zone: nil, instant: seconds)
    }
}

extension DateTimeFormatter {
    /// An instant in a zone: every field set formats it.
    public func format<C>(_ zoned: ZonedDateTime<C>) -> String {
        text(localSeconds: 0, minute: zoned.dateTime.time.minute, zone: zoned.zone, instant: zoned.secondsSince1970)
    }
}

extension DateFormat {
    // As the other functions of DateFormat: a calendar that the code names (`.gregorian`), or one known at run time among
    // calendars that the code names; a locale that the code names (`in:`) or one known at run time (`inLocaleIdentifier:`).

    /// A formatter of a field set with a calendar and a locale that the code names.
    public func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, in locale: ICULocale) -> DateTimeFormatter<FS> {
        fieldSetFormatter(fieldSet, calendar, String(cString: locale.identifier))
    }

    /// A formatter of a field set with a calendar that the code names, in a locale known only at run time.
    public func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> DateTimeFormatter<FS> {
        fieldSetFormatter(fieldSet, calendar, identifier)
    }

    /// A formatter of a field set with a calendar known only at run time, one of the calendars that the code names; nil
    /// when the identifier is none of them.
    public func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier],
                                                inLocaleIdentifier identifier: String) -> DateTimeFormatter<FS>? {
        chosen(calendarIdentifier, calendars).map { fieldSetFormatter(fieldSet, $0, identifier) }
    }

    func fieldSetFormatter<FS: FieldSet>(_ fieldSet: FS, _ calendar: CalendarIdentifier, _ locale: String) -> DateTimeFormatter<FS> {
        guard let made = DateTimeFormatter(fieldSet: fieldSet, make: { formatter(fieldSet: $0, calendar: calendar, locale: locale) }) else {
            preconditionFailure("date formatting has no data or no code for the calendar \(String(cString: calendar.identifier))")
        }
        return made
    }
}

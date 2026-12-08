// The formatter of a field set (decision 108), as ICU4X's DateTimeFormatter: the locale chooses the pattern for the
// fields; at the time of formatting, the year style and the time precision choose among the patterns of the set (a
// two-digit year or the full year, with the era where the year needs it; the minutes only when they are not 0).
//
// It is built on DatePatternFormatter, which stays public as the lower layer: each pattern is the one that ICU4C's
// DateTimePatternGenerator gives for the skeleton of the field set (FieldSetSkeleton.swift). The checks
// against ICU4C are in Scripts/verify-icu4c.sh dates.

import CalendarCore
import Core
import DatePatterns

/// Formats dates and times with the fields of a field set, in a locale and a calendar.
///
/// ```swift
/// let formatter = DateFormat.tables.dateTimeFormatter(.yearMonthDay(.long), calendar: .gregorian, in: .de)
/// formatter.format(try PlainDate(year: .extended(2025), month: .new(1), day: 5, calendar: Gregorian()))   // "5. Januar 2025"
/// ```
///
/// A date in another calendar is formatted in the calendar of the formatter: the same day.
public struct DateTimeFormatter<FS: FieldSet>: Sendable {
    /// The fields that the formatter shows.
    public let fieldSet: FS
    /// The calendar of the formatter, for example "gregorian".
    public let calendar: String

    /// The patterns, by the year variant (0 as the locale has it, 1 the full year, 2 with the era) and whether the
    /// minutes are shown (for `.minuteOptional`).
    package let variants: [Variant: DatePatternFormatter]

    package struct Variant: Hashable {
        var year: Int
        var minuteHidden: Bool
    }

    init?(fieldSet: FS, make: (FieldSetRequest) -> DatePatternFormatter?) {
        self.fieldSet = fieldSet
        let spec = fieldSet.spec
        var variants: [Variant: DatePatternFormatter] = [:]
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
    /// The text of an instant at an offset from UTC (a local time: its seconds since 1970 at the offset 0), or in a zone of
    /// the data.
    func text(_ instant: Double, offset: Int, zone: TimeZoneRules?, minute: UInt8) -> String {
        let formatter = variants[variant(instant, offset: offset, zone: zone, minute: minute)]!
        if let zone { return formatter.format(secondsSince1970: instant, in: zone) }
        return formatter.format(secondsSince1970: instant, offsetFromUTC: offset)
    }

    /// The variant of the patterns for an instant: the year as its style and ambiguity want, the minutes hidden.
    func variant(_ instant: Double, offset: Int, zone: TimeZoneRules?, minute: UInt8) -> Variant {
        let spec = fieldSet.spec
        let base = variants[Variant(year: 0, minuteHidden: false)]!
        var variant = Variant(year: 0, minuteHidden: false)
        if spec.request.year {
            let fields = zone.map { base.fields(secondsSince1970: instant, in: $0).0 } ?? base.fields(secondsSince1970: instant, offsetFromUTC: offset)
            variant.year = DateTimeFormatter.yearVariant(spec.yearStyle, DateTimeFormatter.ambiguity(calendar: calendar, fields))
        }
        if spec.precision == .minuteOptional && minute == 0 {
            // Only with a 12-hour clock: "3 PM", but "15:00".
            if variants[Variant(year: 0, minuteHidden: true)]!.hasTwelveHourField { variant.minuteHidden = true }
        }
        return variant
    }

    /// The pattern that the formatter uses for a local time (seconds since 1970 at the offset 0) without a zone (for the
    /// comparison with ICU4X's DateTimeFormatter, overnight T28).
    package func pattern(secondsSince1970 instant: Double) -> String {
        let minute = UInt8(Int((instant / 60).rounded(.down)) % 60 < 0 ? 0 : Int((instant / 60).rounded(.down)) % 60)
        return variants[variant(instant, offset: 0, zone: nil, minute: minute)]!.pattern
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
        return text(seconds, offset: 0, zone: nil, minute: 0)
    }
}

extension DateTimeFormatter where FS: FormatsPlainTime {
    /// A time of day.
    public func format(_ time: PlainTime) -> String {
        let seconds = Double(time.secondOfDay) + Double(time.nanosecond) / 1e9
        return text(seconds, offset: 0, zone: nil, minute: time.minute)
    }
}

extension DateTimeFormatter where FS: FormatsPlainDateTime {
    /// A date and a time of day. A field set of the date alone shows the date; of the time alone, the time.
    public func format<C>(_ dateTime: PlainDateTime<C>) -> String {
        let seconds = Double((dateTime.date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(dateTime.time.secondOfDay))
            + Double(dateTime.time.nanosecond) / 1e9
        return text(seconds, offset: 0, zone: nil, minute: dateTime.time.minute)
    }
}

extension DateTimeFormatter {
    /// An instant in a zone: every field set formats it. A zone that the data does not have is written as its offset.
    public func format<C>(_ zoned: ZonedDateTime<C>) -> String {
        text(zoned.secondsSince1970, offset: zoned.offsetSeconds, zone: zoned.zone, minute: zoned.dateTime.time.minute)
    }

    /// Whether the data has all that the full data has for the locale.
    package var isComplete: Bool { variants.values.allSatisfy(\.isComplete) }

    // One form of each initializer (decision 112; see Numbers/FormatterInitializers.swift): the locale as a string (known
    // at run time or not) or a value that the code names; the calendar a value that the code names, the Gregorian calendar
    // by default.

    /// A formatter of a field set in a locale that is known only at run time (an identifier such as "de-AT"), in a
    /// calendar that the code names (the Gregorian calendar by default).
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: String) {
        self = DateFormat.tables.dateTimeFormatter(fieldSet, calendar: calendar, inLocaleIdentifier: locale)
    }

    /// A formatter of a field set in a locale that the code names (`.de`), in a calendar that the code names (the
    /// Gregorian calendar by default): the data tool gives the app the data of that locale and calendar.
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: LocaleIdentifier) {
        self = DateFormat.tables.dateTimeFormatter(fieldSet, calendar: calendar, in: locale)
    }

    /// A formatter of a field set with a calendar known only at run time (`calendarIdentifier`, "hebrew"), one of
    /// `calendars` that the code names (each brings its code and data), in a locale that is known only at run time; nil
    /// when the identifier is none of them.
    @_alwaysEmitIntoClient
    public init?(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String) {
        guard let made = DateFormat.tables.dateTimeFormatter(fieldSet, calendarIdentifier: calendarIdentifier, among: calendars,
                                                             inLocaleIdentifier: locale) else { return nil }
        self = made
    }

}

extension DateFormat {
    // As the other functions of DateFormat: a calendar that the code names (`.gregorian`), or one known at run time among
    // calendars that the code names; a locale that the code names (`in:`) or one known at run time (`inLocaleIdentifier:`).

    /// A formatter of a field set with a calendar and a locale that the code names.
    @usableFromInline
    package func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, in locale: LocaleIdentifier) -> DateTimeFormatter<FS> {
        fieldSetFormatter(fieldSet, calendar, String(cString: locale.identifier))
    }

    /// A formatter of a field set with a calendar that the code names, in a locale known only at run time.
    @usableFromInline
    package func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> DateTimeFormatter<FS> {
        fieldSetFormatter(fieldSet, calendar, identifier)
    }

    /// A formatter of a field set with a calendar known only at run time, one of the calendars that the code names; nil
    /// when the identifier is none of them.
    @usableFromInline
    package func dateTimeFormatter<FS: FieldSet>(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier],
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

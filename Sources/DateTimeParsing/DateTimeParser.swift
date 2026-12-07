// The parser of DateTimeFormatter (overnight T22, decisions 219, 229): the formatter's patterns (each of its variants:
// the year styles, the hidden minutes) read by DatePatternParser's strict parse, and the value of the field set (decision
// 219): a PlainDate for a date with its year, a PlainTime for a time, a PlainDateTime for both. The field sets with no
// such value (a month and day, a year and month, a weekday) and the zoned ones (zone names are not read yet) have none.

import CalendarCore
import CData
import DatePatternParsing
import DatePatterns
import DateTimeFormats

/// Reads a date or a time as `DateTimeFormatter` writes it for its field set, calendar and locale, strictly (as
/// `DatePatternParser`): `parse` gives the value of the field set.
public struct DateTimeParser<FS: FieldSet>: Sendable {
    package let parsers: [DateParseRules]

    @usableFromInline
    package init(_ formatter: DateTimeFormatter<FS>, twoDigitYearStart: Int?) {
        parsers = formatter.variants.values.map { DateParseRules($0, twoDigitYearStart: twoDigitYearStart) }
    }

    /// The day (since 1970) and the time of day (milliseconds) of the whole text, by the first of the formatter's
    /// patterns that reads it.
    package func read(_ text: String) -> (day: Int?, time: Int)? {
        let length = text.utf16.count
        for rules in parsers where rules.isSupported {
            let result = rules.parse(text)
            if result.success && result.end == length, let time = result.time { return (result.day, time) }
        }
        return nil
    }

    static func date<C: CalendarProtocol>(_ day: Int, _ calendar: C) -> PlainDate<C> {
        PlainDate.fromRataDie(RataDie(RataDie.unixEpoch.dayNumber + Int64(day)), calendar: calendar)
    }

    static func time(_ milliseconds: Int) -> PlainTime? {
        try? PlainTime(hour: milliseconds / 3_600_000, minute: milliseconds / 60_000 % 60, second: milliseconds / 1000 % 60,
                       nanosecond: milliseconds % 1000 * 1_000_000, overflow: .reject)
    }
}

extension DateTimeParser where FS == DateFieldSet {
    /// The date of the whole text, in `calendar` (the same day as in the formatter's calendar); nil if the text is not
    /// a date of the field set, or the field set has no year, month and day (decision 219: only the field sets with a
    /// value type).
    public func parse<C: CalendarProtocol>(_ text: String, calendar: C) -> PlainDate<C>? {
        guard let (day, _) = read(text), let day else { return nil }
        return DateTimeParser.date(day, calendar)
    }
}

extension DateTimeParser where FS == TimeFieldSet {
    /// The time of day of the whole text; nil if the text is not a time of the field set.
    public func parse(_ text: String) -> PlainTime? {
        guard let (_, time) = read(text) else { return nil }
        return DateTimeParser.time(time)
    }
}

extension DateTimeParser where FS == DateAndTimeFieldSet {
    /// The date and time of the whole text, in `calendar`; nil if the text is not a date and time of the field set.
    public func parse<C: CalendarProtocol>(_ text: String, calendar: C) -> PlainDateTime<C>? {
        guard let (day, time) = read(text), let day, let clock = DateTimeParser.time(time) else { return nil }
        return PlainDateTime(date: DateTimeParser.date(day, calendar), time: clock)
    }
}

extension DateTimeParser {
    /// A parser of a field set in a calendar and a locale known at run time ("de-AT"); `twoDigitYearStart`: the
    /// first year of the window of a year of 2 digits (in the calendar's years).
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: String, twoDigitYearStart: Int? = nil) {
        self.init(DateTimeFormatter(fieldSet, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }

    /// A parser of a field set in a calendar and a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(_ fieldSet: FS, calendar: CalendarIdentifier = .gregorian, locale: LocaleIdentifier, twoDigitYearStart: Int? = nil) {
        self.init(DateTimeFormatter(fieldSet, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }
}

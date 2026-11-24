// The field sets of date formatting (decision 108), as ICU4X has them (components/datetime/src/fieldsets.rs, version
// 2.4.0): what to show, not how. The locale decides the pattern: "Jan 5, 2025" in English, "5. Jan. 2025" in German.
//
// A field set says which fields (year, month, day, weekday, time, zone), their length (long, medium, short), and a few
// options: the alignment, the style of the year, the precision of the time. Its kind says which values it formats: a
// date field set takes a PlainDate, a time field set a PlainTime, a set of both a PlainDateTime, a set with a zone a
// ZonedDateTime. The formatter takes a value only if it has the fields of the set.

import Core
import DatePatterns

/// The length of the fields of a field set (ICU4X's Length): "January 5, 2025", "Jan 5, 2025", "1/5/25".
public enum FieldSetLength: Sendable, Hashable {
    /// "January 5, 2025".
    case long
    /// "Jan 5, 2025".
    case medium
    /// "1/5/25".
    case short

    var style: DateStyle { self == .long ? .long : self == .medium ? .medium : .short }
}

/// How the numeric fields line up (ICU4X's Alignment): `.auto` as the locale writes them; `.column` padded with zeros,
/// for a column of dates ("05/06/2025").
public enum FieldSetAlignment: Sendable, Hashable {
    /// As the locale writes the numbers: "5/6/2025".
    case auto
    /// Padded with zeros, for a column of dates: "05/06/2025".
    case column
}

/// How much of the year to show (ICU4X's YearStyle).
public enum YearStyle: Sendable, Hashable {
    /// The century and the era only when the year needs them: "1/5/25", but "1/5/1925" and "1/1/1001 BC".
    case auto
    /// Always the century; the era when the year needs it: "1/5/2025".
    case full
    /// Always the century and the era: "1/5/2025 AD".
    case withEra
}

/// How much of the time to show (ICU4X's TimePrecision).
public enum TimePrecision: Sendable, Hashable {
    /// "3 PM".
    case hour
    /// "3:05 PM". The default.
    case minute
    /// "3:05:09 PM".
    case second
    /// The second with 1 to 9 digits of its fraction: "3:05:09.25 PM".
    case subsecond(digits: Int)
    /// The minutes only when they are not 0, in a locale with a 12-hour clock: "3 PM", "3:05 PM".
    case minuteOptional

    var letters: String {
        switch self {
        case .hour, .minuteOptional: return "j"
        case .minute: return "jm"
        case .second: return "jms"
        case .subsecond(let digits): return "jms" + String(repeating: "S", count: min(max(digits, 1), 9))
        }
    }
}

/// How to write the time zone (ICU4X's zone field sets).
public enum ZoneStyle: Sendable, Hashable {
    /// "Central European Summer Time".
    case specificLong
    /// "CEST", or "GMT+2" where the locale has no short name.
    case specificShort
    /// "Central European Time".
    case genericLong
    /// "CET", or the city.
    case genericShort
    /// "GMT+02:00".
    case localizedOffsetLong
    /// "GMT+2".
    case localizedOffsetShort
    /// "Germany Time".
    case location
    /// "Berlin".
    case exemplarCity

    var letters: String {
        switch self {
        case .specificLong: return "zzzz"
        case .specificShort: return "z"
        case .genericLong: return "vvvv"
        case .genericShort: return "v"
        case .localizedOffsetLong: return "OOOO"
        case .localizedOffsetShort: return "O"
        case .location: return "VVVV"
        case .exemplarCity: return "VVV"
        }
    }
}

/// What a field set asks for. A value that only the field sets of this module make.
public struct FieldSetSpec: Sendable, Hashable {
    package var request = FieldSetRequest()
    package var yearStyle = YearStyle.auto
    package var precision: TimePrecision?

    /// The requests of the patterns of the set: for each year variant (0 as the locale writes the year, 1 the full year,
    /// 2 with the era) and whether the minutes are hidden (for `.minuteOptional`).
    package var variants: [(year: Int, minuteHidden: Bool, request: FieldSetRequest)] {
        var result: [(Int, Bool, FieldSetRequest)] = []
        for year in request.year ? [0, 1, 2] : [0] {
            for hidden in precision == .minuteOptional ? [false, true] : [false] {
                var made = request
                made.yearVariant = year
                if let precision { made.time = hidden ? "j" : (precision == .minuteOptional ? "jm" : precision.letters) }
                result.append((year, hidden, made))
            }
        }
        return result
    }
    package var hasDate: Bool { request.year || request.month || request.day || request.weekday }

    init(year: Bool = false, month: Bool = false, day: Bool = false, weekday: Bool = false, length: FieldSetLength,
         alignment: FieldSetAlignment, yearStyle: YearStyle = .auto, precision: TimePrecision? = nil, zone: ZoneStyle? = nil) {
        request.year = year
        request.month = month
        request.day = day
        request.weekday = weekday
        request.length = length.style
        request.column = alignment == .column
        request.zone = zone?.letters
        self.yearStyle = yearStyle
        self.precision = precision
    }
}

/// A field set: the fields to show.
public protocol FieldSet: Sendable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    var spec: FieldSetSpec { get }
}

/// A field set that formats a PlainDate (a date, or a period of the calendar: year, month).
public protocol FormatsPlainDate: FormatsPlainDateTime {}
/// A field set that formats a PlainTime.
public protocol FormatsPlainTime: FormatsPlainDateTime {}
/// A field set that formats a PlainDateTime: every field set without a zone.
public protocol FormatsPlainDateTime: FieldSet {}

/// The fields of a date: the day of the month, with the month, the year, the weekday (ICU4X's D, MD, YMD, DE, MDE, YMDE,
/// E).
public struct DateFieldSet: FormatsPlainDate, Hashable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    public let spec: FieldSetSpec

    /// "5" (ICU4X: D).
    public static func day(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(day: true, length: length, alignment: alignment))
    }
    /// "Jan 5" (ICU4X: MD).
    public static func monthDay(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(month: true, day: true, length: length, alignment: alignment))
    }
    /// "Jan 5, 2025" (ICU4X: YMD).
    public static func yearMonthDay(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(year: true, month: true, day: true, length: length, alignment: alignment, yearStyle: yearStyle))
    }
    /// "Sun 5" (ICU4X: DE).
    public static func dayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(day: true, weekday: true, length: length, alignment: alignment))
    }
    /// "Sun, Jan 5" (ICU4X: MDE).
    public static func monthDayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(month: true, day: true, weekday: true, length: length, alignment: alignment))
    }
    /// "Sun, Jan 5, 2025" (ICU4X: YMDE).
    public static func yearMonthDayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(year: true, month: true, day: true, weekday: true, length: length, alignment: alignment, yearStyle: yearStyle))
    }
    /// "Sunday" (ICU4X: E).
    public static func weekday(_ length: FieldSetLength = .medium) -> DateFieldSet {
        DateFieldSet(spec: FieldSetSpec(weekday: true, length: length, alignment: .auto))
    }

    /// The same fields with the time (ICU4X's DT, MDT, YMDT, DET, MDET, YMDET, ET).
    public func withTime(_ precision: TimePrecision = .minute) -> DateAndTimeFieldSet {
        var spec = self.spec
        spec.precision = precision
        return DateAndTimeFieldSet(spec: spec)
    }
}

/// A period of the calendar: a year, a month, a month of a year (ICU4X's Y, M, YM).
public struct CalendarPeriodFieldSet: FormatsPlainDate, Hashable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    public let spec: FieldSetSpec

    /// "2025" (ICU4X: Y).
    public static func year(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> CalendarPeriodFieldSet {
        CalendarPeriodFieldSet(spec: FieldSetSpec(year: true, length: length, alignment: alignment, yearStyle: yearStyle))
    }
    /// "Jan" (ICU4X: M).
    public static func month(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> CalendarPeriodFieldSet {
        CalendarPeriodFieldSet(spec: FieldSetSpec(month: true, length: length, alignment: alignment))
    }
    /// "Jan 2025" (ICU4X: YM).
    public static func yearMonth(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> CalendarPeriodFieldSet {
        CalendarPeriodFieldSet(spec: FieldSetSpec(year: true, month: true, length: length, alignment: alignment, yearStyle: yearStyle))
    }
}

/// The time of day (ICU4X's T): "3:05 PM".
public struct TimeFieldSet: FormatsPlainTime, Hashable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    public let spec: FieldSetSpec

    /// "3:05 PM" (T): the time of day, to the minute by default.
    public static func time(_ precision: TimePrecision = .minute, alignment: FieldSetAlignment = .auto) -> TimeFieldSet {
        TimeFieldSet(spec: FieldSetSpec(length: .medium, alignment: alignment, precision: precision))
    }

    /// The time with a zone: "3:05 PM CEST".
    public func withZone(_ style: ZoneStyle) -> ZonedFieldSet {
        var spec = self.spec
        spec.request.zone = style.letters
        return ZonedFieldSet(spec: spec)
    }
}

/// A date and a time: "Jan 5, 2025, 3:05 PM". Made with `DateFieldSet.withTime`.
public struct DateAndTimeFieldSet: FormatsPlainDateTime, Hashable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    public let spec: FieldSetSpec

    /// The date and the time with a zone: "Jan 5, 2025, 3:05 PM CEST".
    public func withZone(_ style: ZoneStyle) -> ZonedFieldSet {
        var spec = self.spec
        spec.request.zone = style.letters
        return ZonedFieldSet(spec: spec)
    }
}

/// A time zone alone (ICU4X's zone field sets), or a time, or a date and a time, with a zone. It formats only a
/// ZonedDateTime.
public struct ZonedFieldSet: FieldSet, Hashable {
    /// What the set asks for: the fields, their length, the alignment, the year style and the precision of the time.
    public let spec: FieldSetSpec

    /// The zone alone: "Central European Summer Time".
    public static func zone(_ style: ZoneStyle) -> ZonedFieldSet {
        ZonedFieldSet(spec: FieldSetSpec(length: .medium, alignment: .auto, zone: style))
    }
}

// The field sets by a leading dot where a function takes any field set: `dateTimeFormatter(.yearMonthDay(.long), ...)`.
extension FieldSet where Self == DateFieldSet {
    /// "5" (ICU4X: D). The same as `DateFieldSet.d`, for a function that takes any field set.
    public static func day(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet { DateFieldSet.day(length, alignment: alignment) }
    /// "Jan 5" (ICU4X: MD). The same as `DateFieldSet.md`, for a function that takes any field set.
    public static func monthDay(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet { DateFieldSet.monthDay(length, alignment: alignment) }
    /// "Jan 5, 2025" (ICU4X: YMD). The same as `DateFieldSet.ymd`, for a function that takes any field set.
    public static func yearMonthDay(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> DateFieldSet {
        DateFieldSet.yearMonthDay(length, alignment: alignment, yearStyle: yearStyle)
    }
    /// "Sun 5" (ICU4X: DE). The same as `DateFieldSet.de`, for a function that takes any field set.
    public static func dayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet { DateFieldSet.dayWeekday(length, alignment: alignment) }
    /// "Sun, Jan 5" (ICU4X: MDE). The same as `DateFieldSet.mde`, for a function that takes any field set.
    public static func monthDayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> DateFieldSet { DateFieldSet.monthDayWeekday(length, alignment: alignment) }
    /// "Sun, Jan 5, 2025" (ICU4X: YMDE). The same as `DateFieldSet.ymde`, for a function that takes any field set.
    public static func yearMonthDayWeekday(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> DateFieldSet {
        DateFieldSet.yearMonthDayWeekday(length, alignment: alignment, yearStyle: yearStyle)
    }
    /// "Sunday" (ICU4X: E). The same as `DateFieldSet.e`, for a function that takes any field set.
    public static func weekday(_ length: FieldSetLength = .medium) -> DateFieldSet { DateFieldSet.weekday(length) }
}

extension FieldSet where Self == CalendarPeriodFieldSet {
    /// "2025" (ICU4X: Y). The same as `CalendarPeriodFieldSet.y`, for a function that takes any field set.
    public static func year(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> CalendarPeriodFieldSet {
        CalendarPeriodFieldSet.year(length, alignment: alignment, yearStyle: yearStyle)
    }
    /// "Jan" (ICU4X: M). The same as `CalendarPeriodFieldSet.m`, for a function that takes any field set.
    public static func month(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto) -> CalendarPeriodFieldSet { CalendarPeriodFieldSet.month(length, alignment: alignment) }
    /// "Jan 2025" (ICU4X: YM). The same as `CalendarPeriodFieldSet.ym`, for a function that takes any field set.
    public static func yearMonth(_ length: FieldSetLength = .medium, alignment: FieldSetAlignment = .auto, yearStyle: YearStyle = .auto) -> CalendarPeriodFieldSet {
        CalendarPeriodFieldSet.yearMonth(length, alignment: alignment, yearStyle: yearStyle)
    }
}

extension FieldSet where Self == TimeFieldSet {
    /// "3:05 PM" (ICU4X: T). The same as `TimeFieldSet.t`, for a function that takes any field set.
    public static func time(_ precision: TimePrecision = .minute, alignment: FieldSetAlignment = .auto) -> TimeFieldSet { TimeFieldSet.time(precision, alignment: alignment) }
}

extension FieldSet where Self == ZonedFieldSet {
    /// The zone alone: "Central European Summer Time". The same as `ZonedFieldSet.zone`, for a function that takes any field set.
    public static func zone(_ style: ZoneStyle) -> ZonedFieldSet { ZonedFieldSet.zone(style) }
}

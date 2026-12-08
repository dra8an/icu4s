// The field sets of decision 108 by their form in Verification/fieldset-cases.txt (see the first comment of
// Verification/oracle/icu_field_sets.cpp), for icu4s-verify fieldsets and for FieldSetGoldenTests.

import Dates
import DateIntervals
import DateTimeFormats
import Core
import DatePatterns

/// The function that formats an instant (seconds since 1970) with a field set: a local time (at GMT) without a zone,
/// the instant in the zone with one. nil when the data has no such calendar.
public func fieldSetFormatter(_ spec: String, calendar: String, locale: String) -> ((Double) -> String)? {
    fieldSetFormat(spec, calendar: calendar, locale: locale)?.format
}

/// The pattern that a field set's formatter uses for an instant (a local time; nil for a field set with a zone), for
/// `icu4s-verify fieldset-patterns` (the comparison with ICU4X, overnight T28).
public func fieldSetPattern(_ spec: String, calendar: String, locale: String, at instant: Double) -> String? {
    fieldSetFormat(spec, calendar: calendar, locale: locale)?.pattern?(instant)
}

/// The formatting function of a field set and the pattern it uses for an instant (nil for one with a zone).
func fieldSetFormat(_ spec: String, calendar: String, locale: String) -> (format: (Double) -> String, pattern: ((Double) -> String)?)? {
    let words = spec.split(separator: " ").map(String.init)
    let kind = words[0]
    let length: FieldSetLength = words[1] == "long" ? .long : words[1] == "short" ? .short : .medium
    let alignment: FieldSetAlignment = words[2] == "column" ? .column : .auto
    let yearStyle: YearStyle = words[3] == "full" ? .full : words[3] == "withEra" ? .withEra : .auto
    let precision: TimePrecision? = switch words[4] {
    case "hour": .hour
    case "minute": .minute
    case "second": .second
    case "minuteOptional": .minuteOptional
    case let other where other.hasPrefix("subsecond"): .subsecond(digits: Int(other.dropFirst(9))!)
    default: nil
    }
    var zone: (ZoneStyle, TimeZoneRules)?
    if words[5] != "-" {
        let parts = words[5].split(separator: "@").map(String.init)
        let styles: [String: ZoneStyle] = ["specificLong": .specificLong, "specificShort": .specificShort, "genericLong": .genericLong,
                                           "genericShort": .genericShort, "localizedOffsetLong": .localizedOffsetLong,
                                           "localizedOffsetShort": .localizedOffsetShort, "location": .location, "exemplarCity": .exemplarCity]
        zone = (styles[parts[0]]!, LoadedData.full.timeZones.zone(identifier: parts[1])!)
    }
    let data = LoadedData.full.dateFormat
    func made<FS: FieldSet>(_ set: FS) -> DateTimeFormatter<FS>? {
        data.dateTimeFormatter(set, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)
    }
    func local(_ seconds: Double) -> PlainDateTime<Gregorian> {
        let whole = seconds.rounded(.down), days = Int64((whole / 86_400).rounded(.down))
        let date = PlainDate.fromRataDie(RataDie(RataDie.unixEpoch.dayNumber + days), calendar: Gregorian())
        let second = Int(whole - Double(days) * 86_400)
        let time = try! PlainTime(hour: second / 3600, minute: second / 60 % 60, second: second % 60, nanosecond: Int(((seconds - whole) * 1e9).rounded()))
        return PlainDateTime(date: date, time: time)
    }
    func zoned(_ set: ZonedFieldSet) -> ((Double) -> String, ((Double) -> String)?)? {
        guard let formatter = made(set), let (_, timeZone) = zone else { return nil }
        return ({ formatter.format(ZonedDateTime(secondsSince1970: $0, zone: timeZone, calendar: Gregorian())) }, nil)
    }
    if kind == "zone" { return zoned(ZonedFieldSet.zone(zone!.0)) }
    if kind == "t" {
        let set = TimeFieldSet.time(precision!, alignment: alignment)
        if let zone { return zoned(set.withZone(zone.0)) }
        guard let formatter = made(set) else { return nil }
        return ({ formatter.format(local($0).time) }, formatter.pattern(secondsSince1970:))
    }
    let dateKind = kind.hasSuffix("t") ? String(kind.dropLast()) : kind
    let date: DateFieldSet? = switch dateKind {
    case "d": .day(length, alignment: alignment)
    case "md": .monthDay(length, alignment: alignment)
    case "ymd": .yearMonthDay(length, alignment: alignment, yearStyle: yearStyle)
    case "de": .dayWeekday(length, alignment: alignment)
    case "mde": .monthDayWeekday(length, alignment: alignment)
    case "ymde": .yearMonthDayWeekday(length, alignment: alignment, yearStyle: yearStyle)
    case "e": .weekday(length)
    default: nil
    }
    if let date, let precision {
        let set = date.withTime(precision)
        if let zone { return zoned(set.withZone(zone.0)) }
        guard let formatter = made(set) else { return nil }
        return ({ formatter.format(local($0)) }, formatter.pattern(secondsSince1970:))
    }
    if let date {
        guard let formatter = made(date) else { return nil }
        return ({ formatter.format(local($0).date) }, formatter.pattern(secondsSince1970:))
    }
    let period: CalendarPeriodFieldSet = switch dateKind {
    case "y": .year(length, alignment: alignment, yearStyle: yearStyle)
    case "m": .month(length, alignment: alignment)
    default: .yearMonth(length, alignment: alignment, yearStyle: yearStyle)
    }
    guard let formatter = made(period) else { return nil }
    return ({ formatter.format(local($0).date) }, formatter.pattern(secondsSince1970:))
}

/// The same for a range of 2 instants ("a b"), with DateRangeFormatter.
public func fieldSetRangeFormatter(_ spec: String, calendar: String, locale: String) -> ((Double, Double) -> String)? {
    let words = spec.split(separator: " ").map(String.init)
    let kind = words[0]
    let length: FieldSetLength = words[1] == "long" ? .long : words[1] == "short" ? .short : .medium
    let alignment: FieldSetAlignment = words[2] == "column" ? .column : .auto
    let yearStyle: YearStyle = words[3] == "full" ? .full : words[3] == "withEra" ? .withEra : .auto
    let precision: TimePrecision? = switch words[4] {
    case "hour": .hour
    case "minute": .minute
    case "second": .second
    case "minuteOptional": .minuteOptional
    case let other where other.hasPrefix("subsecond"): .subsecond(digits: Int(other.dropFirst(9))!)
    default: nil
    }
    var zone: (ZoneStyle, TimeZoneRules)?
    if words[5] != "-" {
        let parts = words[5].split(separator: "@").map(String.init)
        let styles: [String: ZoneStyle] = ["specificLong": .specificLong, "specificShort": .specificShort, "genericLong": .genericLong,
                                           "genericShort": .genericShort, "localizedOffsetLong": .localizedOffsetLong,
                                           "localizedOffsetShort": .localizedOffsetShort, "location": .location, "exemplarCity": .exemplarCity]
        zone = (styles[parts[0]]!, LoadedData.full.timeZones.zone(identifier: parts[1])!)
    }
    let data = LoadedData.full.dateIntervalFormat
    func made<FS: FieldSet>(_ set: FS) -> DateRangeFormatter<FS>? {
        data.dateRangeFormatter(set, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)
    }
    func local(_ seconds: Double) -> PlainDateTime<Gregorian> {
        let whole = seconds.rounded(.down), days = Int64((whole / 86_400).rounded(.down))
        let date = PlainDate.fromRataDie(RataDie(RataDie.unixEpoch.dayNumber + days), calendar: Gregorian())
        let second = Int(whole - Double(days) * 86_400)
        let time = try! PlainTime(hour: second / 3600, minute: second / 60 % 60, second: second % 60, nanosecond: Int(((seconds - whole) * 1e9).rounded()))
        return PlainDateTime(date: date, time: time)
    }
    func zoned(_ set: ZonedFieldSet) -> ((Double, Double) -> String)? {
        guard let formatter = made(set), let (_, timeZone) = zone else { return nil }
        return { formatter.format(ZonedDateTime(secondsSince1970: $0, zone: timeZone, calendar: Gregorian()), ZonedDateTime(secondsSince1970: $1, zone: timeZone, calendar: Gregorian())) }
    }
    if kind == "zone" { return zoned(ZonedFieldSet.zone(zone!.0)) }
    if kind == "t" {
        let set = TimeFieldSet.time(precision!, alignment: alignment)
        if let zone { return zoned(set.withZone(zone.0)) }
        guard let formatter = made(set) else { return nil }
        return { formatter.format(local($0).time, local($1).time) }
    }
    let dateKind = kind.hasSuffix("t") ? String(kind.dropLast()) : kind
    let date: DateFieldSet? = switch dateKind {
    case "d": .day(length, alignment: alignment)
    case "md": .monthDay(length, alignment: alignment)
    case "ymd": .yearMonthDay(length, alignment: alignment, yearStyle: yearStyle)
    case "de": .dayWeekday(length, alignment: alignment)
    case "mde": .monthDayWeekday(length, alignment: alignment)
    case "ymde": .yearMonthDayWeekday(length, alignment: alignment, yearStyle: yearStyle)
    case "e": .weekday(length)
    default: nil
    }
    if let date, let precision {
        let set = date.withTime(precision)
        if let zone { return zoned(set.withZone(zone.0)) }
        guard let formatter = made(set) else { return nil }
        return { formatter.format(local($0), local($1)) }
    }
    if let date {
        guard let formatter = made(date) else { return nil }
        return { formatter.format(local($0).date, local($1).date) }
    }
    let period: CalendarPeriodFieldSet = switch dateKind {
    case "y": .year(length, alignment: alignment, yearStyle: yearStyle)
    case "m": .month(length, alignment: alignment)
    default: .yearMonth(length, alignment: alignment, yearStyle: yearStyle)
    }
    guard let formatter = made(period) else { return nil }
    return { formatter.format(local($0).date, local($1).date) }
}

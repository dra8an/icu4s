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

/// The pattern that a field set's formatter uses for an instant (a local time, or the instant in the zone of the set), for
/// `icu4s-verify fieldset-patterns` (the comparison with ICU4X, overnight T28). Made here, with the formatter's own
/// choice of the variant (`yearVariant`, `ambiguity`) and the pattern of its request: no code of the library only for
/// this (an accessor in DateTimeFormats was 400 bytes in every app with field sets).
public func fieldSetPattern(_ spec: String, calendar: String, locale: String, at instant: Double) -> String? {
    fieldSetFormat(spec, calendar: calendar, locale: locale)?.pattern?(instant) ?? nil
}

/// The pattern of a field set for an instant: its variant as DateTimeFormatter chooses it (the minutes shown).
func variantPattern<FS: FieldSet>(_ set: FS, calendar: String, locale: String, at instant: Double) -> String? {
    let data = LoadedData.full.dateFormat
    guard let identifier = allCalendars.first(where: { String(cString: $0.identifier) == calendar }) else { return nil }
    let spec = set.spec
    var year = 0
    if spec.request.year, let base = spec.variants.first.flatMap({ data.formatter(fieldSet: $0.request, calendar: identifier, locale: locale) }) {
        let fields = base.fields(secondsSince1970: instant, offsetFromUTC: 0)
        year = DateTimeFormatter<FS>.yearVariant(spec.yearStyle, DateTimeFormatter<FS>.ambiguity(calendar: calendar, fields))
    }
    guard let variant = spec.variants.first(where: { $0.year == year && !$0.minuteHidden }) else { return nil }
    return data.formatter(fieldSet: variant.request, calendar: identifier, locale: locale)?.pattern
}

/// The formatting function of a field set and the pattern it uses for an instant.
func fieldSetFormat(_ spec: String, calendar: String, locale: String) -> (format: (Double) -> String, pattern: ((Double) -> String?)?)? {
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
    func zoned(_ set: ZonedFieldSet) -> ((Double) -> String, ((Double) -> String?)?)? {
        guard let formatter = made(set), let (_, timeZone) = zone else { return nil }
        return ({ formatter.format(ZonedDateTime(secondsSince1970: $0, zone: timeZone, calendar: Gregorian())) },
                { variantPattern(set, calendar: calendar, locale: locale, at: $0) })
    }
    if kind == "zone" { return zoned(ZonedFieldSet.zone(zone!.0)) }
    if kind == "t" {
        let set = TimeFieldSet.time(precision!, alignment: alignment)
        if let zone { return zoned(set.withZone(zone.0)) }
        guard let formatter = made(set) else { return nil }
        return ({ formatter.format(local($0).time) }, { variantPattern(set, calendar: calendar, locale: locale, at: $0) })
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
        return ({ formatter.format(local($0)) }, { variantPattern(set, calendar: calendar, locale: locale, at: $0) })
    }
    if let date {
        guard let formatter = made(date) else { return nil }
        return ({ formatter.format(local($0).date) }, { variantPattern(date, calendar: calendar, locale: locale, at: $0) })
    }
    let period: CalendarPeriodFieldSet = switch dateKind {
    case "y": .year(length, alignment: alignment, yearStyle: yearStyle)
    case "m": .month(length, alignment: alignment)
    default: .yearMonth(length, alignment: alignment, yearStyle: yearStyle)
    }
    guard let formatter = made(period) else { return nil }
    return ({ formatter.format(local($0).date) }, { variantPattern(period, calendar: calendar, locale: locale, at: $0) })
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

// The relative styles of the date format: "today", "yesterday, 10:30" (ICU4C: UDAT_FULL_RELATIVE ... with
// udat_open, the class RelativeDateFormat of icu4c/source/i18n/reldtfmt.cpp).
//
// A date that is up to 2 days before or after "now" (in the zone of the date) is the text of the long field "day" of
// the kind dates/relative ("yesterday"); any other date is the date style. With a time, the glue of the date style
// joins the two: the standard date-time pattern of the Gregorian calendar (not the "at time" one), as ICU4C's
// RelativeDateFormat::loadDates takes it.

import CData
import Core
import DatePatterns

extension RelativeDateStyleFormat {
    // The C value has the 5 tables; the date format reads 4 of them.
    var dateFormat: DateFormat { DateFormat(names: names, patterns: patterns, numbers: numbers, regions: regions, locales: locales) }

    /// A formatter of the relative date style with an optional time style, in a calendar among those that the code
    /// names and a locale that is known only at run time. nil: the calendar is none of them.
    @usableFromInline
    package func formatter(date: DateStyle?, time: DateStyle? = nil, capitalization: DateCapitalization = .none,
                          calendarIdentifier: String = "gregorian", among calendars: [CalendarIdentifier],
                          inLocaleIdentifier identifier: String) -> RelativeDateStyleFormatter? {
        let format = dateFormat
        guard let calendar = format.chosen(calendarIdentifier, calendars) else { return nil }
        return RelativeDateStyleFormatter(format: format, relative: relative, date: date, time: time, capitalization: capitalization,
                                             calendar: calendar, locale: identifier)
    }
}

/// Formats a moment with a date style that says "today", "yesterday" or "tomorrow" where it can ("yesterday, 10:30"), as
/// ICU4C's relative date styles (UDAT_FULL_RELATIVE, ...). Made by `formatter(date:time:...)`.
public struct RelativeDateStyleFormatter: Sendable {
    /// The date style alone, the time style alone, and the glue of the date style (nil where there is none).
    let dateFormatter: DatePatternFormatter?, timeFormatter: DatePatternFormatter?
    let glue: String?
    /// The texts of the days -2 to 3 from today (only -2 to 2 are in CLDR): "the day before yesterday" ... .
    let days: [Int: String]
    let capitalization: DateCapitalization
    let format: DateFormat, calendar: CalendarIdentifier, locale: String
    /// With a date and a time style: the formatter of the joined pattern for each day that has a text, and for the
    /// others; made once (S2, 2026-11-24: a formatter was made from the joined pattern for every moment).
    let joined: Joined?

    final class Joined: @unchecked Sendable {
        let byDay: [Int: DatePatternFormatter]
        let otherDays: DatePatternFormatter
        init(byDay: [Int: DatePatternFormatter], otherDays: DatePatternFormatter) { (self.byDay, self.otherDays) = (byDay, otherDays) }
    }

    init?(format: DateFormat, relative: UnsafePointer<UInt8>, date: DateStyle?, time: DateStyle?, capitalization: DateCapitalization,
          calendar: CalendarIdentifier, locale: String) {
        guard date != nil || time != nil else { return nil }
        (self.format, self.calendar, self.locale, self.capitalization) = (format, calendar, locale, capitalization)
        dateFormatter = date.flatMap { format.resolve($0, nil, nil, calendar, locale) }
        timeFormatter = time.flatMap { format.resolve(nil, $0, nil, calendar, locale) }
        // No formatter for a style that was asked for (a calendar with no patterns): no formatter at all, instead of a
        // trap in `format` (the code review of 2026-11-29).
        guard date == nil || dateFormatter != nil, time == nil || timeFormatter != nil else { return nil }
        if let date, time != nil {
            // DateTimePatterns 9 to 12 of the Gregorian calendar (set 2 of dates/patterns, calendar 1).
            glue = format.resolve(nil, nil, nil, calendar, locale, choose: { patterns, start, _, _, _ in
                patterns.text(from: start, group: 1 << 8 | 2, item: date.rawValue, kind: "dates/patterns")
                    .map { String($0.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)[0]) } ?? "{1} {0}"
            })?.pattern
        } else {
            glue = nil
        }
        // fields/day/relative of the locale and its parents, long width (DataBuild/kind_relative_dates.py: field 7).
        let table = TableReader(table: relative, locales: format.locales, kind: 17, name: "dates/relative")
        let start = LocaleStart(table: table, kind: "dates/relative", identifier: locale).start
        var days: [Int: String] = [:]
        for offset in -2...3 {
            if let found = table.find(from: start, key: 7 << 16 | (4 + offset)) { days[offset] = table.string(found.reference) }
        }
        self.days = days
        if let dateFormatter, let timeFormatter, let glue {
            func make(_ day: String) -> DatePatternFormatter {
                RelativeDateStyleFormatter.joinedFormatter(day, dateFormatter, timeFormatter, glue, capitalization, locale)
            }
            joined = Joined(byDay: days.mapValues(make), otherDays: make(""))
        } else {
            joined = nil
        }
    }

    /// The formatter of a date and a time joined by the glue, with the text of the day ("" for none) in the place of
    /// the date pattern, quoted; the capital on the day's text where it starts the result, else on the date's first
    /// field. The fields keep the numbering systems of both styles.
    static func joinedFormatter(_ day: String, _ dateFormatter: DatePatternFormatter, _ timeFormatter: DatePatternFormatter, _ glue: String,
                                _ capitalization: DateCapitalization, _ locale: String) -> DatePatternFormatter {
        var relativeDay = day
        var context = capitalization
        if !relativeDay.isEmpty, glue.hasPrefix("{1}") {
            // At the start of a sentence; in a list or menu or alone as the locale's contextTransforms/relative say.
            let flags = dateFormatter.relativeCapitalization
            if capitalization == .beginningOfSentence || (capitalization == .uiListOrMenu && flags & 1 != 0) || (capitalization == .standalone && flags & 2 != 0) {
                relativeDay = DatePatternFormatter.titlecased(relativeDay, language: locale)
            }
            context = .none
        }
        var formatter = dateFormatter
        formatter.capitalization = context
        let date = relativeDay.isEmpty ? dateFormatter.pattern : "'" + relativeDay.split(separator: "'", omittingEmptySubsequences: false).joined(separator: "''") + "'"
        return formatter.replacingPattern(icuSimpleFormat(glue, [timeFormatter.pattern, date]), adding: timeFormatter.fieldDigits)
    }

    /// The text of a point in time in a zone, with "now" for the day difference (ICU4C takes the clock).
    public func format(secondsSince1970 seconds: Double, in zone: TimeZoneRules, now: Double) -> String {
        func localDay(_ value: Double) -> Int {
            let pinned = DatePatternFormatter.pinned(value)
            return Int(((pinned + Double(zone.totalOffset(atSecondsSince1970: pinned))) / 86_400).rounded(.down))
        }
        let dayOffset = localDay(seconds) - localDay(now)
        if let joined { return (joined.byDay[dayOffset] ?? joined.otherDays).format(secondsSince1970: seconds, in: zone) }
        var relativeDay = days[dayOffset] ?? ""
        let datePattern = dateFormatter?.pattern
        let timePattern = timeFormatter?.pattern
        // The capital: on the relative text where it starts the result; else the date format capitalizes its first field.
        var context = capitalization
        if !relativeDay.isEmpty, datePattern != nil, timePattern == nil || glue == nil || glue!.hasPrefix("{1}") {
            // At the start of a sentence; in a list or menu or alone as the locale's contextTransforms/relative say.
            let flags = dateFormatter?.relativeCapitalization ?? 0
            if capitalization == .beginningOfSentence || (capitalization == .uiListOrMenu && flags & 1 != 0) || (capitalization == .standalone && flags & 2 != 0) {
                relativeDay = DatePatternFormatter.titlecased(relativeDay, language: locale)
            }
            context = .none
        }
        // The capitalization for this call as a parameter (the code review of 2026-12-02: setting it on a copy of the
        // formatter makes a new state since overnight T3).
        guard datePattern != nil, let dateFormatter else {
            let formatter = timeFormatter!
            let (fields, zoneContext) = formatter.fields(secondsSince1970: seconds, in: zone)
            return formatter.format(fields, zoneContext, zone: zone, capitalization: context)
        }
        // A date style alone (with a time style, `joined` has the formatters).
        guard relativeDay.isEmpty else { return relativeDay }
        let (fields, zoneContext) = dateFormatter.fields(secondsSince1970: seconds, in: zone)
        return dateFormatter.format(fields, zoneContext, zone: zone, capitalization: context)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension RelativeDateStyleFormatter {
    /// A formatter of the relative date style with an optional time style, in a calendar among those that the code
    /// names and a locale that is known only at run time. nil: the calendar is none of them.
    @_alwaysEmitIntoClient
    public init?(date: DateStyle?, time: DateStyle? = nil, capitalization: DateCapitalization = .none, calendarIdentifier: String = "gregorian", among calendars: [CalendarIdentifier], locale: String) {
        guard let made = RelativeDateStyleFormat.tables.formatter(date: date, time: time, capitalization: capitalization, calendarIdentifier: calendarIdentifier, among: calendars, inLocaleIdentifier: locale) else { return nil }
        self = made
    }
}

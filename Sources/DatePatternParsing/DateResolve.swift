// The fields of a parse as a point in time (overnight T22, decision 229): the time of day as ICU4C's non-lenient
// Calendar takes it (am and pm, the day periods' middle, the ranges of the hours), and the day by the formatter's
// calendar function: the day whose fields are the text's, found by a search over the days (an impossible date has none).

import CData
import Core
import DatePatterns

extension DateParse {
    /// The fields of the calendar at noon of a day (days since 1970-01-01).
    func calendarFields(_ day: Int) -> icu4s_date_fields {
        var fields = icu4s_date_fields()
        rules.calendarFunction(Double(day) * 86_400 + 43_200, 0, &fields)
        return fields
    }

    /// The first day whose key is at least `target` (keys grow with the days); nil if none. `guess`: a day near it,
    /// for a window of ±800 days that grows when the day is not in it.
    func firstDay(atLeast target: Int, _ key: (icu4s_date_fields) -> Int, guess: Int? = nil) -> Int? {
        // About ±800,000 years (±68,000 in the Chinese calendars, whose months the arithmetic keeps only so far).
        let limit = rules.isChinese ? 25_000_000 : 300_000_000
        var low = -limit, high = limit
        if let guess, abs(guess) < limit - 1600 {
            var span = 800
            while span < limit {
                let (a, b) = (max(-limit, guess - span), min(limit, guess + span))
                if key(calendarFields(a)) < target && key(calendarFields(b)) >= target { (low, high) = (a, b); break }
                span *= 8
            }
        }
        guard key(calendarFields(high)) >= target else { return nil }
        while low < high {
            let middle = low + (high - low) / 2
            if key(calendarFields(middle)) >= target { high = middle } else { low = middle + 1 }
        }
        return low
    }

    /// The day of the text's date (days since 1970), or nil: no year, no month and day (or day of the year), or no
    /// such date in the calendar.
    func resolveDay() -> Int? {
        let unset = DateParseFields.unset
        var key: (icu4s_date_fields) -> Int
        var target: Int
        let era = fields.era != unset ? fields.era : rules.defaultEra
        // A Chinese era (cycle) as a number is 1 at least (ICU4C's minimum of ERA there).
        if rules.isChinese && fields.era != unset && fields.era < 1 { return nil }
        if fields.relatedYear != unset {
            (key, target) = ({ Int($0.relatedYear) }, fields.relatedYear)
        } else if fields.extendedYear != unset {
            (key, target) = ({ Int($0.extendedYear) }, fields.extendedYear)
        } else if fields.year != unset && era == rules.reference.era && !rules.isChinese {
            // A year of the era of 2026: its extended year from that day's (no search over the eras).
            guard fields.year >= rules.minYear else { return nil }
            (key, target) = ({ Int($0.extendedYear) }, rules.reference.extendedYear + fields.year - rules.reference.year)
        } else if fields.year != unset {
            // The year of an era in ICU4C's range of YEAR (non-lenient Calendar).
            guard fields.year >= rules.minYear, !rules.isChinese || fields.year <= 60 else { return nil }
            // The extended year of the era's year: eras grow with the days; in an era its years grow or shrink (BC).
            guard let inEra = firstDay(atLeast: era, { Int($0.era) }) else { return nil }
            let first = calendarFields(inEra)
            guard Int(first.era) == era else { return nil }
            let later = calendarFields(inEra + 800)
            let direction = Int(later.era) == era && later.year < first.year ? -1 : 1
            (key, target) = ({ Int($0.extendedYear) }, Int(first.extendedYear) + direction * (fields.year - Int(first.year)))
        } else {
            return nil
        }
        // A guess from the extended (or related) year and the calendar's mean year: the year's first days.
        let guess = 20_454 + Int(Double(target - (fields.relatedYear != unset ? 2025 : rules.reference.extendedYear)) * rules.yearLength)
        guard let yearStart = firstDay(atLeast: target, key, guess: guess), key(calendarFields(yearStart)) == target else { return nil }
        // A year of an era is the era's first year plus the year, as ICU4C's Calendar: the day need not be in the era
        // (year 1 of Reiwa in January is 2019-01, before the era began). A year that the related or the extended year
        // fixes has to be the text's year in its era too (a Chinese year's name in its cycle).
        let yearOfEra = fields.relatedYear == unset && fields.extendedYear == unset
        func matches(_ f: icu4s_date_fields) -> Bool {
            guard key(f) == target else { return false }
            if !yearOfEra && fields.year != unset && Int(f.year) != fields.year { return false }
            if !yearOfEra && fields.era != unset && Int(f.era) != fields.era { return false }
            return true
        }
        if fields.dayOfYear != unset && fields.monthNumber == unset && fields.monthName == unset {
            guard fields.dayOfYear >= 1 else { return nil }
            let candidate = yearStart + fields.dayOfYear - Int(calendarFields(yearStart).dayOfYear)
            let f = calendarFields(candidate)
            return matches(f) && Int(f.dayOfYear) == fields.dayOfYear && (fields.day == unset || Int(f.day) == fields.day) ? candidate : nil
        }
        guard fields.day != unset, fields.monthNumber != unset || fields.monthName != unset else { return nil }
        // The months of the year in turn, from the year's first day.
        var monthStart = yearStart - (Int(calendarFields(yearStart).day) - 1)
        for _ in 0..<15 {
            let f = calendarFields(max(monthStart, yearStart))
            if key(f) > target { return nil }
            let isMonth = fields.monthName != unset
                ? Int(f.monthName >= 0 ? f.monthName : f.month - 1) == fields.monthName
                : Int(f.month) == fields.monthNumber
            if isMonth && (f.leapMonth != 0) == fields.isLeapMonth {
                let candidate = monthStart + fields.day - 1
                let g = calendarFields(candidate)
                if Int(g.day) == fields.day && g.month == f.month && g.leapMonth == f.leapMonth && matches(g)
                    && (fields.dayOfYear == unset || Int(g.dayOfYear) == fields.dayOfYear) {
                    return candidate
                }
                return nil
            }
            // The next month's first day: 32 days on is in the next month (no month has more than 31 days, and the
            // short ones (5 or 6 days) are followed by long ones), less its day.
            let next = monthStart + 32
            monthStart = next - (Int(calendarFields(next).day) - 1)
        }
        return nil
    }

    /// The time of day in milliseconds, as ICU4C's Calendar takes the fields: the hour of a 24-hour clock, or of a
    /// 12-hour one with am or pm (am when there is none), the day period's middle when there is no hour; nil for an
    /// hour out of range (non-lenient).
    func resolveTime() -> Int? {
        let unset = DateParseFields.unset
        var hourOfDay = fields.hourOfDay
        if hourOfDay == unset && fields.hour != unset {
            guard fields.hour >= 0 && fields.hour <= 11 else { return nil }
            hourOfDay = fields.hour + (fields.amPm == 1 ? 12 : 0)
        }
        var minute = fields.minute == unset ? 0 : fields.minute
        if fields.dayPeriod != unset, let middle = dayPeriodMiddle(fields.dayPeriod) {
            if hourOfDay == unset {
                hourOfDay = Int(middle)
                if fields.minute == unset { minute = middle - Double(Int(middle)) > 0 ? 30 : 0 }
            } else {
                // A 12-hour value with a day period: am or pm by the period's middle (SimpleDateFormat::parse).
                var hour = hourOfDay
                if fields.hourOfDay == unset, fields.amPm == unset { hour = fields.hour == 0 ? 12 : fields.hour }
                if !(hour == 0 || (13...23).contains(hour)) {
                    let current = Double(hour == 12 ? 0 : hour) + Double(minute) / 60
                    let ahead = current - middle
                    hourOfDay = (hour == 12 ? 0 : hour) + ((-6 <= ahead && ahead < 6) ? 0 : 12)
                }
            }
        }
        if hourOfDay == unset { hourOfDay = 0 }
        guard (0...23).contains(hourOfDay), (0...59).contains(minute) else { return nil }
        let second = fields.second == unset ? 0 : fields.second
        let millisecond = fields.millisecond == unset ? 0 : fields.millisecond
        guard (0...59).contains(second), (0...999).contains(millisecond) else { return nil }
        return ((hourOfDay * 60 + minute) * 60 + second) * 1000 + millisecond
    }

    /// The middle of a day period of the locale's rule (DayPeriodRules::getMidPointForDayPeriod): midnight 0, noon
    /// 12, else the middle of its hours.
    func dayPeriodMiddle(_ item: Int) -> Double? {
        if item == 2 { return 0 }
        if item == 3 { return 12 }
        guard let rule = rules.dayPeriodRule else { return nil }
        let hours = (0..<24).filter { Int(rule[2 + $0]) - 97 == item }
        guard let first = hours.first else { return nil }
        // A period over midnight (night: 21 to 6): from its first hour after a gap.
        var start = first
        if hours.count < 24, hours.contains(0), hours.contains(23) {
            start = hours.first { !hours.contains(($0 + 23) % 24) } ?? first
        }
        let end = start + hours.count
        let middle = Double(start + end) / 2
        return middle >= 24 ? middle - 24 : middle
    }
}

/// Reads a date and time as `DatePatternFormatter` writes it with the same pattern, calendar and locale: strictly, as
/// ICU4C's SimpleDateFormat with `setLenient(false)` (decision 219): the literals of the pattern as they are, the names
/// of the locale without regard to case, a number for each numeric field, an impossible date is no date, and a year of
/// 2 digits only with the window that the parser is given.
public struct DatePatternParser: Sendable {
    package let rules: DateParseRules

    @usableFromInline
    package init(_ formatter: DatePatternFormatter, twoDigitYearStart: Int?) {
        rules = DateParseRules(formatter, twoDigitYearStart: twoDigitYearStart)
    }

    /// The point in time of the whole text, in seconds since 1970-01-01 00:00 UTC: the date and time in the text, at
    /// the text's offset from UTC (a zone field read as an offset) or else at `offsetFromUTC` (seconds). Nil if the
    /// text is not a date of the pattern, if the pattern has no year, month and day (or day of the year), or if it
    /// has a field that the parser does not read yet (week fields, zone names, numbers written by rules).
    public func parse(_ text: String, offsetFromUTC: Int = 0) -> Double? {
        let units = Array(text.utf16)
        guard rules.isSupported else { return nil }
        var parse = DateParse(units, rules)
        guard parse.parse() == units.count, let day = parse.resolveDay(), let time = parse.resolveTime() else { return nil }
        let offset = parse.fields.offset == DateParseFields.unset ? offsetFromUTC : parse.fields.offset
        return Double(day) * 86_400 + Double(time) / 1000 - Double(offset)
    }
}

extension DateParseRules {
    /// ICU4C's parse from a position, for the comparisons and tests: whether it read something (the parse position,
    /// or the error index), and the fields.
    package func parse(_ text: String, from start: Int = 0) -> (success: Bool, end: Int, day: Int?, time: Int?, offset: Int?) {
        let units = Array(text.utf16)
        var parse = DateParse(units, self)
        let end = parse.parse(from: start)
        guard end >= 0 else { return (false, -end - 1, nil, nil, nil) }
        let offset = parse.fields.offset == DateParseFields.unset ? nil : parse.fields.offset
        return (true, end, parse.resolveDay(), parse.resolveTime(), offset)
    }
}

extension DatePatternParser {
    /// A parser of the dates that a pattern writes ("d. MMMM y, HH:mm") in a locale known at run time;
    /// `twoDigitYearStart`: the first year of the window of a year of 2 digits ("yy": 1950 reads "49" as 2049).
    @_alwaysEmitIntoClient
    public init(pattern: String, calendar: CalendarIdentifier, locale: String, twoDigitYearStart: Int? = nil) {
        self.init(DatePatternFormatter(pattern: pattern, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }

    /// A parser of the dates of the locale's date and time styles.
    @_alwaysEmitIntoClient
    public init(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, locale: String, twoDigitYearStart: Int? = nil) {
        self.init(DatePatternFormatter(date: date, time: time, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }

    /// A parser of the dates of the locale's date and time styles, in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, locale: LocaleIdentifier, twoDigitYearStart: Int? = nil) {
        self.init(DatePatternFormatter(date: date, time: time, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }

    /// A parser of the dates of a skeleton's pattern in the locale ("yMMMd").
    @_alwaysEmitIntoClient
    public init(skeleton: String, calendar: CalendarIdentifier, locale: String, twoDigitYearStart: Int? = nil) {
        self.init(DatePatternFormatter(skeleton: skeleton, calendar: calendar, locale: locale), twoDigitYearStart: twoDigitYearStart)
    }
}

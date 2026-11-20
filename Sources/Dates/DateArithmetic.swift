// Date arithmetic as ICU4X does it (decision 102): a duration added under the rules of ECMAScript Temporal, and the
// duration between 2 dates. A port of ICU4X's components/calendar/src/calendar_arithmetic.rs (version 2.4.0):
// `added` is NonISODateAdd, `until` is NonISODateUntil with NonISODateSurpasses, `balanced` is BalanceNonISODate.
// The calendars of the engines give no direct access to a month by its position in the year, so `YearShape` works
// it out from the first day of each month.

@_exported import CalendarCore
@_exported import CalendarSimple
@_exported import CalendarComplex

/// The months of one year of a calendar: where each starts, as day numbers.
struct YearShape {
    let year: Int32
    /// The first day of each month (in the order of the year), and after them the first day of the next year.
    let starts: [Int64]

    var monthCount: Int { starts.count - 1 }

    func daysInMonth(_ ordinal: Int) -> Int64 { starts[ordinal] - starts[ordinal - 1] }
}

/// The year shapes that one operation needs, kept while it runs.
final class YearShapes<C: CalendarProtocol> {
    let calendar: C
    private var known: [Int32: YearShape] = [:]

    init(_ calendar: C) { self.calendar = calendar }

    /// The year, or nil when it is out of the range of the calendar.
    func shape(_ year: Int32) -> YearShape? {
        if let shape = known[year] { return shape }
        // Every calendar of the engines has a month M01 that starts its year.
        guard let first = try? calendar.newDate(year: .extended(year), month: .new(1), day: 1),
              let next = try? calendar.newDate(year: .extended(year &+ 1), month: .new(1), day: 1) else { return nil }
        let end = calendar.toRataDie(next).dayNumber
        var starts: [Int64] = []
        var day = calendar.toRataDie(first).dayNumber
        while day < end {
            starts.append(day)
            day += Int64(calendar.daysInMonth(calendar.fromRataDie(RataDie(day))))
            // The month that this lands in starts on its day 1. (Only October 1582 of the Gregorian-based calendars needs
            // it: it has 31 days by number, as in Foundation and ICU, but 21 days from the change to the Gregorian calendar.)
            day -= Int64(calendar.dayOfMonth(calendar.fromRataDie(RataDie(day)))) - 1
        }
        starts.append(end)
        let shape = YearShape(year: year, starts: starts)
        known[year] = shape
        return shape
    }

    /// The month code of a month of a year (ICU4X's month_from_ordinal).
    func month(_ shape: YearShape, ordinal: Int) -> Month {
        calendar.monthInfo(calendar.fromRataDie(RataDie(shape.starts[ordinal - 1]))).month
    }

    /// The position of a month in a year (ICU4X's ordinal_from_month): a leap month that the year does not have is
    /// constrained (Adar for Adar I in the Hebrew calendar; the month of the same number in the Chinese and Dangi
    /// calendars) or is an error with `.reject`.
    func ordinal(_ shape: YearShape, of month: Month, _ overflow: Overflow) -> Int? {
        let codes = (1...shape.monthCount).map { self.month(shape, ordinal: $0) }
        if let found = codes.firstIndex(of: month) { return found + 1 }
        guard month.isLeap, overflow == .constrain else { return nil }
        return codes.firstIndex(of: PlainDate<C>.constrained(month, in: calendar)).map { $0 + 1 }
    }
}

/// A year, the position of a month in it, and a day, as Temporal's arithmetic has them.
struct YearMonthDay {
    var year: Int32
    var month: Int
    var day: Int64
    /// The day number of the date (not always the first day of the month plus the day: October 1582 has a gap).
    var dayNumber: Int64 = 0
}

extension YearShapes {
    /// BalanceNonISODate: months and days out of range are carried into the years and months around them. The days
    /// are counted as day numbers, which gives the same as Temporal's loop over the months.
    func balanced(year: Int32, month: Int64, day: Int64) -> YearMonthDay? {
        var year = year, month = month
        guard var shape = shape(year) else { return nil }
        while month <= 0 {
            year &-= 1
            guard let previous = self.shape(year) else { return nil }
            shape = previous
            month += Int64(shape.monthCount)
        }
        while month > Int64(shape.monthCount) {
            month -= Int64(shape.monthCount)
            year &+= 1
            guard let next = self.shape(year) else { return nil }
            shape = next
        }
        let dayNumber = shape.starts[Int(month) - 1] + day - 1
        guard RataDie.validRange.contains(RataDie(dayNumber)) else { return nil }
        let inner = calendar.fromRataDie(RataDie(dayNumber))
        return YearMonthDay(year: calendar.yearInfo(inner).extendedYear, month: Int(calendar.monthInfo(inner).ordinal),
                            day: Int64(calendar.dayOfMonth(inner)), dayNumber: dayNumber)
    }

}

// ICU4X's limits on a duration (GENEROUS_MAX_YEARS, _MONTHS, _DAYS): far larger than any range of dates, so that the
// arithmetic on them cannot overflow before the range of dates is checked.
private let generousYearRange: ClosedRange<Int64> = -1_040_000...1_040_000
private let generousMaxYears: Int64 = 2_080_000
private let generousMaxMonths: Int64 = generousMaxYears * 13
private let generousMaxDays: Int64 = generousMaxMonths * 31

extension PlainDate {
    /// The date after adding a duration, under the rules of ECMAScript Temporal (NonISODateAdd): first the years
    /// (the month kept by its code, constrained when the new year does not have it), then the months, with the day
    /// constrained to the end of that month, then the weeks and the days. `overflow` decides what happens to a day or
    /// a leap month that is out of range (`.reject`: an error).
    ///
    /// - Throws: `DateAddError`.
    public func added(_ duration: DateDuration, overflow: Overflow = .constrain) throws -> PlainDate<C> {
        guard Int64(duration.years) <= generousMaxYears, Int64(duration.months) <= generousMaxMonths,
              duration.days <= UInt64(generousMaxDays),
              Int64(duration.weeks) * 7 + Int64(clamping: duration.days) <= generousMaxDays else { throw DateAddError.overflow }
        let years = YearShapes(calendar)
        // 1. The year, and the month of the date in it by its code.
        let extended = Int64(extendedYear) + duration.signedYears
        guard generousYearRange.contains(extended), let y0 = years.shape(Int32(extended)) else { throw DateAddError.overflow }
        guard let m0 = years.ordinal(y0, of: month.month, overflow) else { throw DateAddError.monthNotInYear }
        // 2. The end of the month after the months are added, and the day constrained to it.
        guard let endOfMonth = years.balanced(year: y0.year, month: Int64(m0) + duration.signedMonths + 1, day: 0) else {
            throw DateAddError.overflow
        }
        var regulatedDay = Int64(day)
        if regulatedDay > endOfMonth.day {
            if overflow == .reject { throw DateAddError.invalidDay(max: UInt8(endOfMonth.day)) }
            regulatedDay = endOfMonth.day
        }
        // 3. The weeks and the days.
        guard let result = years.balanced(year: endOfMonth.year, month: Int64(endOfMonth.month),
                                          day: regulatedDay + 7 * duration.signedWeeks + duration.signedDays),
              RataDie.validRange.contains(RataDie(result.dayNumber)) else { throw DateAddError.overflow }
        return PlainDate.fromRataDie(RataDie(result.dayNumber), calendar: calendar)
    }

    /// The duration that, added to this date, gives `other` (Temporal's NonISODateUntil), with no part larger than
    /// `largestUnit`: with `.months`, from January 31 to March 1 is 1 month and 1 day. Note that
    /// `a.until(b)` is not always the negative of `b.until(a)`: the count starts at this date.
    public func until(_ other: PlainDate<C>, largestUnit: DateDurationUnit = .days) -> DateDuration {
        // Days and weeks: from the day numbers (ICU4X's fast path, the same result as the spec).
        let difference = other.rataDie.dayNumber - rataDie.dayNumber
        if largestUnit == .days { return .forDays(difference) }
        if largestUnit == .weeks { return .forWeeksAndDays(difference) }
        if other == self { return .zero }
        let sign: Int64 = other > self ? 1 : -1
        let years = YearShapes(calendar)
        let target = YearMonthDay(year: other.extendedYear, month: Int(other.month.ordinal), day: Int64(other.day))
        let baseYear = extendedYear, baseMonth = month.month, baseDay = Int64(day)

        /// NonISODateSurpasses: whether this date plus the duration goes beyond `other` in the direction of `sign`.
        func surpasses(_ y: Int64, _ m: Int64, _ w: Int64, _ d: Int64) -> Bool {
            let y0 = Int32(clamping: Int64(baseYear) + y)
            if surpassesByCode(sign, y0, baseMonth, baseDay, other) { return true }
            guard let shape = years.shape(y0), let m0 = years.ordinal(shape, of: baseMonth, .constrain),
                  let monthsAdded = years.balanced(year: y0, month: Int64(m0) + m, day: 1) else { return true }
            if surpassesByOrdinal(sign, monthsAdded.year, monthsAdded.month, baseDay, target) { return true }
            if w == 0 && d == 0 { return false }
            guard let endOfMonth = years.balanced(year: monthsAdded.year, month: Int64(monthsAdded.month) + 1, day: 0) else { return true }
            let regulatedDay = baseDay < endOfMonth.day ? baseDay : endOfMonth.day
            guard let balanced = years.balanced(year: endOfMonth.year, month: Int64(endOfMonth.month), day: regulatedDay + 7 * w + d) else { return true }
            return surpassesByOrdinal(sign, balanced.year, balanced.month, balanced.day, target)
        }

        // A number of years that is sure not to go beyond `other`, so the search does not start at 1.
        let yearDifference = Int64(other.extendedYear) - Int64(baseYear)
        let minYears = yearDifference == 0 ? 0 : yearDifference - sign
        var y: Int64 = 0
        if largestUnit == .years {
            var candidate = minYears != 0 ? minYears : sign
            while !surpasses(candidate, 0, 0, 0) {
                y = candidate
                candidate += sign
            }
        }
        var m: Int64 = 0
        if largestUnit == .years || largestUnit == .months {
            // At least 12 months for each whole year: never more than the months between the dates.
            var candidate = largestUnit == .months && minYears != 0 ? 12 * minYears : sign
            while !surpasses(y, candidate, 0, 0) {
                m = candidate
                candidate += sign
            }
        }
        var d: Int64 = 0
        var candidate = sign
        while !surpasses(y, m, 0, candidate) {
            d = candidate
            candidate += sign
        }
        return .fromSigned(years: y, months: m, weeks: 0, days: d)
    }
}

/// CompareSurpasses with month codes: the year, then the month code in the order of codes (M05 < M05L < M06), then the day.
private func surpassesByCode<C: CalendarProtocol>(_ sign: Int64, _ year: Int32, _ month: Month, _ day: Int64, _ target: PlainDate<C>) -> Bool {
    let targetYear = target.extendedYear
    if year != targetYear { return sign * (Int64(year) - Int64(targetYear)) > 0 }
    let targetMonth = target.month.month
    if month != targetMonth { return sign > 0 ? month > targetMonth : month <= targetMonth }
    let targetDay = Int64(target.day)
    if day != targetDay { return sign * (day - targetDay) > 0 }
    return false
}

/// CompareSurpasses with the positions of the months in the year.
private func surpassesByOrdinal(_ sign: Int64, _ year: Int32, _ month: Int, _ day: Int64, _ target: YearMonthDay) -> Bool {
    if year != target.year { return sign * (Int64(year) - Int64(target.year)) > 0 }
    if month != target.month { return sign * Int64(month - target.month) > 0 }
    if day != target.day { return sign * (day - target.day) > 0 }
    return false
}

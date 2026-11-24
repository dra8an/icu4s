// Decision 103.
/// A day in one calendar system, with no time of day and no time zone, as ECMAScript Temporal's
/// PlainDate and ICU4X's `Date`. A value: nothing changes it in place. It is made from its fields at once, or from
/// a day number; it is "changed" only by making a new one (`added` and `until` are in the product `Dates`).
///
/// ```swift
/// let date = try PlainDate(year: 5784, month: .leap(5), day: 30, calendar: Hebrew())   // 30 Adar I 5784
/// date.converting(to: Gregorian())                                                      // 2024-03-10
/// ```
///
/// The type is generic over its calendar, so an app links only the calendars that it names.
public struct PlainDate<C: CalendarProtocol>: Sendable {
    /// The calendar-specific internal representation.
    package let inner: C.DateInner

    /// The calendar of this date.
    public let calendar: C

    package init(inner: C.DateInner, calendar: C) {
        self.inner = inner
        self.calendar = calendar
    }

    /// A date from its year, month and day, as Temporal's PlainDate.from. With `.constrain` (the default, as in
    /// Temporal) a field out of range is brought into range: a day after the end of the month is its last day, and a
    /// leap month that the year does not have is the month that ICU4X takes for it (Adar for Adar I in a Hebrew year
    /// with no leap month; the month of the same number in the Chinese and Dangi calendars). With `.reject` such a
    /// field is an error. A month that the calendar never has (`M13` in the Gregorian calendar), an era that it does
    /// not have, or a year out of range is always an error.
    ///
    /// - Throws: `DateNewError`.
    public init(year: YearInput, month: Month, day: UInt8, calendar: C, overflow: Overflow = .constrain) throws {
        self.calendar = calendar
        if overflow == .reject || day == 0 {
            self.inner = try calendar.newDate(year: year, month: month, day: day)
            return
        }
        // Constrain: the month first (a leap month that the year does not have), then the day.
        var month = month
        if month.isLeap, case .failure(DateNewError.monthNotInYear) = Result(catching: { try calendar.newDate(year: year, month: month, day: 1) }) {
            month = PlainDate.constrained(month, in: calendar)
        }
        do {
            self.inner = try calendar.newDate(year: year, month: month, day: day)
        } catch DateNewError.invalidDay(let max) {
            self.inner = try calendar.newDate(year: year, month: month, day: max)
        }
    }

    /// ICU4X's ConstrainMonthCode for a leap month that the year does not have: in the Hebrew calendar Adar I (M05L)
    /// is Adar (M06); in the Chinese and Dangi calendars a leap month is the month of the same number.
    package static func constrained(_ month: Month, in calendar: C) -> Month {
        guard month.isLeap else { return month }
        return C.calendarIdentifier == "hebrew" && month.number == 5 ? .new(6) : .new(month.number)
    }

    // MARK: - Fields

    /// The year: an era and a year, or a year of a cycle (Chinese, Dangi).
    public var year: YearInfo { calendar.yearInfo(inner) }

    /// The extended year: one number for all eras, for comparisons.
    public var extendedYear: Int32 { year.extendedYear }

    /// The month: its position in the year (ordinal) and its code (M05L for a leap month).
    public var month: MonthInfo { calendar.monthInfo(inner) }

    /// The day of the month, from 1.
    public var day: UInt8 { calendar.dayOfMonth(inner) }

    /// The day of the year, from 1.
    public var dayOfYear: UInt16 { calendar.dayOfYear(inner) }

    /// The day of the week.
    public var weekday: Weekday { Weekday.from(rataDie: rataDie) }

    /// The number of days in the month of this date.
    public var daysInMonth: UInt8 { calendar.daysInMonth(inner) }

    /// The number of days in the year of this date.
    public var daysInYear: UInt16 { calendar.daysInYear(inner) }

    /// The number of months in the year of this date.
    public var monthsInYear: UInt8 { calendar.monthsInYear(inner) }

    /// Whether the year of this date is a leap year.
    public var isInLeapYear: Bool { calendar.isInLeapYear(inner) }

    // MARK: - Day numbers and other calendars

    /// The day number (rata die) that all calendars share.
    public var rataDie: RataDie { calendar.toRataDie(inner) }

    /// The date of a day number.
    public static func fromRataDie(_ rd: RataDie, calendar: C) -> PlainDate<C> {
        PlainDate(inner: calendar.fromRataDie(rd), calendar: calendar)
    }

    /// The same day in another calendar.
    public func converting<T: CalendarProtocol>(to targetCalendar: T) -> PlainDate<T> {
        PlainDate<T>(inner: targetCalendar.fromRataDie(calendar.toRataDie(inner)), calendar: targetCalendar)
    }
}

/// What to do with a field out of range, when a date is made or a duration is added (Temporal's overflow option).
public enum Overflow: Sendable, Hashable {
    /// Bring the field into range (the default, as in Temporal): January 31 plus 1 month is February 28 or 29.
    case constrain
    /// Give an error.
    case reject
}

extension PlainDate: Equatable {
    public static func == (lhs: PlainDate<C>, rhs: PlainDate<C>) -> Bool { lhs.inner == rhs.inner }
}

extension PlainDate: Comparable {
    public static func < (lhs: PlainDate<C>, rhs: PlainDate<C>) -> Bool { lhs.inner < rhs.inner }
}

extension PlainDate: Hashable where C.DateInner: Hashable {
    public func hash(into hasher: inout Hasher) { inner.hash(into: &hasher) }
}

extension PlainDate: CustomStringConvertible {
    public var description: String { "\(C.calendarIdentifier): \(year.extendedYear)-\(month.code)-\(day)" }
}

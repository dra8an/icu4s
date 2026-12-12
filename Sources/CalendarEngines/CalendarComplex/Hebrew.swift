// Hebrew calendar — lunisolar calendar using civil month ordering (Tishrei = month 1).
//
// Ported from ICU4X components/calendar/src/cal/hebrew.rs (Unicode License).

import CalendarCore
import CalendarSimple

/// The Hebrew (Jewish) calendar.
///
/// A lunisolar calendar with 12 months in common years and 13 in leap years.
/// Uses civil month ordering where Tishrei is month 1.
///
/// Single era: `am` (Anno Mundi).
///
/// Months (civil order):
/// - Tishrei (M01, 30), Ḥešvan (M02, 29/30), Kislev (M03, 30/29), Tevet (M04, 29),
///   Shevat (M05, 30), Adar I (M05L, 30, leap only), Adar (M06, 29),
///   Nisan (M07, 30), Iyyar (M08, 29), Sivan (M09, 30), Tammuz (M10, 29),
///   Av (M11, 30), Elul (M12, 29)
public struct Hebrew: CalendarProtocol, Sendable {
    public static let calendarIdentifier = "hebrew"

    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}

    // The arithmetic is HebrewFast (decision 241): exact for the days whose R.D. fits an Int32 (about ±5.88 million
    // years), more than RataDie.validRange. A year beyond ±5,000,000 is refused, so that no date wraps around.
    private static let years: ClosedRange<Int32> = -5_000_000...5_000_000

    /// The month of HebrewFast (civil order: Adar I is 6 and Elul 13 in a leap year) for a slot of HebrewDateInner.
    private static func civil(_ slot: UInt8, _ year: Int32) -> UInt32 {
        slot <= 5 || HebrewFast.isLeapYear(year) ? UInt32(slot) : UInt32(slot) - 1
    }

    public func newDate(year: YearInput, month: Month, day: UInt8) throws -> HebrewDateInner {
        let extYear = try resolveYear(year)
        guard Self.years.contains(extYear) else { throw DateNewError.invalidYear }

        // Resolve month: handle leap month (M05L = Adar I)
        let civilMonth = try resolveCivilMonth(year: extYear, month: month)

        let maxDay = UInt8(HebrewFast.daysInMonth(Self.civil(civilMonth, extYear), yearLength: HebrewFast.daysInYear(extYear)))
        guard day >= 1, day <= maxDay else {
            throw DateNewError.invalidDay(max: maxDay)
        }

        return HebrewDateInner(year: extYear, month: civilMonth, day: day)
    }

    public func toRataDie(_ date: HebrewDateInner) -> RataDie {
        RataDie(Int64(HebrewFast.rataDie(year: date.year, month: Self.civil(date.month, date.year), day: UInt32(date.day))))
    }

    public func fromRataDie(_ rd: RataDie) -> HebrewDateInner {
        // A day outside the valid range (RataDie.validRange) is not a date of the engine; it is clamped, not trapped.
        let (year, month, day) = HebrewFast.date(Int32(clamping: rd.dayNumber))
        let slot = month <= 5 || HebrewFast.isLeapYear(year) ? UInt8(month) : UInt8(month) + 1
        return HebrewDateInner(year: year, month: slot, day: UInt8(day))
    }

    public func yearInfo(_ date: HebrewDateInner) -> YearInfo {
        .era(EraYear(
            era: "am",
            year: date.year,
            extendedYear: date.year,
            ambiguity: .centuryRequired
        ))
    }

    public func monthInfo(_ date: HebrewDateInner) -> MonthInfo {
        // The month of a date is ICU's slot (the numbering of the user's swift-foundation code): 1-5 are M01-M05, 6 is
        // Adar I (M05L, only in a leap year), 7 is Adar or Adar II (M06), 8-13 are M07-M12. Its position in the year
        // is the slot, but after Adar in a year with no leap month, where slot 6 is missing.
        let isLeap = HebrewFast.isLeapYear(date.year)
        let month: Month = date.month == 6 ? .leap(5) : .new(date.month <= 5 ? date.month : date.month - 1)
        let ordinal = isLeap || date.month <= 5 ? date.month : date.month - 1
        return MonthInfo(ordinal: ordinal, month: month)
    }

    public func dayOfMonth(_ date: HebrewDateInner) -> UInt8 {
        date.day
    }

    public func dayOfYear(_ date: HebrewDateInner) -> UInt16 {
        UInt16(HebrewFast.dayOfYear(year: date.year, month: Self.civil(date.month, date.year), day: UInt32(date.day)).dayOfYear)
    }

    public func daysInMonth(_ date: HebrewDateInner) -> UInt8 {
        UInt8(HebrewFast.daysInMonth(Self.civil(date.month, date.year), yearLength: HebrewFast.daysInYear(date.year)))
    }

    public func daysInYear(_ date: HebrewDateInner) -> UInt16 {
        UInt16(HebrewFast.daysInYear(date.year))
    }

    public func monthsInYear(_ date: HebrewDateInner) -> UInt8 {
        HebrewFast.isLeapYear(date.year) ? 13 : 12
    }

    public func isInLeapYear(_ date: HebrewDateInner) -> Bool {
        HebrewFast.isLeapYear(date.year)
    }

    // MARK: - Private Helpers

    private func resolveYear(_ input: YearInput) throws -> Int32 {
        switch input {
        case .extended(let y):
            return y
        case .eraYear(let era, let year):
            switch era {
            case "am":
                return year
            default:
                throw DateNewError.invalidEra
            }
        }
    }

    /// The slot of ICU's numbering (see monthInfo) for a month code.
    private func resolveCivilMonth(year: Int32, month: Month) throws -> UInt8 {
        if month.isLeap {
            // Only M05L (Adar I), and only in a leap year.
            guard month.number == 5 else { throw DateNewError.monthNotInCalendar }
            guard HebrewFast.isLeapYear(year) else { throw DateNewError.monthNotInYear }
            return 6
        }
        guard month.number >= 1, month.number <= 12 else { throw DateNewError.monthNotInCalendar }
        return month.number <= 5 ? month.number : month.number + 1
    }
}

// MARK: - HebrewDateInner

/// Internal representation of a Hebrew calendar date.
///
/// Uses civil month ordering (Tishrei = 1).
public struct HebrewDateInner: Equatable, Comparable, Hashable, Sendable {
    let year: Int32
    /// Civil month (1-based, Tishrei=1). 13 months in leap years.
    let month: UInt8
    let day: UInt8

    public static func < (lhs: HebrewDateInner, rhs: HebrewDateInner) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

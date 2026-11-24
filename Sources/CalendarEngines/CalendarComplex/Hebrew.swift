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

    public func newDate(year: YearInput, month: Month, day: UInt8) throws -> HebrewDateInner {
        let extYear = try resolveYear(year)
        let monthCount = HebrewArithmetic.monthsInYear(extYear)

        // Resolve month: handle leap month (M05L = Adar I)
        let civilMonth = try resolveCivilMonth(year: extYear, month: month, monthCount: monthCount)

        let maxDay = HebrewArithmetic.daysInCivilMonth(year: extYear, civilMonth: civilMonth)
        guard day >= 1, day <= maxDay else {
            throw DateNewError.invalidDay(max: maxDay)
        }

        return HebrewDateInner(year: extYear, month: civilMonth, day: day)
    }

    public func toRataDie(_ date: HebrewDateInner) -> RataDie {
        // A date of the engine has a month of its year, so the month has a biblical number (nil: civil month 6, Adar I,
        // in a year with no leap month).
        let biblical = HebrewArithmetic.civilToBiblical(year: date.year, civilMonth: date.month)!
        return RataDie(HebrewArithmetic.fixedFromHebrew(year: date.year, month: biblical, day: date.day))
    }

    public func fromRataDie(_ rd: RataDie) -> HebrewDateInner {
        let (year, biblicalMonth, day) = HebrewArithmetic.hebrewFromFixed(rd.dayNumber)
        let civilMonth = HebrewArithmetic.biblicalToCivil(year: year, biblicalMonth: biblicalMonth)
        return HebrewDateInner(year: year, month: civilMonth, day: day)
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
        let isLeap = HebrewArithmetic.isLeapYear(date.year)
        let month: Month = date.month == 6 ? .leap(5) : .new(date.month <= 5 ? date.month : date.month - 1)
        let ordinal = isLeap || date.month <= 5 ? date.month : date.month - 1
        return MonthInfo(ordinal: ordinal, month: month)
    }

    public func dayOfMonth(_ date: HebrewDateInner) -> UInt8 {
        date.day
    }

    public func dayOfYear(_ date: HebrewDateInner) -> UInt16 {
        HebrewArithmetic.daysPrecedingCivilMonth(year: date.year, civilMonth: date.month)
            + UInt16(date.day)
    }

    public func daysInMonth(_ date: HebrewDateInner) -> UInt8 {
        HebrewArithmetic.daysInCivilMonth(year: date.year, civilMonth: date.month)
    }

    public func daysInYear(_ date: HebrewDateInner) -> UInt16 {
        HebrewArithmetic.daysInYear(date.year)
    }

    public func monthsInYear(_ date: HebrewDateInner) -> UInt8 {
        HebrewArithmetic.monthsInYear(date.year)
    }

    public func isInLeapYear(_ date: HebrewDateInner) -> Bool {
        HebrewArithmetic.isLeapYear(date.year)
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
    private func resolveCivilMonth(year: Int32, month: Month, monthCount: UInt8) throws -> UInt8 {
        if month.isLeap {
            // Only M05L (Adar I), and only in a leap year.
            guard month.number == 5 else { throw DateNewError.monthNotInCalendar }
            guard HebrewArithmetic.isLeapYear(year) else { throw DateNewError.monthNotInYear }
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

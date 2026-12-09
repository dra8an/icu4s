// The Chinese, Korean (Dangi) and Vietnamese calendars on the user's swift-foundation work
// (Upstream/ChineseRules.swift, taken unchanged by Scripts/sync-calendars.py; decision 104): the baked tables of
// 1901–2100, made from ICU, and outside them the month rules over the astronomy, as ICU4C. This file only fits that
// code to the protocol of the engines. The extended year is the related ISO year (2023 for the year that starts in
// January 2023), as in ICU4X; the year of the 60-year cycle is the same for all three (ISO 4 is year 1).

import CalendarCore
internal import Synchronization

/// A variant of the Chinese calendar.
public protocol EastAsianVariant: Sendable {
    /// The CLDR identifier of the variant's calendar: "chinese", "dangi" or "vietnamese".
    static var calendarIdentifier: String { get }
}

/// The Chinese variant (CLDR "chinese").
public enum China: EastAsianVariant {
    /// "chinese".
    public static let calendarIdentifier = "chinese"
}
/// The Korean variant, Dangi (CLDR "dangi").
public enum Korea: EastAsianVariant {
    /// "dangi".
    public static let calendarIdentifier = "dangi"
}
/// The Vietnamese variant (CLDR "vietnamese").
public enum Vietnam: EastAsianVariant {
    /// "vietnamese".
    public static let calendarIdentifier = "vietnamese"
}

/// A date of a Chinese-family calendar: its year (with the lengths of its months), the position of the month in the
/// year, and the day.
public struct ChineseDateInner: Comparable, Hashable, Sendable {
    let relatedISOYear: Int
    let ordinal: Int
    let day: Int
    let year: _ChineseYear

    public static func == (lhs: ChineseDateInner, rhs: ChineseDateInner) -> Bool {
        (lhs.relatedISOYear, lhs.ordinal, lhs.day) == (rhs.relatedISOYear, rhs.ordinal, rhs.day)
    }

    public static func < (lhs: ChineseDateInner, rhs: ChineseDateInner) -> Bool {
        (lhs.relatedISOYear, lhs.ordinal, lhs.day) < (rhs.relatedISOYear, rhs.ordinal, rhs.day)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(relatedISOYear)
        hasher.combine(ordinal)
        hasher.combine(day)
    }
}

/// A lunisolar calendar of the Chinese family, for one variant: use `Chinese`, `Dangi` or `Vietnamese`. The years 1901 to
/// 2100 come from tables made from ICU, the others from the month rules over the astronomy, as in ICU4C. The extended
/// year is the related ISO year (2023 for the year that starts in January 2023), as in ICU4X.
public struct ChineseCalendar<V: EastAsianVariant>: CalendarProtocol, Sendable {
    public static var calendarIdentifier: String { V.calendarIdentifier }

    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}

    private var variant: ChineseCalendarVariant {
        switch V.calendarIdentifier {
        case "dangi": return .dangi
        case "vietnamese": return .vietnamese
        default: return .chinese
        }
    }

    private func year(_ relatedISOYear: Int) -> _ChineseYear {
        ChineseYearCache.shared.year(relatedISOYear, variant)
    }

    public func newDate(year input: YearInput, month: Month, day: UInt8) throws -> ChineseDateInner {
        guard case .extended(let related) = input else { throw DateNewError.invalidEra }
        guard abs(Int(related)) < 1_000_000 else { throw DateNewError.invalidYear }
        let year = year(Int(related))
        guard (1...12).contains(month.number) else { throw DateNewError.monthNotInCalendar }
        guard let ordinal = year.ordinal(month: Int(month.number), isLeap: month.isLeap) else { throw DateNewError.monthNotInYear }
        let length = year.monthLength(ordinal: ordinal)
        guard day >= 1, Int(day) <= length else { throw DateNewError.invalidDay(max: UInt8(length)) }
        return ChineseDateInner(relatedISOYear: Int(related), ordinal: ordinal, day: Int(day), year: year)
    }

    public func toRataDie(_ date: ChineseDateInner) -> RataDie {
        RataDie(Int64(date.year.monthStartRataDie(ordinal: date.ordinal) + date.day - 1))
    }

    public func fromRataDie(_ rd: RataDie) -> ChineseDateInner {
        let day = Int(rd.dayNumber)
        var related = _CalendarAstronomy.gregorianYear(ofRataDie: day)
        var year = year(related)
        while day < year.newYearRataDie { related -= 1; year = self.year(related) }
        while day >= year.endRataDie { related += 1; year = self.year(related) }
        if let found = year.ordinalAndDay(rataDie: day) {
            return ChineseDateInner(relatedISOYear: related, ordinal: found.ordinal, day: found.day, year: year)
        }
        // Far from the present (about 248,000 years out, decision 107) the astronomy's years do not meet: a day can
        // fall between one year's end and the next New Year. It gets the previous year's last day, an approximation
        // as ICU4X's far years, rather than a trap.
        related -= 1
        year = self.year(related)
        let last = Int(year.monthCount)
        return ChineseDateInner(relatedISOYear: related, ordinal: last, day: year.monthLength(ordinal: last), year: year)
    }

    public func yearInfo(_ date: ChineseDateInner) -> YearInfo {
        var position = (Int64(date.relatedISOYear) - 4) % 60
        if position < 0 { position += 60 }
        return .cyclic(CyclicYear(yearOfCycle: UInt8(position + 1), relatedIso: Int32(date.relatedISOYear)))
    }

    public func monthInfo(_ date: ChineseDateInner) -> MonthInfo {
        let label = date.year.monthLabel(ordinal: date.ordinal)
        return MonthInfo(ordinal: UInt8(date.ordinal), month: label.isLeap ? .leap(UInt8(label.month)) : .new(UInt8(label.month)))
    }

    public func dayOfMonth(_ date: ChineseDateInner) -> UInt8 { UInt8(date.day) }

    public func dayOfYear(_ date: ChineseDateInner) -> UInt16 {
        UInt16(date.year.monthStartRataDie(ordinal: date.ordinal) - date.year.newYearRataDie + date.day)
    }

    public func daysInMonth(_ date: ChineseDateInner) -> UInt8 { UInt8(date.year.monthLength(ordinal: date.ordinal)) }

    public func daysInYear(_ date: ChineseDateInner) -> UInt16 { UInt16(date.year.daysInYear) }

    public func monthsInYear(_ date: ChineseDateInner) -> UInt8 { date.year.monthCount }

    public func isInLeapYear(_ date: ChineseDateInner) -> Bool { date.year.leapOrdinal != nil }
}

/// The Chinese calendar (CLDR "chinese").
public typealias Chinese = ChineseCalendar<China>
/// The Korean calendar, Dangi (CLDR "dangi").
public typealias Dangi = ChineseCalendar<Korea>
/// The Vietnamese calendar (CLDR "vietnamese").
public typealias Vietnamese = ChineseCalendar<Vietnam>

extension _ChineseYear: Hashable {
    static func == (lhs: _ChineseYear, rhs: _ChineseYear) -> Bool { lhs.relatedISOYear == rhs.relatedISOYear && lhs.newYearRataDie == rhs.newYearRataDie }
    func hash(into hasher: inout Hasher) { hasher.combine(relatedISOYear); hasher.combine(newYearRataDie) }
}

/// The years that were computed outside the baked tables (by the astronomy, which is slow), kept for later calls.
/// The user's code does not cache them (its note: "Add it if out-of-range performance ever becomes a real
/// bottleneck"); this cache is part of the adapter, not of that code.
final class ChineseYearCache: Sendable {
    static let shared = ChineseYearCache()
    private let state = Mutex<(years: [Int: _ChineseYear], order: [Int])>(([:], []))

    func year(_ related: Int, _ variant: ChineseCalendarVariant) -> _ChineseYear {
        let inTable = related >= _CalendarChinese.firstTableYear && related < _CalendarChinese.firstTableYear + 200
        if inTable { return _CalendarChinese.year(relatedISOYear: related, variant) }
        let key = related * 4 + (variant == .chinese ? 0 : variant == .dangi ? 1 : 2)
        if let found = state.withLock({ $0.years[key] }) { return found }
        let year = _CalendarChinese.year(relatedISOYear: related, variant)
        state.withLock { state in
            state.years[key] = year
            state.order.append(key)
            if state.order.count > 256 { state.years[state.order.removeFirst()] = nil }
        }
        return year
    }
}

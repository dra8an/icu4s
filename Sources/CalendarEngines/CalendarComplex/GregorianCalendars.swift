// The Gregorian calendar and the calendars built on it (ISO 8601, Buddhist, ROC) on the user's swift-foundation work
// (Upstream/Gregorian.swift, taken unchanged by Scripts/sync-calendars.py; decisions 104, 105): as Foundation and ICU,
// the Julian calendar before 15 October 1582 (Julian day 2299161), not ICU4X's proleptic Gregorian calendar. This
// file only fits that code to the protocol of the engines; the era codes and the extended years are those that the
// engines had: the Gregorian year (0 is 1 BCE), the Buddhist year (the Gregorian year + 543), the ROC year (- 1911).

import CalendarCore

/// A date of a Gregorian-based calendar: the Gregorian (or, before the change, Julian) year, the month and the day.
public struct GregorianDateInner: Equatable, Comparable, Hashable, Sendable {
    let year: Int32
    let month: UInt8
    let day: UInt8

    public static func < (lhs: GregorianDateInner, rhs: GregorianDateInner) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

private let upstream = _CalendarGregorian()
/// The Julian day of the rata die 0 (the day before 1 January 1, Gregorian).
private let julianDayOfRataDieZero = 1_721_425

/// What the 4 calendars share; each adds its offset to the year and its eras.
protocol GregorianBased: CalendarProtocol where DateInner == GregorianDateInner {
    /// The calendar's extended year minus the Gregorian year.
    static var yearOffset: Int32 { get }
    func eraYear(_ extendedYear: Int32) -> EraYear
    func extendedYear(era: String, year: Int32) -> Int32?
    /// The era of a date: by default that of its year; the Japanese eras start in the middle of a year.
    func eraYear(of date: GregorianDateInner) -> EraYear
}

extension GregorianBased {
    public func newDate(year: YearInput, month: Month, day: UInt8) throws -> GregorianDateInner {
        let extended: Int32
        switch year {
        case .extended(let value): extended = value
        case .eraYear(let era, let value):
            guard let found = extendedYear(era: era, year: value) else { throw DateNewError.invalidEra }
            extended = found
        }
        let gregorianYear = Int64(extended) - Int64(Self.yearOffset)
        guard abs(gregorianYear) < 1_000_000 else { throw DateNewError.invalidYear }
        guard !month.isLeap, (1...12).contains(month.number) else { throw DateNewError.monthNotInCalendar }
        let length = upstream.numberOfDaysInMonth(Int(month.number), year: Int(gregorianYear))
        guard day >= 1, Int(day) <= length else { throw DateNewError.invalidDay(max: UInt8(length)) }
        return GregorianDateInner(year: Int32(gregorianYear), month: month.number, day: day)
    }

    /// As Foundation: the Julian day of the date in the Gregorian calendar, or in the Julian calendar when that is
    /// before the change (_CalendarGregorian.date(from:)).
    public func toRataDie(_ date: GregorianDateInner) -> RataDie {
        var julianDay = (try? upstream.julianDay(ofDay: Int(date.day), month: Int(date.month), year: Int(date.year))) ?? 0
        if julianDay < upstream.julianCutoverDay {
            julianDay = (try? upstream.julianDay(ofDay: Int(date.day), month: Int(date.month), year: Int(date.year), useJulianReference: true)) ?? 0
        }
        return RataDie(Int64(julianDay - julianDayOfRataDieZero))
    }

    public func fromRataDie(_ rd: RataDie) -> GregorianDateInner {
        let julianDay = Int(rd.dayNumber) + julianDayOfRataDieZero
        let f = _CalendarGregorian.yearMonthDayFromJulianDay(julianDay, useJulianRef: julianDay < upstream.julianCutoverDay)
        return GregorianDateInner(year: Int32(f.year), month: UInt8(f.month), day: UInt8(f.day))
    }

    func eraYear(of date: GregorianDateInner) -> EraYear { eraYear(date.year + Self.yearOffset) }

    public func yearInfo(_ date: GregorianDateInner) -> YearInfo { .era(eraYear(of: date)) }

    public func monthInfo(_ date: GregorianDateInner) -> MonthInfo { MonthInfo(ordinal: date.month, month: .new(date.month)) }

    public func dayOfMonth(_ date: GregorianDateInner) -> UInt8 { date.day }

    public func dayOfYear(_ date: GregorianDateInner) -> UInt16 {
        let first = toRataDie(GregorianDateInner(year: date.year, month: 1, day: 1))
        return UInt16(toRataDie(date).dayNumber - first.dayNumber + 1)
    }

    public func daysInMonth(_ date: GregorianDateInner) -> UInt8 {
        UInt8(upstream.numberOfDaysInMonth(Int(date.month), year: Int(date.year)))
    }

    public func daysInYear(_ date: GregorianDateInner) -> UInt16 {
        let first = toRataDie(GregorianDateInner(year: date.year, month: 1, day: 1))
        let next = toRataDie(GregorianDateInner(year: date.year + 1, month: 1, day: 1))
        return UInt16(next.dayNumber - first.dayNumber)
    }

    public func monthsInYear(_ date: GregorianDateInner) -> UInt8 { 12 }

    public func isInLeapYear(_ date: GregorianDateInner) -> Bool { upstream.gregorianYearIsLeap(Int(date.year)) }
}

private func gregorianAmbiguity(_ extendedYear: Int32) -> YearAmbiguity {
    switch extendedYear {
    case ...999: return .eraAndCenturyRequired
    case 1000...1949: return .centuryRequired
    case 1950...2049: return .unambiguous
    default: return .centuryRequired
    }
}

/// The Gregorian calendar as ICU4C has it (CLDR "gregorian"): the Julian calendar before 15 October 1582 and the
/// Gregorian rules from that day, in the eras "ce" and "bce" ("ad" and "bc" are taken too).
public struct Gregorian: GregorianBased, Sendable {
    public static let calendarIdentifier = "gregorian"
    static let yearOffset: Int32 = 0
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ y: Int32) -> EraYear {
        y > 0 ? EraYear(era: "ce", year: y, extendedYear: y, ambiguity: gregorianAmbiguity(y))
            : EraYear(era: "bce", year: 1 - y, extendedYear: y, ambiguity: .eraAndCenturyRequired)
    }
    func extendedYear(era: String, year: Int32) -> Int32? {
        ["ce", "ad"].contains(era) ? year : ["bce", "bc"].contains(era) ? 1 - year : nil
    }
}

/// ISO 8601: the Gregorian calendar with one era (ICU's iso8601 also has the change of 1582).
public struct Iso: GregorianBased, Sendable {
    public static let calendarIdentifier = "iso8601"
    static let yearOffset: Int32 = 0
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ y: Int32) -> EraYear { EraYear(era: "default", year: y, extendedYear: y, ambiguity: .unambiguous) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "default" ? year : nil }
}

/// The extended year is the Buddhist year (2543 for 2000), as in ICU4X.
public struct Buddhist: GregorianBased, Sendable {
    public static let calendarIdentifier = "buddhist"
    static let yearOffset: Int32 = 543
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ y: Int32) -> EraYear { EraYear(era: "be", year: y, extendedYear: y, ambiguity: .centuryRequired) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "be" ? year : nil }
}

/// The extended year is the ROC year (89 for 2000), as in ICU4X.
public struct Roc: GregorianBased, Sendable {
    public static let calendarIdentifier = "roc"
    static let yearOffset: Int32 = -1911
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ y: Int32) -> EraYear {
        y > 0 ? EraYear(era: "roc", year: y, extendedYear: y, ambiguity: .centuryRequired)
            : EraYear(era: "broc", year: 1 - y, extendedYear: y, ambiguity: .eraAndCenturyRequired)
    }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "roc" ? year : era == "broc" ? 1 - year : nil }
}

/// The Japanese calendar: the Gregorian calendar (with the change of 1582) and the 5 modern eras of the user's
/// swift-foundation table (`GregorianFamilyCalendarEras.japanese`, Meiji from 23 October 1868 to Reiwa). Before Meiji a
/// date has the Gregorian era (ce, bce), as in that code and in ICU4X. The era codes are ICU4X's; the table numbers
/// the eras 232 (Meiji) to 236 (Reiwa), as ICU does. The extended year is the Gregorian year (2019 for Reiwa 1).
public struct Japanese: GregorianBased, Sendable {
    public static let calendarIdentifier = "japanese"
    static let yearOffset: Int32 = 0
    private static let codes = [232: "meiji", 233: "taisho", 234: "showa", 235: "heisei", 236: "reiwa"]
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}

    func eraYear(_ y: Int32) -> EraYear { Gregorian().eraYear(y) }

    func eraYear(of date: GregorianDateInner) -> EraYear {
        guard let era = GregorianFamilyCalendarEras.japanese.entry(extendedYear: Int(date.year), month: Int(date.month), day: Int(date.day)),
              let code = Self.codes[era.eraNumber] else { return Gregorian().eraYear(date.year) }
        return EraYear(era: code, year: Int32(era.eraYear(fromExtendedYear: Int(date.year))), extendedYear: date.year, ambiguity: .eraRequired)
    }

    func extendedYear(era: String, year: Int32) -> Int32? {
        if let number = Self.codes.first(where: { $0.value == era })?.key,
           let entry = GregorianFamilyCalendarEras.japanese.entry(eraNumber: number) {
            return Int32(entry.extendedYear(fromEraYear: Int(year)))
        }
        return Gregorian().extendedYear(era: era, year: year)
    }
}

// The Gregorian calendar is the default of a date (the user, 2026-11-24, question 24c: "yes, 2 is reasonable"): a value
// has no locale, so it never takes a locale's calendar; a caller who wants another calendar names it. Emitted into the
// app that calls it.
extension PlainDate where C == Gregorian {
    /// A date in the Gregorian calendar from its year, month and day: `PlainDate(year: 2025, month: 1, day: 5)`. The
    /// same as `PlainDate(year:month:day:calendar:overflow:)` with `Gregorian()`; for another calendar, name it.
    ///
    /// - Throws: `DateNewError`.
    @_alwaysEmitIntoClient
    public init(year: YearInput, month: Month, day: UInt8, overflow: Overflow = .constrain) throws {
        try self.init(year: year, month: month, day: day, calendar: Gregorian(), overflow: overflow)
    }

    /// The Gregorian date of a day counted from the epoch of Rata Die.
    @_alwaysEmitIntoClient
    public static func fromRataDie(_ rd: RataDie) -> PlainDate<Gregorian> { fromRataDie(rd, calendar: Gregorian()) }
}

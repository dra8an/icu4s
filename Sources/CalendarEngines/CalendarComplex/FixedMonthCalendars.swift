// The calendars with months of fixed lengths (Coptic, Ethiopic, Ethiopic Amete Alem, Persian, Indian, Islamic civil,
// tabular and Umm al-Qura) on the arithmetic of the user's swift-foundation work (Upstream/FixedMonthArithmetic.swift,
// taken unchanged by Scripts/sync-calendars.py; decision 104). This file only fits that arithmetic to the protocol of
// the engines: the day of each date is the arithmetic's. The era codes are those that the engines had (icu-swift).
// `.islamic` (by the moon) is Umm al-Qura, as in ICU4X, until the user's work on it is finished (decision 105).

import CalendarCore

/// A date of a fixed-month calendar: the extended year, the month (from 1) and the day.
public struct FixedMonthDateInner: Equatable, Comparable, Hashable, Sendable {
    let year: Int32
    let month: UInt8
    let day: UInt8

    public static func < (lhs: FixedMonthDateInner, rhs: FixedMonthDateInner) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// What the calendars of this file share: the arithmetic of one calendar.
protocol FixedMonthCalendar: CalendarProtocol where DateInner == FixedMonthDateInner {
    static var arithmetic: _CalendarFixedMonth.Arithmetic { get }
    /// The era and the year in it of an extended year.
    func eraYear(_ extendedYear: Int32) -> EraYear
    /// The extended year of an era and a year in it; nil for an era that the calendar does not have.
    func extendedYear(era: String, year: Int32) -> Int32?
}

extension FixedMonthCalendar {
    private var arithmetic: _CalendarFixedMonth.Arithmetic { Self.arithmetic }

    public func newDate(year: YearInput, month: Month, day: UInt8) throws -> FixedMonthDateInner {
        let extended: Int32
        switch year {
        case .extended(let value): extended = value
        case .eraYear(let era, let value):
            guard let found = extendedYear(era: era, year: value) else { throw DateNewError.invalidEra }
            extended = found
        }
        guard abs(Int(extended)) < _CalendarFixedMonth.extendedYearLimit else { throw DateNewError.invalidYear }
        guard !month.isLeap, (1...arithmetic.monthsInYear).contains(Int(month.number)) else { throw DateNewError.monthNotInCalendar }
        let length = arithmetic.daysInMonth(year: Int(extended), month: Int(month.number))
        guard day >= 1, Int(day) <= length else { throw DateNewError.invalidDay(max: UInt8(length)) }
        return FixedMonthDateInner(year: extended, month: month.number, day: day)
    }

    public func toRataDie(_ date: FixedMonthDateInner) -> RataDie {
        RataDie(Int64(arithmetic.rataDie(year: Int(date.year), month: Int(date.month), day: Int(date.day))))
    }

    public func fromRataDie(_ rd: RataDie) -> FixedMonthDateInner {
        let f = arithmetic.fields(rataDie: Int(rd.dayNumber))
        return FixedMonthDateInner(year: Int32(f.year), month: UInt8(f.month), day: UInt8(f.day))
    }

    public func yearInfo(_ date: FixedMonthDateInner) -> YearInfo { .era(eraYear(date.year)) }

    public func monthInfo(_ date: FixedMonthDateInner) -> MonthInfo { MonthInfo(ordinal: date.month, month: .new(date.month)) }

    public func dayOfMonth(_ date: FixedMonthDateInner) -> UInt8 { date.day }

    public func dayOfYear(_ date: FixedMonthDateInner) -> UInt16 {
        UInt16(arithmetic.daysBeforeMonth(year: Int(date.year), month: Int(date.month)) + Int(date.day))
    }

    public func daysInMonth(_ date: FixedMonthDateInner) -> UInt8 {
        UInt8(arithmetic.daysInMonth(year: Int(date.year), month: Int(date.month)))
    }

    public func daysInYear(_ date: FixedMonthDateInner) -> UInt16 { UInt16(arithmetic.daysInYear(Int(date.year))) }

    public func monthsInYear(_ date: FixedMonthDateInner) -> UInt8 { UInt8(arithmetic.monthsInYear) }

    public func isInLeapYear(_ date: FixedMonthDateInner) -> Bool { arithmetic.daysInYear(Int(date.year)) > arithmetic.yearLengths.lowerBound }
}

/// One era code for all years ("am" for Coptic, ...), as the engines had.
private func singleEra(_ code: String, _ extendedYear: Int32) -> EraYear {
    EraYear(era: code, year: extendedYear, extendedYear: extendedYear, ambiguity: .centuryRequired)
}

/// The Islamic eras: AH from year 1, BH before it.
private func islamicEra(_ extendedYear: Int32) -> EraYear {
    extendedYear > 0 ? EraYear(era: "ah", year: extendedYear, extendedYear: extendedYear, ambiguity: .centuryRequired)
        : EraYear(era: "bh", year: 1 - extendedYear, extendedYear: extendedYear, ambiguity: .eraAndCenturyRequired)
}

private func islamicExtendedYear(era: String, year: Int32) -> Int32? {
    era == "ah" ? year : era == "bh" ? 1 - year : nil
}

/// The years of the Amete Alem calendar are those of the Amete Mihret calendar plus 5500.
private let ameteAlemOffset: Int32 = 5500

/// The Coptic calendar (CLDR "coptic"): 12 months of 30 days and a 13th month of 5 or 6 days, in one era ("am").
public struct Coptic: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "coptic"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.coptic
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { singleEra("am", extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "am" ? year : nil }
}

/// The Ethiopian calendar with the Amete Mihret era (CLDR "ethiopian"): 12 months of 30 days and a 13th month of 5
/// or 6 days, in the era "incar"; a year of the Amete Alem era ("mundi") is taken back by 5500 years.
public struct Ethiopian: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "ethiopian"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.ethiopicAmeteMihret
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { singleEra("incar", extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "incar" ? year : era == "mundi" ? year - ameteAlemOffset : nil }
}

/// The extended year is the Amete Alem year (7492 for 2000), as in ICU and ICU4X.
public struct EthiopianAmeteAlem: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "ethiopic-amete-alem"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.ethiopicAmeteAlem
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { singleEra("mundi", extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "mundi" ? year : era == "incar" ? year + ameteAlemOffset : nil }
}

/// The Persian (Solar Hijri) calendar (CLDR "persian"), in one era ("ap"), with ICU4C's arithmetic.
public struct Persian: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "persian"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.persian
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { singleEra("ap", extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "ap" ? year : nil }
}

/// The Indian national calendar (Saka; CLDR "indian"), in one era ("shaka").
public struct Indian: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "indian"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.indian
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { singleEra("shaka", extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { era == "shaka" ? year : nil }
}

/// The tabular Islamic calendar with the Friday epoch (islamic-civil).
public struct IslamicCivil: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "islamic-civil"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.islamicCivil
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { islamicEra(extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { islamicExtendedYear(era: era, year: year) }
}

/// The tabular Islamic calendar with the Thursday epoch (islamic-tbla).
public struct IslamicTabular: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "islamic-tbla"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.islamicTabular
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { islamicEra(extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { islamicExtendedYear(era: era, year: year) }
}

/// The Islamic calendar of Saudi Arabia, Umm al-Qura (CLDR "islamic-umalqura"), in the eras "ah" and "bh" (before the
/// Hijra).
public struct IslamicUmmAlQura: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "islamic-umalqura"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.islamicUmmAlQura
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { islamicEra(extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { islamicExtendedYear(era: era, year: year) }
}

// Decision 105.
/// `.islamic`, the calendar by the moon: for now the Umm al-Qura arithmetic, as ICU4X does, until the user's work on it
/// is finished. Date formatting of "islamic" does not use it: it has its own port of ICU4C.
public struct IslamicAstronomical: FixedMonthCalendar, Sendable {
    public static let calendarIdentifier = "islamic"
    static let arithmetic = _CalendarFixedMonth.Arithmetic.islamicUmmAlQura
    /// The calendar. It has no settings: a value only names the calendar.
    public init() {}
    func eraYear(_ extendedYear: Int32) -> EraYear { islamicEra(extendedYear) }
    func extendedYear(era: String, year: Int32) -> Int32? { islamicExtendedYear(era: era, year: year) }
}

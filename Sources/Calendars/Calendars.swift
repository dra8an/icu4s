// The functions of the calendars that are not built on the Gregorian calendar.
//
// An app that names one of these calendars (`.hebrew`) adds the product Calendars to its
// dependencies. Without it, the app does not link: the function of the calendar is missing.
// An app that names only the calendars of the core does not get this code.
//
// The calendars come from the calendar modules (Sources/CalendarEngines). This file gives their
// fields the meaning that ICU4C and the names of CLDR have: the number of the era, the year,
// the name of the month.

import CalendarComplex
import CalendarCore
import CData
import Core
import DatePatterns

/// The date fields of a calendar of the calendar modules, on the time fields of the day: one era (0),
/// the year with no era. `related` is what to add to the year for the year of the Gregorian calendar in which it starts.
func fields<C: CalendarProtocol>(_ calendar: C, _ seconds: Double, _ offset: Int32, related: Int32) -> (fields: icu4s_date_fields, date: PlainDate<C>) {
    // The time of day and the day of the week are the same in every calendar.
    var fields = icu4s_date_fields()
    icu4s_fields_gregorian(seconds, offset, &fields)
    let local = DateFields.milliseconds(seconds) + Double(offset) * 1000
    let date = PlainDate.fromRataDie(RataDie.fromUnixEpochDays(Int64((local / 86_400_000).rounded(.down))), calendar: calendar)
    fields.era = 0
    fields.year = date.extendedYear
    fields.extendedYear = date.extendedYear
    fields.month = Int32(date.month.ordinal)
    fields.monthName = -1
    fields.day = Int32(date.day)
    fields.dayOfYear = Int32(date.dayOfYear)
    fields.relatedYear = date.extendedYear + related
    // The days of this year and of the year before, for the week of the year.
    fields.daysInYear = Int32(date.daysInYear)
    let lastDayBefore = PlainDate.fromRataDie(date.rataDie - Int64(date.dayOfYear), calendar: calendar)
    fields.daysInPreviousYear = Int32(lastDayBefore.daysInYear)
    return (fields, date)
}

/// An Islamic calendar: the related year is the Gregorian year in which the Islamic year starts, as ICU4C estimates it.
func islamic<C: CalendarProtocol>(_ calendar: C, _ seconds: Double, _ offset: Int32) -> icu4s_date_fields {
    var fields = fields(calendar, seconds, offset, related: 0).fields
    fields.relatedYear = islamicRelatedYear(fields.extendedYear)
    return fields
}

/// The Gregorian year in which an Islamic year starts, as ICU4C estimates it.
func islamicRelatedYear(_ year: Int32) -> Int32 {
    var shift: Int32 = 0
    if year >= 1397 {
        let cycle = (year - 1397) / 67, rest = (year - 1397) % 67
        shift = 2 * cycle + (rest >= 33 ? 1 : 0)
    } else {
        let cycle = (year - 1396) / 67 - 1, rest = -(year - 1396) % 67
        shift = 2 * cycle + (rest <= 33 ? 1 : 0)
    }
    return year + 579 - shift
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Coptic calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_coptic")
@_spi(DataHooks) public func icu4sFieldsCoptic(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // The era 1 is from the year 1. Before it, the years count back from 1.
    var fields = fields(Coptic(), seconds, offset, related: 284).fields
    fields.era = fields.extendedYear > 0 ? 1 : 0
    fields.year = fields.extendedYear > 0 ? fields.extendedYear : 1 - fields.extendedYear
    out.pointee = fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Ethiopian (Amete Mihret) calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_ethiopic")
@_spi(DataHooks) public func icu4sFieldsEthiopic(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // The era 1 (of the incarnation) is from the year 1. Before it, the era 0 counts 5500 years more.
    var fields = fields(Ethiopian(), seconds, offset, related: 8).fields
    fields.era = fields.extendedYear > 0 ? 1 : 0
    fields.year = fields.extendedYear > 0 ? fields.extendedYear : fields.extendedYear + 5500
    out.pointee = fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Ethiopian Amete Alem calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_ethiopic_amete_alem")
@_spi(DataHooks) public func icu4sFieldsEthiopicAmeteAlem(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // One era, 5500 years before the era of the incarnation. The year with no era counts from it too, as in ICU4C.
    var fields = fields(Ethiopian(), seconds, offset, related: 8).fields
    fields.era = 0
    fields.year = fields.extendedYear + 5500
    fields.extendedYear = fields.year
    out.pointee = fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Indian national calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_indian")
@_spi(DataHooks) public func icu4sFieldsIndian(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = fields(Indian(), seconds, offset, related: 79).fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Persian calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_persian")
@_spi(DataHooks) public func icu4sFieldsPersian(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = fields(Persian(), seconds, offset, related: 622).fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Hebrew calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_hebrew")
@_spi(DataHooks) public func icu4sFieldsHebrew(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    var (fields, date) = fields(Hebrew(), seconds, offset, related: -3760)
    // The names of CLDR: 1 to 5, then Adar I (a leap month, item 5), Adar (item 6), and Nisan to Elul (items 7 to 12).
    // In a leap year Adar has the name Adar II (item 13). The number of a month is its place in the year.
    let month = date.month
    if month.isLeap {
        fields.monthName = 5
    } else if month.number <= 5 {
        fields.monthName = Int32(month.number) - 1
    } else {
        fields.monthName = Int32(month.number)
    }
    if month.number == 6 && !month.isLeap && date.isInLeapYear { fields.monthName = 13 }
    out.pointee = fields
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the tabular Islamic (civil) calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_islamic_civil")
@_spi(DataHooks) public func icu4sFieldsIslamicCivil(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = islamic(IslamicCivil(), seconds, offset)
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the tabular Islamic (Thursday epoch) calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_islamic_tbla")
@_spi(DataHooks) public func icu4sFieldsIslamicTbla(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = islamic(IslamicTabular(), seconds, offset)
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Umm al-Qura Islamic calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_islamic_umalqura")
@_spi(DataHooks) public func icu4sFieldsIslamicUmalqura(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = islamic(IslamicUmmAlQura(), seconds, offset)
}

// ---------------------------------------------------------------- the Islamic calendars by the moon

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Islamic calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_islamic")
@_spi(DataHooks) public func icu4sFieldsIslamic(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = IslamicByMoon.fields(seconds, offset)
}

/// In ICU4C this calendar has the rules of "islamic".
@_cdecl("icu4s_fields_islamic_rgsa")
@_spi(DataHooks) public func icu4sFieldsIslamicRGSA(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = IslamicByMoon.fields(seconds, offset)
}

// ---------------------------------------------------------------- the Chinese calendar and the Korean one


/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Chinese calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_chinese")
@_spi(DataHooks) public func icu4sFieldsChinese(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = ChineseByMoon.chinese.fields(seconds, offset)
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Korean (Dangi) calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_dangi")
@_spi(DataHooks) public func icu4sFieldsDangi(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = ChineseByMoon.dangi.fields(seconds, offset)
}

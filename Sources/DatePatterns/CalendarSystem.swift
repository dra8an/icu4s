// The fields of a point in time in each calendar.
//
// Each calendar has one function with a C name, `icu4s_fields_<calendar>`. The value of a
// calendar in the C data header (`.hebrew`) refers to its function. So the code of a calendar
// is in an app only when the app names the calendar: no code here chooses a calendar by its
// identifier, because such code would refer to all of them.
//
// This file has the calendars that ICU4C builds on its Gregorian calendar (with the Julian
// calendar before 1582): Gregorian, ISO 8601, Buddhist, ROC, Japanese. The functions of the
// other calendars are in the product Calendars, which an app adds when it names one of them.

import CData
import Core

extension DateFields {
    /// The fields as the function of a calendar gives them.
    init(_ c: icu4s_date_fields) {
        self.init(era: Int(c.era), year: Int(c.year), extendedYear: Int(c.extendedYear), month: Int(c.month), day: Int(c.day),
                  weekday: Int(c.weekday), dayOfYear: Int(c.dayOfYear), hour: Int(c.hour), minute: Int(c.minute), second: Int(c.second),
                  millisecond: Int(c.millisecond), offset: Int(c.offset), relatedYear: Int(c.relatedYear),
                  monthName: c.monthName < 0 ? nil : Int(c.monthName), daysInYear: Int(c.daysInYear), daysInPreviousYear: Int(c.daysInPreviousYear),
                  weekRule: c.firstWeekday < 0 ? nil : (Int(c.firstWeekday), Int(c.minimalDays)))
        isLeapMonth = c.leapMonth != 0
    }

    var c: icu4s_date_fields {
        icu4s_date_fields(era: Int32(era), year: Int32(year), extendedYear: Int32(extendedYear), month: Int32(month),
                          monthName: Int32(monthName ?? -1), day: Int32(day), weekday: Int32(weekday), dayOfYear: Int32(dayOfYear),
                          hour: Int32(hour), minute: Int32(minute), second: Int32(second), millisecond: Int32(millisecond),
                          offset: Int32(offset), relatedYear: Int32(relatedYear), daysInYear: Int32(daysInYear),
                          daysInPreviousYear: Int32(daysInPreviousYear), firstWeekday: Int32(weekRule?.firstWeekday ?? -1),
                          minimalDays: Int32(weekRule?.minimalDays ?? -1), leapMonth: isLeapMonth ? 1 : 0)
    }
}

extension CalendarIdentifier {
    /// The fields of a point in time in this calendar. nil when this version has no code for the calendar.
    func fields(secondsSince1970: Double, offset: Int) -> DateFields? {
        var c = icu4s_date_fields()
        fields(secondsSince1970, Int32(offset), &c)
        return c.era < 0 ? nil : DateFields(c)
    }
}

enum CalendarSystem {
    /// The eras of the Japanese calendar that CLDR 49 has: the number of the era and its first day.
    /// Before the first one, the Japanese calendar has the eras of the Gregorian calendar (0 and 1).
    static let japaneseEras: [(era: Int, year: Int, month: Int, day: Int)] = [
        (232, 1868, 10, 23), (233, 1912, 7, 30), (234, 1926, 12, 25), (235, 1989, 1, 8), (236, 2019, 5, 1),
    ]

    static func gregorian(_ seconds: Double, _ offset: Int) -> DateFields {
        GregorianCalendar.fields(secondsSince1970: seconds, offset: offset)
    }
}

// ---------------------------------------------------------------- the calendars on the Gregorian calendar

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Gregorian calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_gregorian")
@_spi(DataHooks) public func icu4sFieldsGregorian(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = CalendarSystem.gregorian(seconds, Int(offset)).c
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the ISO 8601 calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_iso8601")
@_spi(DataHooks) public func icu4sFieldsISO8601(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // The weeks of ISO 8601 start on Monday, and the first week of a year has 4 days of it, in every locale.
    var fields = CalendarSystem.gregorian(seconds, Int(offset))
    fields.weekRule = (1, 4)
    out.pointee = fields.c
}

/// CLDR has patterns and names for a calendar "generic". It has no rules of its own: the fields are Gregorian.
@_cdecl("icu4s_fields_generic")
@_spi(DataHooks) public func icu4sFieldsGeneric(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    out.pointee = CalendarSystem.gregorian(seconds, Int(offset)).c
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Buddhist calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_buddhist")
@_spi(DataHooks) public func icu4sFieldsBuddhist(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // One era, which starts 543 years before the year 1.
    var fields = CalendarSystem.gregorian(seconds, Int(offset))
    fields.era = 0
    fields.year = fields.extendedYear + 543
    out.pointee = fields.c
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Republic of China (Minguo) calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_roc")
@_spi(DataHooks) public func icu4sFieldsROC(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    // The era 1 starts in 1912. Before it, the years count back from 1.
    var fields = CalendarSystem.gregorian(seconds, Int(offset))
    let year = fields.extendedYear
    fields.era = year > 1911 ? 1 : 0
    fields.year = year > 1911 ? year - 1911 : 1912 - year
    out.pointee = fields.c
}

/// For date formatting: the fields (era, year, month, day, ...) of a moment in the Japanese calendar. Date
/// formatting calls it through its C symbol; an app does not call it.
@_cdecl("icu4s_fields_japanese")
@_spi(DataHooks) public func icu4sFieldsJapanese(_ seconds: Double, _ offset: Int32, _ out: UnsafeMutablePointer<icu4s_date_fields>) {
    var fields = CalendarSystem.gregorian(seconds, Int(offset))
    let year = fields.extendedYear
    for start in CalendarSystem.japaneseEras.reversed() where (year, fields.month, fields.day) >= (start.year, start.month, start.day) {
        fields.era = start.era
        fields.year = year - start.year + 1
        break
    }
    out.pointee = fields.c
}

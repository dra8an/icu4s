// Written by hand: the names of the rest of Foundation that the code taken from swift-foundation uses
// (Scripts/sync-calendars.py). Only what that code needs.

/// Foundation's Calendar.Identifier, for `_CalendarFixedMonth.Arithmetic.init?(identifier:)` and
/// `ChineseCalendarVariant.init?(identifier:)`; and Calendar.SearchDirection for the eras.
enum Calendar {
    enum Identifier {
        case coptic, ethiopicAmeteMihret, ethiopicAmeteAlem, persian, indian, islamicCivil, islamicTabular, islamicUmmAlQura
        case chinese, dangi, vietnamese
        case buddhist, japanese, republicOfChina
    }

    /// For the direction in which an era counts its years (`GregorianFamilyCalendarEra`).
    enum SearchDirection: Sendable {
        case forward, backward
    }
}

/// Foundation's GregorianCalendarError, for `_CalendarGregorian.julianDay(ofDay:month:year:useJulianReference:)`, which
/// throws only `.overflow(nil, nil, nil)`. The source's payloads are a Calendar.Component and 2 Dates; here they can
/// only be nil.
enum GregorianCalendarError: Error {
    case overflow(Never?, Never?, Never?)
}

// Written by hand: the names of the rest of Foundation that the code taken from swift-foundation uses
// (Scripts/sync-calendars.py). Only what that code needs.

/// Foundation's Calendar.Identifier, for `_CalendarFixedMonth.Arithmetic.init?(identifier:)` and
/// `ChineseCalendarVariant.init?(identifier:)`.
enum Calendar {
    enum Identifier {
        case coptic, ethiopicAmeteMihret, ethiopicAmeteAlem, persian, indian, islamicCivil, islamicTabular, islamicUmmAlQura
        case chinese, dangi, vietnamese
    }
}

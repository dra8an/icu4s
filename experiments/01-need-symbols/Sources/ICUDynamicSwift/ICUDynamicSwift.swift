// The run time path: a name becomes a calendar. This function must be ready
// for every calendar, so it refers to every table.

import ICUValueSwift

public func calendarSystem(named name: String) -> CalendarSystem? {
    switch name {
    case "gregorian": return .gregorian
    case "hebrew": return .hebrew
    case "japanese": return .japanese
    default: return nil
    }
}

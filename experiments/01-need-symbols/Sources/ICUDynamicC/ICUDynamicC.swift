// The run time path of style 3: a name becomes a calendar, so this function
// refers to every table.

import ICUValueC

public func icuCalendar(named name: String) -> ICUCalendar? {
    switch name {
    case "gregorian": return .gregorian
    case "hebrew": return .hebrew
    case "japanese": return .japanese
    default: return nil
    }
}

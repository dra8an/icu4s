/// A day of the week.
///
/// Monday = 1, consistent with ISO 8601.
public enum Weekday: Int, Sendable, Hashable, CaseIterable {
    /// Monday, day 1 of the ISO week.
    case monday = 1
    /// Tuesday, day 2 of the ISO week.
    case tuesday = 2
    /// Wednesday, day 3 of the ISO week.
    case wednesday = 3
    /// Thursday, day 4 of the ISO week.
    case thursday = 4
    /// Friday, day 5 of the ISO week.
    case friday = 5
    /// Saturday, day 6 of the ISO week.
    case saturday = 6
    /// Sunday, day 7 of the ISO week.
    case sunday = 7

    /// Computes the weekday from a `RataDie`.
    ///
    /// R.D. 1 (January 1, year 1 ISO) is a Monday.
    public static func from(rataDie rd: RataDie) -> Weekday {
        // rd.dayNumber mod 7: 0=Sunday in some systems, but R.D. 1 = Monday
        // R.D. 1 is Monday. (1-1) % 7 = 0 -> Monday.
        // General: ((rd - 1) % 7) gives 0=Mon, 1=Tue, ..., 6=Sun
        let mod7 = ((rd.dayNumber - 1) % 7 + 7) % 7  // ensure non-negative
        return Weekday(rawValue: Int(mod7) + 1)!
    }
}

// MARK: - CustomStringConvertible

extension Weekday: CustomStringConvertible {
    public var description: String {
        switch self {
        case .monday: "Monday"
        case .tuesday: "Tuesday"
        case .wednesday: "Wednesday"
        case .thursday: "Thursday"
        case .friday: "Friday"
        case .saturday: "Saturday"
        case .sunday: "Sunday"
        }
    }
}

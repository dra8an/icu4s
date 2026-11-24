// The length of time between 2 dates in years, months, weeks and days. A port of ICU4X's
// components/calendar/src/duration.rs (version 2.4.0) and of the option types of its options.rs.

/// A length of time in years, months, weeks and days. All parts have one sign: `isNegative` gives the direction.
/// "1 month" has no number of days of its own: that depends on the date that it is added to.
public struct DateDuration: Sendable, Hashable {
    /// Whether the duration goes back in time.
    public var isNegative: Bool
    /// The years.
    public var years: UInt32
    /// The months.
    public var months: UInt32
    /// The weeks.
    public var weeks: UInt32
    /// The days.
    public var days: UInt64

    /// A duration from its parts, all in one direction (`isNegative`).
    public init(isNegative: Bool = false, years: UInt32 = 0, months: UInt32 = 0, weeks: UInt32 = 0, days: UInt64 = 0) {
        self.isNegative = isNegative
        self.years = years
        self.months = months
        self.weeks = weeks
        self.days = days
    }

    /// A number of years; negative for a duration back in time.
    public static func forYears(_ years: Int32) -> DateDuration {
        DateDuration(isNegative: years < 0, years: years.magnitude)
    }

    /// A number of months; negative for a duration back in time.
    public static func forMonths(_ months: Int32) -> DateDuration {
        DateDuration(isNegative: months < 0, months: months.magnitude)
    }

    /// A number of weeks; negative for a duration back in time.
    public static func forWeeks(_ weeks: Int32) -> DateDuration {
        DateDuration(isNegative: weeks < 0, weeks: weeks.magnitude)
    }

    /// A number of days; negative for a duration back in time.
    public static func forDays(_ days: Int64) -> DateDuration {
        DateDuration(isNegative: days < 0, days: days.magnitude)
    }

    /// No time at all.
    public static let zero = DateDuration()

    // The parts with their sign, as Temporal's arithmetic takes them.
    var signedYears: Int64 { isNegative ? -Int64(years) : Int64(years) }
    var signedMonths: Int64 { isNegative ? -Int64(months) : Int64(months) }
    var signedWeeks: Int64 { isNegative ? -Int64(weeks) : Int64(weeks) }
    var signedDays: Int64 { isNegative ? -Int64(clamping: days) : Int64(clamping: days) }

    /// A duration from signed parts that all have the same sign (or are 0).
    static func fromSigned(years: Int64, months: Int64, weeks: Int64, days: Int64) -> DateDuration {
        let negative = years < 0 || months < 0 || weeks < 0 || days < 0
        return DateDuration(isNegative: negative, years: UInt32(clamping: years.magnitude), months: UInt32(clamping: months.magnitude),
                            weeks: UInt32(clamping: weeks.magnitude), days: days.magnitude)
    }

    /// ICU4X's for_weeks_and_days: a number of days as weeks and the days that are left.
    static func forWeeksAndDays(_ days: Int64) -> DateDuration {
        fromSigned(years: 0, months: 0, weeks: days / 7, days: days % 7)
    }
}

/// The largest unit of the duration that `until` gives.
public enum DateDurationUnit: Sendable, Hashable {
    /// Years, months and days: "1 year, 2 months, 3 days".
    case years
    /// Months and days: "14 months, 3 days".
    case months
    /// Weeks and days: "61 weeks, 2 days".
    case weeks
    /// Days only: "429 days".
    case days
}

/// Why a duration could not be added to a date.
public enum DateAddError: Error, Sendable, Hashable {
    /// The result is out of the range of dates (or the duration is far larger than any range of dates).
    case overflow
    /// With `.reject`: the day is after the end of the month that the years and months lead to.
    case invalidDay(max: UInt8)
    /// With `.reject`: the years lead to a year that does not have the month (a leap month).
    case monthNotInYear
}

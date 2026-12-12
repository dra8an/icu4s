// A time of day and a date with a time of day, with no time zone (decision 108): ECMAScript Temporal's PlainTime and
// PlainDateTime, and ICU4X's Time and DateTime. Values: nothing changes them in place.

/// A time of day, with no date and no time zone: 0:00 to 23:59:59.999999999.
public struct PlainTime: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The hour, 0 to 23.
    public let hour: UInt8
    /// The minute, 0 to 59.
    public let minute: UInt8
    /// The second, 0 to 59.
    public let second: UInt8
    /// The fraction of the second in nanoseconds, 0 to 999,999,999.
    public let nanosecond: UInt32

    // Why a time could not be made: with `.reject`, a field out of its range (the hour 24, the minute 60, ...).
    // Not public (decision 240): its one case says no more than the throw itself.
    enum Error: Swift.Error, Sendable, Hashable {
        case outOfRange
    }

    /// A time from its fields, as Temporal's PlainTime.from. With `.constrain` (the default, as in Temporal) a field
    /// out of range is its largest value (the minute 75 is 59); with `.reject` it throws.
    public init(hour: Int, minute: Int = 0, second: Int = 0, nanosecond: Int = 0, overflow: Overflow = .constrain) throws {
        let ranges = [(hour, 0...23), (minute, 0...59), (second, 0...59), (nanosecond, 0...999_999_999)]
        if overflow == .reject, ranges.contains(where: { !$1.contains($0) }) { throw Error.outOfRange }
        func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int { min(max(value, range.lowerBound), range.upperBound) }
        self.hour = UInt8(clamp(hour, 0...23))
        self.minute = UInt8(clamp(minute, 0...59))
        self.second = UInt8(clamp(second, 0...59))
        self.nanosecond = UInt32(clamp(nanosecond, 0...999_999_999))
    }

    /// Midnight, 0:00.
    public static let midnight = try! PlainTime(hour: 0)

    /// The time from a number of seconds since midnight (0 to 86,399) and the nanoseconds of the second.
    package init(secondOfDay: Int, nanosecond: Int) {
        hour = UInt8(secondOfDay / 3600)
        minute = UInt8(secondOfDay / 60 % 60)
        second = UInt8(secondOfDay % 60)
        self.nanosecond = UInt32(nanosecond)
    }

    /// The seconds since midnight.
    public var secondOfDay: Int { Int(hour) * 3600 + Int(minute) * 60 + Int(second) }

    public static func < (lhs: PlainTime, rhs: PlainTime) -> Bool {
        (lhs.secondOfDay, lhs.nanosecond) < (rhs.secondOfDay, rhs.nanosecond)
    }

    /// "09:05:00", with the nanoseconds when there are some ("09:05:00.5").
    public var description: String {
        func two(_ n: UInt8) -> String { n < 10 ? "0\(n)" : "\(n)" }
        var text = "\(two(hour)):\(two(minute)):\(two(second))"
        if nanosecond > 0 {
            var fraction = String(nanosecond)
            fraction = String(repeating: "0", count: 9 - fraction.count) + fraction
            while fraction.hasSuffix("0") { fraction.removeLast() }
            text += "." + fraction
        }
        return text
    }
}

/// A date and a time of day in one calendar system, with no time zone: Temporal's PlainDateTime.
public struct PlainDateTime<C: CalendarProtocol>: Sendable, Comparable, CustomStringConvertible {
    /// The date.
    public let date: PlainDate<C>
    /// The time of day.
    public let time: PlainTime

    /// A date and time from a date and a time of day.
    public init(date: PlainDate<C>, time: PlainTime) {
        self.date = date
        self.time = time
    }

    /// The same date and time in another calendar.
    public func converting<T: CalendarProtocol>(to calendar: T) -> PlainDateTime<T> {
        PlainDateTime<T>(date: date.converting(to: calendar), time: time)
    }

    public static func < (lhs: PlainDateTime<C>, rhs: PlainDateTime<C>) -> Bool {
        lhs.date.rataDie < rhs.date.rataDie || (lhs.date.rataDie == rhs.date.rataDie && lhs.time < rhs.time)
    }

    public var description: String { "\(date) \(time)" }
}

extension PlainDateTime: Hashable where C.DateInner: Hashable {}

// Style 1: a calendar is a type, as a data marker of ICU4X.
// The data of each calendar is behind a protocol conformance in this module.

import CICUData

public protocol CalendarMarker {
    static var names: UnsafePointer<UInt8> { get }
}

public enum Gregorian: CalendarMarker {
    public static var names: UnsafePointer<UInt8> { icu4s_get_dates_names_gregorian_v1() }
}

public enum Hebrew: CalendarMarker {
    public static var names: UnsafePointer<UInt8> { icu4s_get_dates_names_hebrew_v1() }
}

public enum Japanese: CalendarMarker {
    public static var names: UnsafePointer<UInt8> { icu4s_get_dates_names_japanese_v1() }
}

public struct TypedDateFormatter<C: CalendarMarker>: Sendable {
    public init() {}

    public func describe() -> String {
        String(cString: C.names)
    }
}

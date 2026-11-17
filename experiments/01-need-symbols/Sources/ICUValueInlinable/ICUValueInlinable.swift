// Style 2 with only `@inlinable`: the library keeps a public copy of the getter.

import CICUData

@frozen
public struct InlinableCalendar: @unchecked Sendable {
    public let names: UnsafePointer<UInt8>

    @inlinable
    public init(_names: UnsafePointer<UInt8>) {
        self.names = _names
    }

    @inlinable
    public static var japanese: InlinableCalendar {
        InlinableCalendar(_names: icu4s_get_dates_names_japanese_v1())
    }
}

public func inlinableTag(_ calendar: InlinableCalendar) -> String {
    String(cString: calendar.names)
}

public let inlinableVersion = "experiment 01, inlinable"

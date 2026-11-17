// Style 2: the identifier is a value that carries its data.
//
// `CalendarSystem.gregorian` is a static constant. Its body is compiled into
// the module that uses it, and it refers to the C symbol of its table. So the
// object files of an app name exactly the tables that the app asks for.

import CICUData

@frozen
public struct CalendarSystem: @unchecked Sendable {
    public let names: UnsafePointer<UInt8>

    @inlinable
    public init(_names: UnsafePointer<UInt8>) {
        self.names = _names
    }
}

extension CalendarSystem {
    @_alwaysEmitIntoClient
    public static var gregorian: CalendarSystem {
        CalendarSystem(_names: icu4s_get_dates_names_gregorian_v1())
    }

    @_alwaysEmitIntoClient
    public static var hebrew: CalendarSystem {
        CalendarSystem(_names: icu4s_get_dates_names_hebrew_v1())
    }

    @_alwaysEmitIntoClient
    public static var japanese: CalendarSystem {
        CalendarSystem(_names: icu4s_get_dates_names_japanese_v1())
    }
}

@frozen
public struct DisplayNames: @unchecked Sendable {
    public let table: UnsafePointer<UInt8>

    @inlinable
    public init(_table: UnsafePointer<UInt8>) {
        self.table = _table
    }

    @_alwaysEmitIntoClient
    public static var regions: DisplayNames {
        DisplayNames(_table: icu4s_get_names_regions_v1())
    }
}

@frozen
public struct LocaleID: @unchecked Sendable {
    public let anchor: UnsafePointer<UInt8>
    public let tag: StaticString

    @inlinable
    public init(_anchor: UnsafePointer<UInt8>, tag: StaticString) {
        self.anchor = _anchor
        self.tag = tag
    }
}

extension LocaleID {
    @_alwaysEmitIntoClient
    public static var en: LocaleID { LocaleID(_anchor: icu4s_get_locale_en(), tag: "en") }

    @_alwaysEmitIntoClient
    public static var de: LocaleID { LocaleID(_anchor: icu4s_get_locale_de(), tag: "de") }

    @_alwaysEmitIntoClient
    public static var ja: LocaleID { LocaleID(_anchor: icu4s_get_locale_ja(), tag: "ja") }
}

/// The engine. It is not generic and not inlinable: it only reads what the value carries.
public struct DateFormatter: Sendable {
    let calendar: CalendarSystem
    let locale: LocaleID

    public init(calendar: CalendarSystem, locale: LocaleID) {
        self.calendar = calendar
        self.locale = locale
    }

    public func describe() -> String {
        "\(tableTag(calendar.names)) locale=\(locale.tag) anchor=\(locale.anchor.pointee)"
    }
}

public func tableTag(_ table: UnsafePointer<UInt8>) -> String {
    String(cString: table)
}

public let icu4sVersion = "experiment 01"

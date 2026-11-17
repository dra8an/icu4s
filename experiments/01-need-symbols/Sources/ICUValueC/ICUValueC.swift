// Style 3: the identifier values come from the C header (ICUCalendar.gregorian,
// ICULocale.de). This module is the engine. It names no table.

@_exported import CICUData

extension ICUCalendar: @unchecked @retroactive Sendable {}
extension ICULocale: @unchecked @retroactive Sendable {}

public struct ICUDateFormatter: Sendable {
    let calendar: ICUCalendar
    let locale: ICULocale

    public init(calendar: ICUCalendar, locale: ICULocale) {
        self.calendar = calendar
        self.locale = locale
    }

    public func describe() -> String {
        "\(String(cString: calendar.names)) locale=\(String(cString: locale.tag)) anchor=\(locale.anchor.pointee)"
    }
}

public let icu4sVersion = "experiment 01, style 3"

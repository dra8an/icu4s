// The names of months, days, quarters and eras, and am/pm: the kind "dates/names".
// A key is a calendar, a set and an item (see tools/tables.py).

extension ICUDateNames: @unchecked @retroactive Sendable {}
extension ICUCalendarIdentifier: @unchecked @retroactive Sendable {}

public enum ICUNameWidth: Int, Sendable, CaseIterable {
    case wide = 0, abbreviated, narrow
    /// Only the names of days have this width.
    case short
}

public enum ICUNameContext: Int, Sendable, CaseIterable {
    /// A name inside a date, for example "5. Januar".
    case format = 0
    /// A name on its own, for example the title of a calendar page.
    case standalone
}

/// The names of one calendar in one locale.
public struct CalendarNames: Sendable {
    let table: TableReader
    let start: Int?
    let calendarCode: Int

    /// The calendar, for example "gregorian".
    public let calendar: String
    /// The locale that the caller asked for, in canonical form.
    public let requestedLocale: String
    /// The locale of the data that the names start from. It is "und" when the data has nothing for the language.
    public let locale: String
    /// True when the names are the same as the full data gives for the locale that the caller asked for.
    /// False when the data does not have the locale, or when a cut removed a part of its data.
    public let isComplete: Bool

    /// The names of the months, in the order of the calendar. The Hebrew calendar has 14: the last is the month 7 of a leap year.
    public func months(_ width: ICUNameWidth = .wide, context: ICUNameContext = .format) -> [String] {
        names(type: 0, context, width).map(\.name)
    }

    /// The names of the days of the week. The first is Sunday.
    public func weekdays(_ width: ICUNameWidth = .wide, context: ICUNameContext = .format) -> [String] {
        names(type: 1, context, width).map(\.name)
    }

    public func quarters(_ width: ICUNameWidth = .wide, context: ICUNameContext = .format) -> [String] {
        names(type: 2, context, width).map(\.name)
    }

    /// The names of the eras, each with the number of its era. The numbers of a calendar can have gaps.
    public func eras(_ width: ICUNameWidth = .abbreviated) -> [(era: Int, name: String)] {
        names(type: 3, .format, width).map { (era: $0.item, name: $0.name) }
    }

    /// The names for "am" and "pm".
    public func dayPeriods(_ width: ICUNameWidth = .abbreviated, context: ICUNameContext = .format) -> [String] {
        names(type: 4, context, width).map(\.name)
    }

    /// Every name of one set, with the number of its item.
    public func names(type: Int, _ context: ICUNameContext, _ width: ICUNameWidth) -> [(item: Int, name: String)] {
        let group = calendarCode << 8 | type << 3 | context.rawValue << 2 | width.rawValue
        return items(group).compactMap { item in name(group, item).map { (item, $0) } }
    }

    /// The name of one item: the locale and its parents, then the same for the fallback of the set.
    func name(_ wanted: Int, _ item: Int) -> String? {
        var group = wanted
        for _ in 0..<8 {
            if let found = table.find(from: start, key: group << 16 | item) {
                if Recorder.isOn {
                    Recorder.write("read\tdates/names\t\(String(decoding: table.identifier(found.locale), as: UTF8.self))\t\(group >> 8)\t\(group & 255)\t\(item)")
                }
                return table.string(found.reference)
            }
            guard let next = fallback(group) else { return nil }
            group = next
        }
        return nil
    }

    /// The items that a set has. Root has every item of every set, or a fallback to a set that has them.
    func items(_ wanted: Int) -> [Int] {
        guard let root = table.locale("und".utf8) else { return [] }
        let end = table.firstEntry(root) + table.entryCount(root)
        var group = wanted
        for _ in 0..<8 {
            var entry = table.lowerBound(locale: root, key: group << 16)
            var result: [Int] = []
            while entry < end, table.key(entry) >> 16 == group {
                result.append(table.key(entry) & 0xFFFF)
                entry += 1
            }
            if !result.isEmpty { return result }
            guard let next = fallback(group) else { return [] }
            group = next
        }
        return []
    }

    /// The set that root names as "the same as this set", by a binary search in the section of the kind.
    func fallback(_ group: Int) -> Int? {
        let section = table.section
        guard section != 0 else { return nil }
        var low = 0, high = table.u32(section + 4) - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = table.u16(section + 8 + 4 * middle)
            if candidate == group { return table.u16(section + 8 + 4 * middle + 2) }
            if candidate < group { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

extension ICUDateNames {
    // The 4 public functions below all call `resolve`, which is internal. So the object files
    // of an app show which of them the app uses. The manifest tool reads that: a function that
    // takes an identifier at run time needs a list of the locales or calendars to ship.

    /// The names of a calendar and a locale that the code names, for example `.gregorian` and `.de`.
    public func names(for calendar: ICUCalendarIdentifier, in locale: ICULocale) -> CalendarNames {
        named(calendar, String(cString: locale.identifier))
    }

    /// The names of a calendar that the code names, in a locale that is known only at run time.
    public func names(for calendar: ICUCalendarIdentifier, inLocaleIdentifier identifier: String) -> CalendarNames {
        named(calendar, identifier)
    }

    /// The names of a calendar that is known only at run time. The result is nil when the data does not have the calendar.
    public func names(forCalendarIdentifier calendar: String, in locale: ICULocale) -> CalendarNames? {
        resolve(calendar, String(cString: locale.identifier))
    }

    /// The names of a calendar and a locale that are known only at run time. The result is nil when the data does not have the calendar.
    public func names(forCalendarIdentifier calendar: String, inLocaleIdentifier identifier: String) -> CalendarNames? {
        resolve(calendar, identifier)
    }

    func named(_ calendar: ICUCalendarIdentifier, _ locale: String) -> CalendarNames {
        let name = String(cString: calendar.identifier)
        guard let names = resolve(name, locale) else {
            // The app linked the anchor of the calendar, so its data target says that it has the calendar.
            preconditionFailure("the data table of the date names does not have the calendar \(name)")
        }
        return names
    }

    func resolve(_ calendar: String, _ locale: String) -> CalendarNames? {
        let table = TableReader(base: UnsafeRawPointer(self.table))
        precondition(table.isValid(kind: 2), "the data table of the date names has an unknown format")
        let name = calendar.lowercased()
        guard let code = calendarCodes[name], table.section != 0, table.u32(table.section) >> code & 1 == 1 else { return nil }
        let place = LocaleStart(table: table, kind: "dates/names", identifier: locale)
        if Recorder.isOn { Recorder.write("key\tdates/names\tcalendar\t\(name)") }
        return CalendarNames(table: table, start: place.start, calendarCode: code, calendar: name,
                             requestedLocale: place.requested, locale: place.source, isComplete: place.isComplete)
    }
}

/// The codes of the calendars. The same list as in tools/tables.py. A code never changes.
let calendarCodes: [String: Int] = [
    "gregorian": 1, "buddhist": 2, "chinese": 3, "coptic": 4, "dangi": 5, "ethiopic": 6,
    "ethiopic-amete-alem": 7, "generic": 8, "hebrew": 9, "indian": 10, "islamic": 11,
    "islamic-civil": 12, "islamic-rgsa": 13, "islamic-tbla": 14, "islamic-umalqura": 15,
    "iso8601": 16, "japanese": 17, "persian": 18, "roc": 19,
]

// The names of months, days, quarters and eras, and am/pm: the kind "dates/names".
// A key is a calendar, a set and an item (see tools/tables.py).

import CData
import Core
import Plurals

extension DateNames: @unchecked @retroactive Sendable {}
extension CalendarIdentifier: @unchecked @retroactive Sendable {}

/// The width of the names of months, days, quarters and eras.
public enum NameWidth: Int, Sendable, CaseIterable {
    /// "January", "Sunday".
    case wide = 0
    /// "Jan", "Sun".
    case abbreviated
    /// "J", "S".
    case narrow
    /// Only the names of days have this width.
    case short
}

/// Where a name stands: inside a date, or on its own (some languages use other forms, as Russian "января" and
/// "январь").
public enum NameContext: Int, Sendable, CaseIterable {
    /// A name inside a date, for example "5. Januar".
    case format = 0
    /// A name on its own, for example the title of a calendar page.
    case standalone
}

/// The names of one calendar in one locale.
public struct CalendarNames: Sendable {
    package let table: TableReader
    package let start: Int?
    package let calendarCode: Int

    /// The calendar, for example "gregorian".
    public let calendar: String
    /// The locale that the caller asked for, in canonical form.
    package let requestedLocale: String
    /// The locale of the data that the names start from. It is "und" when the data has nothing for the language.
    package let locale: String
    /// True when the names are the same as the full data gives for the locale that the caller asked for.
    /// False when the data does not have the locale, or when a cut removed a part of its data.
    package let isComplete: Bool
    /// The keywords of the identifier that the caller gave (`-u-hc-`, `-u-fw-`, ...).
    var keywords = LocaleKeywords("")
    /// The week rule and the hour cycle of the region of the keyword rg, when the data has it.
    var regionWeekRule: (firstWeekday: Int, minimalDays: Int)?
    var regionHourCycle: String?

    /// The capitalization of names by usage type (contextTransforms), one digit for each: of the nearest locale that has
    /// a table, as ICU4C reads it (item 5 of dates/names).
    func capitalizationFlags() -> [UInt8]? {
        table.find(from: start, key: 5).map { Array(table.string($0.reference).utf8) }
    }

    /// The hour cycle of the locale, for skeletons ("H|H h hB"): of the region of rg, else of the locale.
    func hourCycle() -> String? {
        regionHourCycle ?? table.find(from: start, key: 2).map { table.string($0.reference) }
    }

    /// The names of the months, in the order of the calendar. The Hebrew calendar has 14: the last is the month 7 of a leap year.
    public func months(_ width: NameWidth = .wide, context: NameContext = .format) -> [String] {
        names(type: 0, context, width).map(\.name)
    }

    /// The names of the days of the week. The first is Sunday.
    public func weekdays(_ width: NameWidth = .wide, context: NameContext = .format) -> [String] {
        names(type: 1, context, width).map(\.name)
    }

    /// The names of the quarters: "1st quarter" to "4th quarter".
    public func quarters(_ width: NameWidth = .wide, context: NameContext = .format) -> [String] {
        names(type: 2, context, width).map(\.name)
    }

    /// The names of the eras, each with the number of its era. The numbers of a calendar can have gaps.
    public func eras(_ width: NameWidth = .abbreviated) -> [(era: Int, name: String)] {
        names(type: 3, .format, width).map { (era: $0.item, name: $0.name) }
    }

    /// The names for "am" and "pm".
    public func dayPeriods(_ width: NameWidth = .abbreviated, context: NameContext = .format) -> [String] {
        names(type: 4, context, width).map(\.name)
    }

    /// Every name of one set, with the number of its item.
    public func names(type: Int, _ context: NameContext, _ width: NameWidth) -> [(item: Int, name: String)] {
        let group = calendarCode << 8 | type << 3 | context.rawValue << 2 | width.rawValue
        return items(group).compactMap { item in name(group, item).map { (item, $0) } }
    }

    /// The name of one item: the locale and its parents, then the same for the fallback of the set.
    package func name(_ group: Int, _ item: Int) -> String? {
        CalendarTable(table: table).text(from: start, group: group, item: item, kind: "dates/names")
    }

    /// The items that a set has.
    func items(_ group: Int) -> [Int] { CalendarTable(table: table).items(group) }

    /// The plural rules of the locale for ordinal numbers. nil: the locale has no names for the days of a month.
    func ordinalRules() -> CompiledPluralRules? {
        table.find(from: start, key: 3).map { CompiledPluralRules(table.string($0.reference)) }
    }

    /// The rule that says which day period an hour is in: 26 letters (see DataBuild/tables.py). nil: the locale has no rule.
    func dayPeriodRule() -> [UInt8]? {
        guard let found = table.find(from: start, key: 0) else { return nil }
        let rule = Array(table.string(found.reference).utf8)
        return rule.count == 26 ? rule : nil
    }

    /// The week rule of the locale: the first day of the week (0 is Sunday) and the days that the first week of a year must have.
    func weekRule() -> (firstWeekday: Int, minimalDays: Int) {
        var rule = (firstWeekday: 1, minimalDays: 1)
        if let regional = regionWeekRule {
            rule = regional
        } else if let found = table.find(from: start, key: 1) {
            let digits = Array(table.string(found.reference).utf8)
            if digits.count == 2 { rule = (Int(digits[0]) - 48, Int(digits[1]) - 48) }
        }
        // The keyword fw names the first day of the week (Calendar::setWeekData of ICU4C); the days of the first week stay.
        if let day = keywords["fw"].flatMap({ ["sun", "mon", "tue", "wed", "thu", "fri", "sat"].firstIndex(of: $0) }) { rule.firstWeekday = day }
        return rule
    }

    /// One name by its type (0 months, 1 days, 2 quarters, 3 eras, 4 day periods), for the formatter.
    func name(type: Int, _ context: NameContext, _ width: NameWidth, item: Int) -> String? {
        name(calendarCode << 8 | type << 3 | context.rawValue << 2 | width.rawValue, item)
    }
}

extension DateNames {
    // The 4 public functions below all call `resolve`, which is internal. So the object files
    // of an app show which of them the app uses. The manifest tool reads that: a function that
    // takes an identifier at run time needs a list of the locales or calendars to ship.

    /// The names of a calendar and a locale that the code names, for example `.gregorian` and `.de`.
    @usableFromInline
    package func names(for calendar: CalendarIdentifier, in locale: LocaleIdentifier) -> CalendarNames {
        named(calendar, String(cString: locale.identifier))
    }

    /// The names of a calendar that the code names, in a locale that is known only at run time.
    @usableFromInline
    package func names(for calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> CalendarNames {
        named(calendar, identifier)
    }

    /// The names of a calendar that is known only at run time. The result is nil when the data does not have the calendar.
    @usableFromInline
    package func names(forCalendarIdentifier calendar: String, in locale: LocaleIdentifier) -> CalendarNames? {
        resolve(calendar, String(cString: locale.identifier))
    }

    /// The names of a calendar and a locale that are known only at run time. The result is nil when the data does not have the calendar.
    @usableFromInline
    package func names(forCalendarIdentifier calendar: String, inLocaleIdentifier identifier: String) -> CalendarNames? {
        resolve(calendar, identifier)
    }

    func named(_ calendar: CalendarIdentifier, _ locale: String) -> CalendarNames {
        let name = String(cString: calendar.identifier)
        guard let names = resolve(name, locale) else {
            // The app linked the anchor of the calendar, so its data target says that it has the calendar.
            preconditionFailure("the data table of the date names does not have the calendar \(name)")
        }
        return names
    }

    func resolve(_ calendar: String, _ locale: String) -> CalendarNames? {
        CalendarNames(table: TableReader(table: self.table, locales: self.locales, kind: 2, name: "dates/names"), calendar: calendar, locale: locale)
    }
}

extension CalendarNames {
    /// The names of a calendar in a table of the kind dates/names. nil when the table does not have the calendar.
    init?(table: TableReader, calendar: String, locale: String) {
        let name = calendar.lowercased()
        guard let code = calendarCodes[name], CalendarTable(table: table).has(calendar: code) else { return nil }
        let place = LocaleStart(table: table, kind: "dates/names", identifier: locale)
        if Recorder.isOn { Recorder.write("key\tdates/names\tcalendar\t\(name)") }
        self.init(table: table, start: place.start, calendarCode: code, calendar: name,
                  requestedLocale: place.requested, locale: place.source, isComplete: place.isComplete)
        keywords = LocaleKeywords(locale)
    }
}

/// The codes of the calendars. The same list as in tools/tables.py. A code never changes.
let calendarCodes: [String: Int] = [
    "gregorian": 1, "buddhist": 2, "chinese": 3, "coptic": 4, "dangi": 5, "ethiopic": 6,
    "ethiopic-amete-alem": 7, "generic": 8, "hebrew": 9, "indian": 10, "islamic": 11,
    "islamic-civil": 12, "islamic-rgsa": 13, "islamic-tbla": 14, "islamic-umalqura": 15,
    "iso8601": 16, "japanese": 17, "persian": 18, "roc": 19,
]

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension CalendarNames {
    /// The names of a calendar and a locale that the code names, for example `.gregorian` and `.de`.
    @_alwaysEmitIntoClient
    public init(for calendar: CalendarIdentifier, locale: LocaleIdentifier) {
        self = DateNames.table.names(for: calendar, in: locale)
    }

    /// The names of a calendar that the code names, in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(for calendar: CalendarIdentifier, locale: String) {
        self = DateNames.table.names(for: calendar, inLocaleIdentifier: locale)
    }

    /// The names of a calendar that is known only at run time. The result is nil when the data does not have the calendar.
    @_alwaysEmitIntoClient
    public init?(forCalendarIdentifier calendar: String, locale: LocaleIdentifier) {
        guard let made = DateNames.table.names(forCalendarIdentifier: calendar, in: locale) else { return nil }
        self = made
    }

    /// The names of a calendar and a locale that are known only at run time. The result is nil when the data does not have the calendar.
    @_alwaysEmitIntoClient
    public init?(forCalendarIdentifier calendar: String, locale: String) {
        guard let made = DateNames.table.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale) else { return nil }
        self = made
    }
}

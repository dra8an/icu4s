// Date formatting: a pattern from the kind "dates/patterns", names from "dates/names",
// digits from "numbers", and the fields of the calendar.

import CData
import Core
import NumberingSystems
import RegionalPreferences
internal import Synchronization

extension DateFormat: @unchecked @retroactive Sendable {}

/// The 4 lengths of a date or a time, as CLDR has them.
public enum DateStyle: Int, Sendable, CaseIterable {
    /// "Sunday, January 5, 2025".
    case full = 0
    /// "January 5, 2025".
    case long
    /// "Jan 5, 2025".
    case medium
    /// "1/5/25".
    case short
}

/// How a text starts (ICU4C's UDisplayContext of the type capitalization): as the data has it; with a capital letter at
/// the start of a sentence; or, as the locale says for the kind of its first field (CLDR's contextTransforms), with a
/// capital in a list or menu, or in a text that stands alone.
public enum DateCapitalization: Sendable {
    /// As the data has it.
    case none
    /// With a capital letter, for the start of a sentence.
    case beginningOfSentence
    /// As the locale writes it in a list or a menu.
    case uiListOrMenu
    /// As the locale writes it on its own, as in a calendar's title.
    case standalone
}

/// One part of a date pattern: text as it is, or a field (a letter and how many times it is written).
enum PatternItem: Sendable, Equatable {
    case literal(String)
    case field(UInt8, Int)
}

enum DatePattern {
    /// Whether a pattern has the year character 年 outside quotes (ICU4C's fHasHanYearChar).
    static func hasHanYearCharacter(_ pattern: String) -> Bool {
        var quoted = false
        for c in pattern.unicodeScalars {
            if c == "'" { quoted.toggle() } else if c == "\u{5E74}" && !quoted { return true }
        }
        return false
    }

    /// The parts of a pattern. Letters are fields. Text between single quotes is literal; 2 single quotes are one.
    static func parse(_ pattern: String) -> [PatternItem] {
        var items: [PatternItem] = []
        var literal = ""
        var quoted = false
        let scalars = Array(pattern.unicodeScalars)
        var index = 0
        func isLetter(_ scalar: UnicodeScalar) -> Bool { (scalar.value >= 65 && scalar.value <= 90) || (scalar.value >= 97 && scalar.value <= 122) }
        while index < scalars.count {
            let scalar = scalars[index]
            if scalar == "'" {
                if index + 1 < scalars.count, scalars[index + 1] == "'" {
                    literal.unicodeScalars.append("'")
                    index += 2
                } else {
                    quoted.toggle()
                    index += 1
                }
            } else if !quoted, isLetter(scalar) {
                var count = 1
                while index + count < scalars.count, scalars[index + count] == scalar { count += 1 }
                if !literal.isEmpty { items.append(.literal(literal)); literal = "" }
                items.append(.field(UInt8(scalar.value), count))
                index += count
            } else {
                literal.unicodeScalars.append(scalar)
                index += 1
            }
        }
        if !literal.isEmpty { items.append(.literal(literal)) }
        return items
    }

    /// A date-time pattern from its glue pattern: {1} is the date, {0} is the time.
    /// The rules are those of the simple formatter of ICU: a single quote before a brace starts
    /// quoted text, 2 single quotes are one, and any other single quote stays as it is.
    static func combine(glue: String, date: String, time: String) -> String {
        var out = ""
        let scalars = Array(glue.unicodeScalars)
        var index = 0, quoted = false
        while index < scalars.count {
            let scalar = scalars[index]
            let next: UnicodeScalar? = index + 1 < scalars.count ? scalars[index + 1] : nil
            if quoted {
                if scalar == "'" { quoted = false } else { out.unicodeScalars.append(scalar) }
                index += 1
            } else if scalar == "'", next == "'" {
                out += "'"
                index += 2
            } else if scalar == "'", next == "{" || next == "}" {
                quoted = true
                index += 1
            } else if scalar == "{", index + 2 < scalars.count, scalars[index + 2] == "}", next == "0" || next == "1" {
                out += next == "0" ? time : date
                index += 3
            } else {
                out.unicodeScalars.append(scalar)
                index += 1
            }
        }
        return out
    }
}

/// Formats points in time with one pattern, in one calendar and one locale.
public struct DatePatternFormatter: Sendable {
    // Overnight T3, decision 194: the state is one final class of lets (the rule on types in CLAUDE.md), so that a copy
    // of the formatter is one reference. Setting `capitalization` makes a new state: a set-up, not one for each date.
    @usableFromInline package var state: DatePatternState

    /// The pattern, in the syntax of CLDR, for example "EEEE, d. MMMM y".
    public var pattern: String { state.pattern }
    /// The calendar, for example "gregorian".
    public var calendar: String { state.calendar }
    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { state.requestedLocale }
    /// True when the patterns, the names and the numbers are the same as the full data gives for the locale.
    package var isComplete: Bool { state.isComplete }
    /// The numbering system of the numbers, for example "latn".
    public var numberingSystem: String { digits.system }
    /// The letters of the pattern that this version does not format yet. Their place in the result is empty.
    public var unsupportedFields: [Character] { state.unsupportedFields }

    var items: [PatternItem] { state.items }
    var names: CalendarNames { state.names }
    var digits: Digits { state.digits }
    /// The function of the calendar: the fields of a point in time.
    var calendarFunction: icu4s_calendar_function { state.calendarFunction }
    /// The numbering systems that CLDR gives for single fields of the pattern, for example the months of Hawaiian in roman numerals.
    package var fieldDigits: [UInt8: Digits] { state.fieldDigits }
    /// At the start of a sentence: the first field's text starts with a capital (SimpleDateFormat::subFormat, field 0).
    /// How the text starts: the first field gets a capital at the start of a sentence, and in a list or menu or
    /// alone where the locale says so (`setContext` of ICU4C's SimpleDateFormat).
    public var capitalization: DateCapitalization {
        get { state.capitalization }
        set { state = state.with(capitalization: newValue) }
    }

    /// True when the pattern shows minutes, and seconds. "Noon" is only for 12:00 as the pattern shows it.
    var hasMinute: Bool { state.hasMinute }
    var hasSecond: Bool { state.hasSecond }
    /// Which day period each hour is in, for the pattern letter B (see DataBuild/tables.py). nil: the locale has no rule.
    var dayPeriodRule: [UInt8]? { state.dayPeriodRule }

    /// The week rule of the locale, for the pattern letters Y, w, W, e and c.
    var weekRule: (firstWeekday: Int, minimalDays: Int) { state.weekRule }

    static let supported = Set("GyYuUrMLldDFgwWEecQqabBhHKkmsSAzZOXxVv".utf8)

    /// The week fields of a date, as ICU4C computes them.
    struct Weeks {
        var weekOfYear = 0, yearOfWeek = 0, weekOfMonth = 0, localWeekday = 0

        init(_ fields: DateFields, _ rule: (firstWeekday: Int, minimalDays: Int)) {
            let first = rule.firstWeekday, minimal = rule.minimalDays
            /// The week number of a day in a period (a year or a month), from the day in the period and its day of the week.
            func weekNumber(_ desiredDay: Int, _ dayOfPeriod: Int, _ weekday: Int) -> Int {
                var periodStart = (weekday - first - dayOfPeriod + 1) % 7
                if periodStart < 0 { periodStart += 7 }
                let week = (desiredDay + periodStart - 1) / 7
                return 7 - periodStart >= minimal ? week + 1 : week
            }
            let weekday = fields.weekday, dayOfYear = fields.dayOfYear
            let relative = (weekday + 7 - first) % 7
            localWeekday = relative + 1
            let relativeOfFirstDay = (weekday - (dayOfYear - 1) % 7 + 14 - first) % 7
            var week = (dayOfYear - 1 + relativeOfFirstDay) / 7
            if 7 - relativeOfFirstDay >= minimal { week += 1 }
            yearOfWeek = fields.extendedYear
            if week == 0 {
                // The day is in the last week of the year before.
                week = weekNumber(dayOfYear + fields.daysInPreviousYear, dayOfYear + fields.daysInPreviousYear, weekday)
                yearOfWeek -= 1
            } else if dayOfYear >= fields.daysInYear - 5 {
                // The day can be in the first week of the next year.
                var lastRelative = (relative + fields.daysInYear - dayOfYear) % 7
                if lastRelative < 0 { lastRelative += 7 }
                if 6 - lastRelative >= minimal && dayOfYear + 7 - relative > fields.daysInYear {
                    week = 1
                    yearOfWeek += 1
                }
            }
            weekOfYear = week
            weekOfMonth = weekNumber(fields.day, fields.day, weekday)
        }
    }

    /// The week rule for the fields of a date: of the locale, or of the calendar when it has one of its own (ISO 8601:
    /// Monday and 4 days). As ICU4C's ISO8601Calendar, the keyword fw or rg of the locale keeps its first day.
    func effectiveWeekRule(_ fields: DateFields) -> (firstWeekday: Int, minimalDays: Int) {
        guard let own = fields.weekRule else { return weekRule }
        let keyword = names.keywords["fw"] != nil || names.keywords["rg"] != nil
        return (keyword ? weekRule.firstWeekday : own.firstWeekday, own.minimalDays)
    }

    /// The week of the formatter's calendar and locale (the attributes UCAL_FIRST_DAY_OF_WEEK and
    /// UCAL_MINIMAL_DAYS_IN_FIRST_WEEK of ICU4C's calendar): the first day of the week, 0 Sunday to 6 Saturday, and the
    /// days of a year that its first week must have. The keywords fw and rg of the locale count.
    public var week: (firstWeekday: Int, minimalDays: Int) {
        var fields = icu4s_date_fields()
        calendarFunction(0, 0, &fields)
        return effectiveWeekRule(DateFields(fields))
    }

    static let dateLetters = Set("GyYuUrQqMLlwWdDFgEec".utf8)

    /// Whether the pattern has an hour of a 12-hour clock (the field h or K, not a letter in quotes).
    package var hasTwelveHourField: Bool {
        items.contains { if case .field(let letter, _) = $0 { return letter == UInt8(ascii: "h") || letter == UInt8(ascii: "K") } else { return false } }
    }

    init(pattern: String, names: CalendarNames, digits: Digits, fieldDigits: [UInt8: Digits] = [:], calendarFunction: @escaping icu4s_calendar_function, isComplete: Bool,
         capitalization: DateCapitalization = .none) {
        let items = DatePattern.parse(pattern)
        var minute = false, second = false, flexible = false
        for case .field(let letter, _) in items {
            if letter == UInt8(ascii: "m") { minute = true }
            if letter == UInt8(ascii: "s") { second = true }
            if letter == UInt8(ascii: "B") { flexible = true }
        }
        var missing: [Character] = []
        for case .field(let letter, let count) in items {
            if !DatePatternFormatter.supported.contains(letter) || !(fieldDigits[letter]?.isSupported ?? true) {
                let character = Character(UnicodeScalar(letter))
                if !missing.contains(character) { missing.append(character) }
            }
        }
        state = DatePatternState(pattern: pattern, calendar: names.calendar, requestedLocale: names.requestedLocale, isComplete: isComplete,
                                 unsupportedFields: missing, items: items, names: names, digits: digits, calendarFunction: calendarFunction,
                                 fieldDigits: fieldDigits, capitalization: capitalization, hasMinute: minute, hasSecond: second,
                                 dayPeriodRule: flexible ? names.dayPeriodRule() : nil, weekRule: names.weekRule())
    }

    /// The numbering systems of a pattern, from the text that CLDR has for it: "hebr" is for every
    /// field of the pattern, "M=romanlow" for one letter, "y=jpanyear;d=hanidays" for 2. A numbering for every field of
    /// a date pattern is also under the key 0, no letter: ICU4C's fDateOverride, which writes a Hebrew year without
    /// its 5000 (see `year`).
    static func fieldDigits(_ numbers: String, letters: Set<UInt8>, pattern: String, table: NumbersTable, from start: Int?) -> [UInt8: Digits] {
        var result: [UInt8: Digits] = [:]
        for part in numbers.split(separator: ";") {
            let sides = part.split(separator: "=", maxSplits: 1).map(String.init)
            if sides.count == 2, let letter = sides[0].utf8.first {
                result[letter] = table.digits(of: sides[1], from: start)
            } else if sides.count == 1 {
                for case .field(let letter, _) in DatePattern.parse(pattern) where letters.contains(letter) { result[letter] = table.digits(of: sides[0], from: start) }
                if letters.contains(UInt8(ascii: "y")) { result[0] = table.digits(of: sides[0], from: start) }
            }
        }
        return result
    }

    /// The text of a point in time: seconds from 1 January 1970 UTC, shown at an offset from UTC in seconds.
    /// A time zone field of the pattern (z, O, ...) is the offset with the words of root: "GMT+01:00".
    public func format(secondsSince1970 given: Double, offsetFromUTC: Int = 0) -> String {
        let secondsSince1970 = DatePatternFormatter.pinned(given)
        var fields = icu4s_date_fields()
        calendarFunction(secondsSince1970, Int32(offsetFromUTC), &fields)
        return format(DateFields(fields), ZoneContext(zone: nil, seconds: secondsSince1970, offset: offsetFromUTC, daylight: 0))
    }

    /// The text of a point in time in a time zone: seconds from 1 January 1970 UTC.
    /// A time zone field of the pattern is a name of the zone in the locale, or its offset.
    public func format(secondsSince1970 given: Double, in zone: TimeZoneRules) -> String {
        let (fields, context) = fields(secondsSince1970: given, in: zone)
        return format(fields, context)
    }

    /// The fields of a point in time in a time zone, in the calendar of the formatter, and the zone for the zone fields.
    package func fields(secondsSince1970 given: Double, in zone: TimeZoneRules) -> (DateFields, ZoneContext) {
        let secondsSince1970 = DatePatternFormatter.pinned(given)
        let offset = zone.offset(atSecondsSince1970: secondsSince1970)
        let total = offset.standard + offset.daylight
        var fields = icu4s_date_fields()
        calendarFunction(secondsSince1970, Int32(total), &fields)
        return (DateFields(fields), ZoneContext(zone: zone, seconds: secondsSince1970, offset: total, daylight: offset.daylight))
    }

    /// The fields of a point in time at an offset from UTC, in the calendar of the formatter.
    package func fields(secondsSince1970 given: Double, offsetFromUTC: Int) -> DateFields {
        var fields = icu4s_date_fields()
        calendarFunction(DatePatternFormatter.pinned(given), Int32(offsetFromUTC), &fields)
        return DateFields(fields)
    }

    /// A point in time within ICU4C's range (MIN_MILLIS, MAX_MILLIS: ±0x7F000000 Julian days from the epoch's
    /// Julian day 2,440,588, about 5.8 million years): ICU4C's calendars, lenient by default, pin a time outside it.
    package static func pinned(_ seconds: Double) -> Double {
        let low = Double((-0x7F00_0000 - 2_440_588) * 86_400), high = Double((0x7F00_0000 - 2_440_588) * 86_400)
        return seconds.isNaN ? 0 : min(max(seconds, low), high)
    }

    package func format(_ fields: DateFields, _ zone: ZoneContext) -> String { format(fields, zone, capitalization: capitalization) }

    /// `format` with another capitalization, without a copy of the formatter to set it (S2, 2026-11-24: the interval
    /// formatter copied this large struct for every date it wrote).
    package func format(_ fields: DateFields, _ zone: ZoneContext, capitalization: DateCapitalization) -> String {
        var out = "", first = true
        for item in items {
            switch item {
            case .literal(let text): out += text
            case .field(let letter, let count):
                var text = DatePatternFormatter.isZoneLetter(letter) ? zoneText(letter, count, zone)
                    : letter == UInt8(ascii: "g") ? julianDay(count, zone) : self.text(of: letter, count, fields)
                if first && capitalizes(letter, count, capitalization) { text = DatePatternFormatter.titlecased(text, language: names.requestedLocale) }
                first = false
                out += text
            }
        }
        return out
    }

    /// Whether the first field gets a capital (SimpleDateFormat::subFormat): always at the start of a sentence; in a list
    /// or menu and alone, as the locale's contextTransforms say for the usage type of the field.
    func capitalizes(_ letter: UInt8, _ count: Int, _ capitalization: DateCapitalization) -> Bool {
        switch capitalization {
        case .none: return false
        case .beginningOfSentence: return true
        case .uiListOrMenu, .standalone:
            guard let usage = DatePatternFormatter.capitalizationUsage(letter, count, calendar: names.calendar),
                  let flags = names.capitalizationFlags(), usage < flags.count else { return false }
            return (Int(flags[usage]) - 48) & (capitalization == .uiListOrMenu ? 1 : 2) != 0
        }
    }

    /// The usage type of a field, its place in the digits of the capitalization value (DataBuild/tables.py,
    /// CAPITALIZATION_USAGES): months and days by their form and width, eras by width. nil for the others (numbers;
    /// the zones, for which CLDR has no capitalization).
    static func capitalizationUsage(_ letter: UInt8, _ count: Int, calendar: String) -> Int? {
        switch UnicodeScalar(letter) {
        case "G": return calendar == "chinese" || calendar == "dangi" ? nil : count == 5 ? 8 : count == 4 ? 6 : 7
        case "M": return count == 5 ? 2 : count >= 3 ? 0 : nil
        case "L": return count == 5 ? 2 : count >= 3 ? 1 : nil
        case "E": return count == 5 ? 5 : 3
        case "e": return count < 3 ? nil : count == 5 ? 5 : 3
        case "c": return count < 3 ? nil : count == 5 ? 5 : 4
        default: return nil
        }
    }

    /// The capitalization of the relative day names of the locale ("today"): 1 in a list or menu, 2 alone (item 6 of dates/names).
    package var relativeCapitalization: Int {
        names.table.find(from: names.start, key: 6).map { Int(names.table.string($0.reference).utf8.first ?? 48) - 48 } ?? 0
    }

    /// toTitle of ICU4C for the first letter of a text that starts in lower case, with the rules of tr and az ("i" is "İ").
    package static func titlecased(_ text: String, language locale: String) -> String {
        guard let first = text.unicodeScalars.first, first.properties.isLowercase else { return text }
        let language = locale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? ""
        let rest = text.unicodeScalars.dropFirst()
        return (first == "i" && (language == "tr" || language == "az") ? "\u{130}" : first.properties.titlecaseMapping) + String(rest)
    }

    /// The same formatter with another pattern; the numbering systems of fields stay (applyPattern of ICU4C).
    package func replacingPattern(_ pattern: String, adding more: [UInt8: Digits] = [:]) -> DatePatternFormatter {
        DatePatternFormatter(pattern: pattern, names: names, digits: digits, fieldDigits: fieldDigits.merging(more) { old, _ in old },
                             calendarFunction: calendarFunction, isComplete: isComplete, capitalization: capitalization)
    }

    /// applyPattern of ICU4C for the Japanese calendar of ja: the year is written "元" (gannen) exactly when the new
    /// pattern has the year character 年. `gannen`: the numbering of the year in that case; nil for any other calendar
    /// or language, where this is `replacingPattern`.
    package func applyingPattern(_ pattern: String, gannen: Digits?) -> DatePatternFormatter {
        guard let gannen else { return replacingPattern(pattern) }
        return DatePatternFormatter(pattern: pattern, names: names, digits: digits,
                             fieldDigits: DatePattern.hasHanYearCharacter(pattern) ? [UInt8(ascii: "y"): gannen] : [:],
                             calendarFunction: calendarFunction, isComplete: isComplete, capitalization: capitalization)
    }

    /// A letter of a time zone field: z, Z, O, v, V, X, x (by a switch; S2, 2026-11-24: a set hashed the letter of every
    /// field).
    static func isZoneLetter(_ letter: UInt8) -> Bool {
        switch letter {
        case UInt8(ascii: "z"), UInt8(ascii: "Z"), UInt8(ascii: "O"), UInt8(ascii: "v"), UInt8(ascii: "V"), UInt8(ascii: "X"), UInt8(ascii: "x"): return true
        default: return false
        }
    }

    /// The width of a name for a count of letters: 4 is wide, 5 is narrow, 6 is short, less is abbreviated.
    /// The pattern letter g: the Julian day number of the local date (ICU4C's UCAL_JULIAN_DAY: 1970-01-01 is 2440588).
    private func julianDay(_ count: Int, _ zone: ZoneContext) -> String {
        let day = ((zone.seconds + Double(zone.offset)) / 86_400).rounded(.down)
        let digits = fieldDigits.isEmpty ? self.digits : fieldDigits[UInt8(ascii: "g")] ?? self.digits
        return digits.signed(Int(day) + 2_440_588, minimum: min(count, 10))
    }

    /// ICU4C's index of the month (UCAL_MONTH), from 0. In the Hebrew calendar it is the item of the month's name: Adar is
    /// 6 also in a common year and Elul 12; Adar II has the name item 13 and the index 6.
    private func monthIndex(_ fields: DateFields) -> Int {
        fields.monthName.map { $0 == 13 ? 6 : $0 } ?? fields.month - 1
    }

    /// A year (y) or a year of the week (Y). 2 letters: the last 2 digits; a year below 0 keeps its sign, as in ICU4C
    /// (-1 is "-01"). Numbers by a rule (roman) have no maximum of digits in ICU4C, so they show the whole year.
    private func year(_ value: Int, _ count: Int, _ digits: Digits) -> String {
        var value = value
        // When the whole date pattern is in Hebrew letters, a year of the current thousand is written without the 5000,
        // for y and Y, as ICU4C does (its fDateOverride); not for "y=hebr" or the locale's keyword nu=hebr, which keep it
        // (ICU4C 80, the code review of 2026-11-29: Y kept the 5000, and the check was on the field's digits).
        if fieldDigits[0]?.system == "hebr", value > 5000, value < 6000 {
            value -= 5000
            if !digits.isPositional { return digits.text(value) }
        }
        if count == 2, digits.isPositional { return (value < 0 ? digits.minusSign : "") + digits.text(abs(value) % 100, minimum: 2) }
        return digits.signed(value, minimum: min(count, 10))
    }

    private func width(_ count: Int) -> NameWidth {
        count == 4 ? .wide : count == 5 ? .narrow : count == 6 ? .short : .abbreviated
    }

    private func text(of letter: UInt8, _ count: Int, _ fields: DateFields) -> String {
        // The digits of the field: the dictionary only when it has entries (S2, 2026-11-24: hashed for every field).
        let digits = fieldDigits.isEmpty ? self.digits : fieldDigits[letter] ?? self.digits
        // On the byte (S2, 2026-11-24: a switch on a Character compares grapheme clusters).
        switch letter {
        case UInt8(ascii: "G"):
            // The era of the Chinese calendar is a cycle of 60 years. It has no name: ICU4C writes its number.
            // A cycle before the first (far in the past) has the minus sign of the locale, as a number in ICU4C.
            if names.calendar == "chinese" || names.calendar == "dangi" { return digits.signed(fields.era, minimum: 1) }
            // 6 letters and more: abbreviated, as ICU4C (only 4 and 5 are other widths).
            return names.name(type: 3, .format, width(count > 5 ? 3 : count), item: fields.era) ?? ""
        case UInt8(ascii: "l"):
            // An old letter for the leap month of the Chinese calendar. ICU4C reads it and writes nothing.
            return ""
        case UInt8(ascii: "U"):
            // The name of the year in its cycle of 60 years. A calendar with no such names: the year, as for "y".
            if let name = names.name(names.calendarCode << 8 | 40, fields.year - 1) { return name }
            return text(of: UInt8(ascii: "y"), count, fields)
        case UInt8(ascii: "y"):
            return year(fields.year, count, digits)
        case UInt8(ascii: "u"):
            return digits.signed(fields.extendedYear, minimum: min(count, 10))
        case UInt8(ascii: "r"):
            return digits.signed(fields.relatedYear, minimum: min(count, 10))
        case UInt8(ascii: "M"), UInt8(ascii: "L"):
            let standalone = letter == UInt8(ascii: "L")
            // 6 letters and more: the number with that many digits, as ICU4C: of its index of the month, where 1 or 2
            // letters count the months.
            let month = count <= 2 ? digits.text(fields.month, minimum: min(count, 10))
                : count > 5 ? digits.text(monthIndex(fields) + 1, minimum: min(count, 10))
                : names.name(type: 0, standalone ? .standalone : .format, width(min(count, 5)), item: fields.monthName ?? fields.month - 1) ?? ""
            guard fields.isLeapMonth else { return month }
            // A leap month of the Chinese calendar: the pattern of the locale around the number or the name ("闰{0}", "{0}bis").
            // The sets: 41 to 43 in a date (wide, abbreviated, narrow), 44 to 46 alone, 47 for a number (also with 6
            // letters and more, as ICU4C).
            let set = count <= 2 || count > 5 ? 47 : (standalone ? 44 : 41) + (count == 3 ? 1 : count == 4 ? 0 : 2)
            guard let pattern = names.name(names.calendarCode << 8 | set, 0) else { return month }
            return DatePattern.combine(glue: pattern, date: "", time: month)
        case UInt8(ascii: "d"):
            guard count >= 3, fields.day >= 1 else { return digits.text(fields.day, minimum: min(count, 10)) }
            // The day as a name ("1st", "1er"), in the locales that have such names: the name of the day itself, or
            // else the pattern for the plural category of the day as an ordinal number, or else for "other".
            let group = names.calendarCode << 8 | 48
            if let name = names.name(group, 100 + fields.day), !name.isEmpty { return name }
            let number = digits.text(fields.day)
            let category = names.ordinalRules()?.category(PluralOperands(fields.day)) ?? .other
            let index = category.formIndex
            guard let pattern = [names.name(group, index), names.name(group, 5)].compactMap({ $0 }).first(where: { !$0.isEmpty }) else { return number }
            return DatePattern.combine(glue: pattern, date: "", time: number)
        case UInt8(ascii: "D"):
            return digits.text(fields.dayOfYear, minimum: min(count, 10))
        case UInt8(ascii: "E"):
            return names.name(type: 1, .format, width(count), item: fields.weekday) ?? ""
        case UInt8(ascii: "e"), UInt8(ascii: "c"):
            // 1 or 2 letters: the number of the day in the week of the locale, from 1. ICU4C pads "ee" to 2 digits
            // but not "cc".
            if count <= 2 {
                return digits.text(Weeks(fields, effectiveWeekRule(fields)).localWeekday, minimum: letter == UInt8(ascii: "c") ? 1 : count)
            }
            return names.name(type: 1, letter == UInt8(ascii: "e") ? .format : .standalone, width(count), item: fields.weekday) ?? ""
        case UInt8(ascii: "Y"):
            // The year of the week: the last days of a year can be in the first week of the next year.
            let year = Weeks(fields, effectiveWeekRule(fields)).yearOfWeek
            return self.year(year, count, digits)
        case UInt8(ascii: "w"):
            return digits.text(Weeks(fields, effectiveWeekRule(fields)).weekOfYear, minimum: min(count, 10))
        case UInt8(ascii: "W"):
            return digits.text(Weeks(fields, effectiveWeekRule(fields)).weekOfMonth, minimum: min(count, 10))
        case UInt8(ascii: "F"):
            return digits.text((fields.day - 1) / 7 + 1, minimum: min(count, 10))
        case UInt8(ascii: "Q"), UInt8(ascii: "q"):
            // ICU4C: its index of the month / 3 (in the Hebrew calendar Elul is in quarter 5).
            let quarter = monthIndex(fields) / 3
            if count <= 2 { return digits.text(quarter + 1, minimum: min(count, 10)) }
            return names.name(type: 2, letter == UInt8(ascii: "Q") ? .format : .standalone, width(min(count, 5)), item: quarter) ?? ""
        case UInt8(ascii: "a"):
            return names.name(type: 4, .format, width(count > 5 ? 3 : count), item: fields.hour < 12 ? 0 : 1) ?? ""
        case UInt8(ascii: "b"):
            // "noon" when the time, as the pattern shows it, is 12:00. ICU4C does not write "midnight".
            let wide: NameWidth = count <= 3 ? .abbreviated : count == 5 ? .narrow : .wide
            if fields.hour == 12, !hasMinute || fields.minute == 0, !hasSecond || fields.second == 0,
               let noon = names.name(type: 4, .format, wide, item: 3) {
                return noon
            }
            return text(of: UInt8(ascii: "a"), count, fields)
        case UInt8(ascii: "B"):
            // The day period of the hour by the rule of the locale: "in the morning", "at night".
            guard let rule = dayPeriodRule else { return text(of: UInt8(ascii: "a"), count, fields) }
            let wide: NameWidth = count <= 3 ? .abbreviated : count == 5 ? .narrow : .wide
            let exact = (!hasMinute || fields.minute == 0) && (!hasSecond || fields.second == 0)
            let ofHour = Int(rule[2 + fields.hour]) - 97
            var item = ofHour
            if fields.hour == 0 && exact && rule[0] == UInt8(ascii: "M") { item = 2 }
            if fields.hour == 12 && exact && rule[1] == UInt8(ascii: "N") { item = 3 }
            // ICU4C does not write "midnight"; and "noon" with no name is the period of its hour.
            var name = item >= 3 ? names.name(type: 4, .format, wide, item: item) : nil
            if name == nil && (item == 2 || item == 3) {
                item = ofHour
                name = item >= 2 ? names.name(type: 4, .format, wide, item: item) : nil
            }
            return name ?? text(of: UInt8(ascii: "a"), count, fields)
        case UInt8(ascii: "h"):
            return digits.text(fields.hour % 12 == 0 ? 12 : fields.hour % 12, minimum: min(count, 10))
        case UInt8(ascii: "H"):
            return digits.text(fields.hour, minimum: min(count, 10))
        case UInt8(ascii: "K"):
            return digits.text(fields.hour % 12, minimum: min(count, 10))
        case UInt8(ascii: "k"):
            return digits.text(fields.hour == 0 ? 24 : fields.hour, minimum: min(count, 10))
        case UInt8(ascii: "m"):
            return digits.text(fields.minute, minimum: min(count, 10))
        case UInt8(ascii: "s"):
            return digits.text(fields.second, minimum: min(count, 10))
        case UInt8(ascii: "S"):
            // The first digits of the fraction of the second, cut, not rounded. As every number field of ICU4C's
            // SimpleDateFormat, a number of at most 10 digits (its maxIntCount): the zeros after the milliseconds too
            // (found 2026-11-25 by the date monkey with another seed: "AAAAAAAAAAAAAAA" has 10 digits, not 15).
            let three = digits.text(fields.millisecond, minimum: 3)
            return count <= 3 ? String(three.prefix(count)) : three + digits.text(0, minimum: min(count - 3, 10))
        case UInt8(ascii: "A"):
            return digits.text(((fields.hour * 60 + fields.minute) * 60 + fields.second) * 1000 + fields.millisecond, minimum: min(count, 10))
        default:
            return ""
        }
    }
}

extension DateFormat {
    // The public functions below all call `resolve`, which is internal. So the object files of an
    // app show which of them the app uses. The manifest tool reads that: a function that takes a
    // locale identifier at run time needs a list of the locales to ship.
    //
    // A calendar is always a value that the code names (`.gregorian`): the value brings the code of
    // the calendar into the app. For a calendar that is known only at run time, the app gives the
    // calendars to choose from (`among: [.gregorian, .japanese]`); these are the calendars that ship.

    /// A formatter for a date style, a time style, or both, with a calendar and a locale that the code names.
    @usableFromInline
    package func formatter(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, in locale: LocaleIdentifier) -> DatePatternFormatter {
        named(date, time, nil, calendar, String(cString: locale.identifier))
    }

    /// A formatter with a calendar that the code names, in a locale that is known only at run time.
    @usableFromInline
    package func formatter(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> DatePatternFormatter {
        named(date, time, nil, calendar, identifier)
    }

    /// A formatter with a calendar that is known only at run time, one of the calendars that the code names.
    /// The result is nil when the identifier is none of them.
    @usableFromInline
    package func formatter(date: DateStyle? = nil, time: DateStyle? = nil, calendarIdentifier: String, among calendars: [CalendarIdentifier], in locale: LocaleIdentifier) -> DatePatternFormatter? {
        chosen(calendarIdentifier, calendars).flatMap { resolve(date, time, nil, $0, String(cString: locale.identifier)) }
    }

    /// A formatter with a calendar and a locale that are known only at run time. The calendar is one of the
    /// calendars that the code names. The result is nil when the identifier is none of them.
    @usableFromInline
    package func formatter(date: DateStyle? = nil, time: DateStyle? = nil, calendarIdentifier: String, among calendars: [CalendarIdentifier], inLocaleIdentifier identifier: String) -> DatePatternFormatter? {
        chosen(calendarIdentifier, calendars).flatMap { resolve(date, time, nil, $0, identifier) }
    }

    /// A formatter for a skeleton: the fields to show, in any order, for example "yMMMd" or "jm".
    /// The pattern is the best one that the locale has for these fields: "d. MMM y" in German.
    @usableFromInline
    package func formatter(skeleton: String, options: SkeletonOptions = [], calendar: CalendarIdentifier, in locale: LocaleIdentifier) -> DatePatternFormatter {
        named(nil, nil, nil, calendar, String(cString: locale.identifier), choose: DateFormat.best(skeleton, options))
    }

    /// A formatter for a skeleton, in a locale that is known only at run time.
    @usableFromInline
    package func formatter(skeleton: String, options: SkeletonOptions = [], calendar: CalendarIdentifier, inLocaleIdentifier identifier: String) -> DatePatternFormatter {
        named(nil, nil, nil, calendar, identifier, choose: DateFormat.best(skeleton, options))
    }

    /// A formatter for a skeleton, with a calendar that is known only at run time, one of the calendars that the code names.
    @usableFromInline
    package func formatter(skeleton: String, options: SkeletonOptions = [], calendarIdentifier: String, among calendars: [CalendarIdentifier], inLocaleIdentifier identifier: String) -> DatePatternFormatter? {
        chosen(calendarIdentifier, calendars).flatMap { resolve(nil, nil, nil, $0, identifier, choose: DateFormat.best(skeleton, options)) }
    }

    /// A formatter for a pattern in the syntax of CLDR, for example "d MMM y". `numbering`: numbering systems for the
    /// fields of the pattern, as ICU4C's override of SimpleDateFormat: "hanidec" for every number, "y=hanidec;M=hans"
    /// for the fields of single letters.
    @usableFromInline
    package func formatter(pattern: String, calendar: CalendarIdentifier, inLocaleIdentifier identifier: String, numbering: String? = nil) -> DatePatternFormatter {
        named(nil, nil, pattern, calendar, identifier, numbering: numbering)
    }

    /// A formatter for a pattern, with a calendar that is known only at run time, one of the calendars that the code names.
    @usableFromInline
    package func formatter(pattern: String, calendarIdentifier: String, among calendars: [CalendarIdentifier], inLocaleIdentifier identifier: String,
                          numbering: String? = nil) -> DatePatternFormatter? {
        chosen(calendarIdentifier, calendars).flatMap { resolve(nil, nil, pattern, $0, identifier, numbering: numbering) }
    }

    // Decision 71.
    /// The calendar that a locale asks for, as ICU4C's Calendar::getCalendarTypeFromLocale finds it: the keyword
    /// `-u-ca-` (or `@calendar=`) when it names a calendar, else the first calendar that the region of the locale
    /// prefers ("persian" for "fa", "buddhist" for "th"; the region of the keyword `-u-rg-` first), else "gregorian". A formatter takes it as its calendar
    /// identifier; the formatter itself never reads the keyword.
    public func calendarIdentifier(ofLocaleIdentifier identifier: String) -> String {
        let keywords = LocaleKeywords(identifier)
        if let keyword = keywords["ca"], keyword != "generic", calendarCodes[keyword] != nil { return keyword }
        return preferredCalendarIdentifiers(ofLocaleIdentifier: identifier).first ?? "gregorian"
    }

    /// The calendars that the region of a locale prefers, in order (ucal_getKeywordValuesForLocale of ICU4C with
    /// commonlyUsed): "th" is ["buddhist", "gregorian"]. The region is that of the keyword rg, else of the identifier,
    /// else the likely region of its language. The keyword ca does not change the list.
    public func preferredCalendarIdentifiers(ofLocaleIdentifier identifier: String) -> [String] {
        let keywords = LocaleKeywords(identifier)
        // The keyword rg, or the region of an identifier that the data does not have: the calendars of the region.
        let table = TableReader(table: names, locales: locales, kind: 2, name: "dates/names")
        let place = LocaleStart(table: table, kind: "dates/names", identifier: identifier)
        let preferences = RegionPreferences(table: regions, locales: locales)
        if let region = preferences.region(of: identifier, keywords: keywords, isExact: place.isExact, subdivision: true),
           let calendars = preferences.calendars(region) {
            return calendars
        }
        let own = table.find(from: place.start, key: 4).map { table.string($0.reference) } ?? "gregorian"
        return own.split(separator: " ").map(String.init)
    }

    /// True when the lookup of an identifier starts at a locale of another region or language than the identifier's
    /// (SimpleDateFormat::construct of ICU4C, which then makes the time styles with the pattern generator).
    static func fallsBackAcross(_ identifier: String, _ place: LocaleStart, aliasOf: String? = nil) -> Bool {
        guard !place.isExact || aliasOf != nil else { return false }
        let parts = canonicalLocale(identifier).split(separator: "-").map(String.init)
        guard let language = parts.first, language != "und" else { return false }
        func region(_ items: [String]) -> String? {
            items.dropFirst().first { ($0.count == 2 && $0.allSatisfy(\.isLetter)) || ($0.count == 3 && $0.allSatisfy(\.isNumber)) }
        }
        let found = (aliasOf ?? place.found).split(separator: "-").map(String.init)
        if found.first != language { return true }
        if let wanted = region(parts), region(found) != wanted { return true }
        return false
    }

    package func chosen(_ identifier: String, _ calendars: [CalendarIdentifier]) -> CalendarIdentifier? {
        let wanted = identifier.lowercased()
        return calendars.first { String(cString: $0.identifier) == wanted }
    }

    /// The pattern of a formatter from the tables of a locale. Only the functions for a skeleton make one, so
    /// the code of the skeletons is in an app only when the app calls one of them.
    package typealias ChoosePattern = (CalendarTable, Int?, CalendarNames, NumbersTable, Int?) -> String

    static func best(_ skeleton: String, _ options: SkeletonOptions) -> ChoosePattern {
        { patterns, patternsStart, names, numbers, numbersStart in
            PatternGenerator(patterns: patterns, patternsStart: patternsStart, names: names, numbers: numbers, numbersStart: numbersStart,
                             calendarCode: names.calendarCode).bestPattern(skeleton, options: options)
        }
    }

    func named(_ date: DateStyle?, _ time: DateStyle?, _ pattern: String?, _ calendar: CalendarIdentifier, _ locale: String, choose: ChoosePattern? = nil,
               numbering: String? = nil) -> DatePatternFormatter {
        guard let formatter = resolve(date, time, pattern, calendar, locale, choose: choose, numbering: numbering) else {
            // The app linked the anchor of the calendar, so its data target says that it has the calendar.
            preconditionFailure("date formatting has no data or no code for the calendar \(String(cString: calendar.identifier))")
        }
        return formatter
    }

    package func resolve(_ date: DateStyle?, _ time: DateStyle?, _ rawPattern: String?, _ calendar: CalendarIdentifier, _ locale: String, choose: ChoosePattern? = nil,
                         numbering: String? = nil) -> DatePatternFormatter? {
        let namesTable = TableReader(table: self.names, locales: self.locales, kind: 2, name: "dates/names")
        let patternsTable = TableReader(table: self.patterns, locales: self.locales, kind: 4, name: "dates/patterns")
        let numbersTable = TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")
        guard var names = CalendarNames(table: namesTable, calendar: String(cString: calendar.identifier), locale: locale) else { return nil }
        // The keyword rg, or the region of an identifier that the data does not have: the week and the hour cycle of the
        // region (the language stays the locale's).
        let preferences = RegionPreferences(table: regions, locales: locales)
        let namesPlace = LocaleStart(table: namesTable, kind: "dates/names", identifier: locale)
        let exact = namesPlace.isExact
        // An alias record (item 7, its own entry: "iw", "zh-US"): another name of its parent, whose data ICU4C uses
        // as its valid locale.
        var aliasOf: String?
        if exact, let start = namesPlace.start, namesTable.reference(locale: start, key: 7) != nil, let parent = namesTable.locales.parent(start) {
            aliasOf = namesTable.locales.name(parent)
        }
        if let region = preferences.region(of: locale, keywords: names.keywords, isExact: exact, subdivision: true) {
            names.regionWeekRule = preferences.weekRule(region)
        }
        if let region = preferences.region(of: locale, keywords: names.keywords, isExact: exact, subdivision: false) {
            let language = canonicalLocale(locale).split(separator: "-").first.map(String.init) ?? "und"
            names.regionHourCycle = preferences.hourCycle(language: language, region: region)
        }
        let patterns = CalendarTable(table: patternsTable)
        guard patterns.has(calendar: names.calendarCode) else { return nil }
        // Not every calendar has its code in this version.
        guard calendar.fields(secondsSince1970: 0, offset: 0) != nil else { return nil }
        let place = LocaleStart(table: patternsTable, kind: "dates/patterns", identifier: locale)
        let numbersPlace = LocaleStart(table: numbersTable, kind: "numbers", identifier: locale)
        if Recorder.isOn { Recorder.write("key\tdates/patterns\tcalendar\t\(names.calendar)") }

        let numbers = NumbersTable(table: numbersTable)
        var fieldDigits: [UInt8: Digits] = [:]

        /// A pattern of a set (0 date, 1 time, 3 date-time "at time"). CLDR can give numbering systems for the
        /// fields of a date or a time pattern; they go to `fieldDigits`.
        func stored(_ set: Int, _ style: DateStyle) -> String {
            let list = patterns.listLocation(from: place.start, calendar: names.calendarCode)
            let text = patterns.text(from: list.start, group: list.calendar << 8 | set, item: style.rawValue, kind: "dates/patterns") ?? ""
            let parts = text.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            if parts.count == 2, set <= 1 {
                let letters = set == 0 ? DatePatternFormatter.dateLetters : Set("abBhHKkjmsSA".utf8)
                fieldDigits.merge(DatePatternFormatter.fieldDigits(parts[1], letters: letters, pattern: parts[0], table: numbers, from: numbersPlace.start)) { _, new in new }
            }
            return parts.first ?? ""
        }

        /// The time style when the identifier has the keyword hc or rg: ICU4C's SimpleDateFormat then makes it with a
        /// pattern generator without the standard patterns, from the skeleton of the style. (ICU4C leaves out an
        /// identifier that is literally "und"; "und-u-hc-h23" is root in BCP 47, "" for ICU4C, and has the generator.)
        /// So does it when the data has the locale only through an identifier of another region or language ("en-RO" is
        /// "en"; "xz" is root), as ICU4C compares its valid locale with the identifier.
        func generatedTime(_ style: DateStyle) -> String? {
            let keywords = LocaleKeywords(locale)
            guard keywords["hc"] != nil || keywords["rg"] != nil || DateFormat.fallsBackAcross(locale, place, aliasOf: aliasOf) else { return nil }
            let generator = PatternGenerator(patterns: patterns, patternsStart: place.start, names: names, numbers: numbers,
                                             numbersStart: numbersPlace.start, calendarCode: names.calendarCode, standardPatterns: false)
            return generator.bestPattern(["jmmsszzzz", "jmmssz", "jmmss", "jmm"][style.rawValue])
        }

        let pattern: String
        if let choose {
            pattern = choose(patterns, place.start, names, numbers, numbersPlace.start)
        } else if let rawPattern {
            pattern = rawPattern
        } else if let date, let time {
            // ICU4C always takes the "at time" form of the pattern that joins a date and a time.
            let glue = patterns.joiningPattern(from: place.start, calendar: names.calendarCode, style: date.rawValue) ?? "{1} {0}"
            pattern = DatePattern.combine(glue: glue, date: stored(0, date), time: generatedTime(time) ?? stored(1, time))
        } else if let date {
            pattern = stored(0, date)
        } else if let time {
            pattern = generatedTime(time) ?? stored(1, time)
        } else {
            pattern = ""
        }
        // ICU4C's SimpleDateFormat writes the first year of an era as "元" (gannen) in the Japanese calendar of ja,
        // whenever the pattern has the year character 年 outside quotes and no numbering of its own.
        if fieldDigits.isEmpty, names.calendar == "japanese", locale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first == "ja",
           DatePattern.hasHanYearCharacter(pattern) {
            fieldDigits = DatePatternFormatter.fieldDigits("y=jpanyear", letters: Set("y".utf8), pattern: pattern, table: numbers, from: numbersPlace.start)
        }
        // The numbering systems that the caller gives for the fields (ICU4C's override).
        if let numbering {
            let letters = DatePatternFormatter.dateLetters.union(Set("abBhHKkjmsSA".utf8))
            fieldDigits.merge(DatePatternFormatter.fieldDigits(numbering, letters: letters, pattern: pattern, table: numbers, from: numbersPlace.start)) { _, new in new }
        }
        // The keyword nu of the locale names the digits; the numbering of single fields stays (ICU4C's overrides).
        let system = numbers.system(keyword: LocaleKeywords(locale)["nu"], from: numbersPlace.start)
        return DatePatternFormatter(pattern: pattern, names: names, digits: numbers.digits(of: system, from: numbersPlace.start), fieldDigits: fieldDigits,
                                calendarFunction: calendar.fields, isComplete: names.isComplete && place.isComplete && numbersPlace.isComplete)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension DatePatternFormatter {
    /// A formatter for a date style, a time style, or both, with a calendar and a locale that the code names.
    @_alwaysEmitIntoClient
    public init(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, locale: LocaleIdentifier) {
        self = DateFormat.tables.formatter(date: date, time: time, calendar: calendar, in: locale)
    }

    /// A formatter with a calendar that the code names, in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(date: DateStyle? = nil, time: DateStyle? = nil, calendar: CalendarIdentifier, locale: String) {
        self = DateFormat.tables.formatter(date: date, time: time, calendar: calendar, inLocaleIdentifier: locale)
    }

    /// A formatter with a calendar that is known only at run time, one of the calendars that the code names.
    /// The result is nil when the identifier is none of them.
    @_alwaysEmitIntoClient
    public init?(date: DateStyle? = nil, time: DateStyle? = nil, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: LocaleIdentifier) {
        guard let made = DateFormat.tables.formatter(date: date, time: time, calendarIdentifier: calendarIdentifier, among: calendars, in: locale) else { return nil }
        self = made
    }

    /// A formatter with a calendar and a locale that are known only at run time. The calendar is one of the
    /// calendars that the code names. The result is nil when the identifier is none of them.
    @_alwaysEmitIntoClient
    public init?(date: DateStyle? = nil, time: DateStyle? = nil, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String) {
        guard let made = DateFormat.tables.formatter(date: date, time: time, calendarIdentifier: calendarIdentifier, among: calendars, inLocaleIdentifier: locale) else { return nil }
        self = made
    }

    /// A formatter for a skeleton: the fields to show, in any order, for example "yMMMd" or "jm".
    /// The pattern is the best one that the locale has for these fields: "d. MMM y" in German.
    @_alwaysEmitIntoClient
    public init(skeleton: String, options: SkeletonOptions = [], calendar: CalendarIdentifier, locale: LocaleIdentifier) {
        self = DateFormat.tables.formatter(skeleton: skeleton, options: options, calendar: calendar, in: locale)
    }

    /// A formatter for a skeleton, in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(skeleton: String, options: SkeletonOptions = [], calendar: CalendarIdentifier, locale: String) {
        self = DateFormat.tables.formatter(skeleton: skeleton, options: options, calendar: calendar, inLocaleIdentifier: locale)
    }

    /// A formatter for a skeleton, with a calendar that is known only at run time, one of the calendars that the code names.
    @_alwaysEmitIntoClient
    public init?(skeleton: String, options: SkeletonOptions = [], calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String) {
        guard let made = DateFormat.tables.formatter(skeleton: skeleton, options: options, calendarIdentifier: calendarIdentifier, among: calendars, inLocaleIdentifier: locale) else { return nil }
        self = made
    }

    /// A formatter for a pattern in the syntax of CLDR, for example "d MMM y". `numbering`: numbering systems for the
    /// fields of the pattern, as ICU4C's override of SimpleDateFormat: "hanidec" for every number, "y=hanidec;M=hans"
    /// for the fields of single letters.
    @_alwaysEmitIntoClient
    public init(pattern: String, calendar: CalendarIdentifier, locale: String, numbering: String? = nil) {
        self = DateFormat.tables.formatter(pattern: pattern, calendar: calendar, inLocaleIdentifier: locale, numbering: numbering)
    }

    /// A formatter for a pattern, with a calendar that is known only at run time, one of the calendars that the code names.
    @_alwaysEmitIntoClient
    public init?(pattern: String, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String, numbering: String? = nil) {
        guard let made = DateFormat.tables.formatter(pattern: pattern, calendarIdentifier: calendarIdentifier, among: calendars, inLocaleIdentifier: locale, numbering: numbering) else { return nil }
        self = made
    }
}

/// The state of a `DatePatternFormatter`, made once and then only read (overnight T3, decision 194).
@usableFromInline
package final class DatePatternState: @unchecked Sendable {
    // @unchecked: `calendarFunction` is a C function pointer (no state); every other field is Sendable.
    let pattern: String
    let calendar: String
    let requestedLocale: String
    let isComplete: Bool
    let unsupportedFields: [Character]
    let items: [PatternItem]
    let names: CalendarNames
    let digits: Digits
    let calendarFunction: icu4s_calendar_function
    let fieldDigits: [UInt8: Digits]
    let capitalization: DateCapitalization
    let hasMinute: Bool
    let hasSecond: Bool
    let dayPeriodRule: [UInt8]?
    let weekRule: (firstWeekday: Int, minimalDays: Int)
    /// The names of zones of the last table of zones that a format got, its locale resolved and its offset patterns
    /// parsed (overnight speed work, 2026-12-02: made on every format before).
    let zoneNamesCache = Mutex<ZoneNames?>(nil)

    /// The names of zones of a table of zones, for this formatter's locale.
    func zoneNames(for table: TableReader) -> ZoneNames {
        zoneNamesCache.withLock { cached in
            if let cached, cached.table.bytes.address == table.bytes.address { return cached }
            let made = ZoneNames(table: table, locale: requestedLocale, digits: digits)
            cached = made
            return made
        }
    }

    init(pattern: String, calendar: String, requestedLocale: String, isComplete: Bool, unsupportedFields: [Character], items: [PatternItem],
         names: CalendarNames, digits: Digits, calendarFunction: @escaping icu4s_calendar_function, fieldDigits: [UInt8: Digits],
         capitalization: DateCapitalization, hasMinute: Bool, hasSecond: Bool, dayPeriodRule: [UInt8]?, weekRule: (firstWeekday: Int, minimalDays: Int)) {
        self.pattern = pattern
        self.calendar = calendar
        self.requestedLocale = requestedLocale
        self.isComplete = isComplete
        self.unsupportedFields = unsupportedFields
        self.items = items
        self.names = names
        self.digits = digits
        self.calendarFunction = calendarFunction
        self.fieldDigits = fieldDigits
        self.capitalization = capitalization
        self.hasMinute = hasMinute
        self.hasSecond = hasSecond
        self.dayPeriodRule = dayPeriodRule
        self.weekRule = weekRule
    }

    /// A copy with another capitalization.
    func with(capitalization: DateCapitalization) -> DatePatternState {
        DatePatternState(pattern: pattern, calendar: calendar, requestedLocale: requestedLocale, isComplete: isComplete,
                         unsupportedFields: unsupportedFields, items: items, names: names, digits: digits, calendarFunction: calendarFunction,
                         fieldDigits: fieldDigits, capitalization: capitalization, hasMinute: hasMinute, hasSecond: hasSecond,
                         dayPeriodRule: dayPeriodRule, weekRule: weekRule)
    }
}

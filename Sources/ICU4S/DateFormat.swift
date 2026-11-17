// Date formatting: a pattern from the kind "dates/patterns", names from "dates/names",
// digits from "numbers", and the fields of the calendar.

extension ICUDateFormat: @unchecked @retroactive Sendable {}

/// The 4 lengths of a date or a time, as CLDR has them.
public enum ICUDateStyle: Int, Sendable, CaseIterable {
    case full = 0, long, medium, short
}

/// One part of a date pattern: text as it is, or a field (a letter and how many times it is written).
enum PatternItem: Sendable, Equatable {
    case literal(String)
    case field(UInt8, Int)
}

enum DatePattern {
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
public struct ICUDateFormatter: Sendable {
    /// The pattern, in the syntax of CLDR, for example "EEEE, d. MMMM y".
    public let pattern: String
    /// The calendar, for example "gregorian".
    public let calendar: String
    /// The locale that the caller asked for, in canonical form.
    public let requestedLocale: String
    /// True when the patterns, the names and the numbers are the same as the full data gives for the locale.
    public let isComplete: Bool
    /// The numbering system of the numbers, for example "latn".
    public var numberingSystem: String { digits.system }
    /// The letters of the pattern that this version does not format yet. Their place in the result is empty.
    public let unsupportedFields: [Character]

    let items: [PatternItem]
    let names: CalendarNames
    let digits: Digits
    /// The numbering systems that CLDR gives for single fields of the pattern, for example the months of Hawaiian in roman numerals.
    let fieldDigits: [UInt8: Digits]

    /// True when the pattern shows minutes, and seconds. "Noon" is only for 12:00 as the pattern shows it.
    let hasMinute: Bool
    let hasSecond: Bool
    /// Which day period each hour is in, for the pattern letter B (see DataBuild/tables.py). nil: the locale has no rule.
    let dayPeriodRule: [UInt8]?

    static let supported = Set("GyurMLdDEcQqabBhHKkmsSA".utf8)
    static let dateLetters = Set("GyYuUrQqMLlwWdDFgEec".utf8)

    init(pattern: String, names: CalendarNames, digits: Digits, fieldDigits: [UInt8: Digits] = [:], isComplete: Bool) {
        self.pattern = pattern
        self.calendar = names.calendar
        self.requestedLocale = names.requestedLocale
        self.isComplete = isComplete
        self.items = DatePattern.parse(pattern)
        self.names = names
        self.digits = digits
        self.fieldDigits = fieldDigits
        var minute = false, second = false, flexible = false
        for case .field(let letter, _) in items {
            if letter == UInt8(ascii: "m") { minute = true }
            if letter == UInt8(ascii: "s") { second = true }
            if letter == UInt8(ascii: "B") { flexible = true }
        }
        hasMinute = minute
        hasSecond = second
        dayPeriodRule = flexible ? names.dayPeriodRule() : nil
        var missing: [Character] = []
        for case .field(let letter, let count) in items {
            let numericDay = (letter == UInt8(ascii: "c") || letter == UInt8(ascii: "e")) && count <= 2
            if !ICUDateFormatter.supported.contains(letter) || numericDay || !(fieldDigits[letter]?.isSupported ?? true) {
                let character = Character(UnicodeScalar(letter))
                if !missing.contains(character) { missing.append(character) }
            }
        }
        unsupportedFields = missing
    }

    /// The numbering systems of a pattern, from the text that CLDR has for it: "hebr" is for every
    /// field of the pattern, "M=romanlow" for one letter, "y=jpanyear;d=hanidays" for 2.
    static func fieldDigits(_ numbers: String, letters: Set<UInt8>, pattern: String, table: NumbersTable) -> [UInt8: Digits] {
        var result: [UInt8: Digits] = [:]
        for part in numbers.split(separator: ";") {
            let sides = part.split(separator: "=", maxSplits: 1).map(String.init)
            if sides.count == 2, let letter = sides[0].utf8.first {
                result[letter] = table.digits(of: sides[1])
            } else if sides.count == 1 {
                for case .field(let letter, _) in DatePattern.parse(pattern) where letters.contains(letter) { result[letter] = table.digits(of: sides[0]) }
            }
        }
        return result
    }

    /// The text of a point in time: seconds from 1 January 1970 UTC, shown at an offset from UTC in seconds.
    public func format(secondsSince1970: Double, offsetFromUTC: Int = 0) -> String {
        format(CalendarSystem.fields(calendar: calendar, secondsSince1970: secondsSince1970, offset: offsetFromUTC))
    }

    public func format(_ fields: ICUDateFields) -> String {
        var out = ""
        for item in items {
            switch item {
            case .literal(let text): out += text
            case .field(let letter, let count): out += text(of: letter, count, fields)
            }
        }
        return out
    }

    /// The width of a name for a count of letters: 4 is wide, 5 is narrow, 6 is short, less is abbreviated.
    private func width(_ count: Int) -> ICUNameWidth {
        count == 4 ? .wide : count == 5 ? .narrow : count == 6 ? .short : .abbreviated
    }

    private func text(of letter: UInt8, _ count: Int, _ fields: ICUDateFields) -> String {
        let digits = fieldDigits[letter] ?? self.digits
        switch Character(UnicodeScalar(letter)) {
        case "G":
            return names.name(type: 3, .format, width(min(count, 5)), item: fields.era) ?? ""
        case "y":
            // In Hebrew letters, a year of the current thousand is written without the 5000, as ICU4C does.
            if digits.system == "hebr", fields.year > 5000, fields.year < 6000 { return digits.text(fields.year - 5000) }
            return count == 2 ? digits.text(fields.year % 100, minimum: 2) : digits.text(fields.year, minimum: count)
        case "u":
            return (fields.extendedYear < 0 ? "-" : "") + digits.text(abs(fields.extendedYear), minimum: count)
        case "r":
            return (fields.relatedYear < 0 ? "-" : "") + digits.text(abs(fields.relatedYear), minimum: count)
        case "M", "L":
            if count <= 2 { return digits.text(fields.month, minimum: count) }
            return names.name(type: 0, letter == UInt8(ascii: "M") ? .format : .standalone, width(min(count, 5)), item: fields.monthName ?? fields.month - 1) ?? ""
        case "d":
            return digits.text(fields.day, minimum: count)
        case "D":
            return digits.text(fields.dayOfYear, minimum: count)
        case "E":
            return names.name(type: 1, .format, width(count), item: fields.weekday) ?? ""
        case "c":
            return count <= 2 ? "" : names.name(type: 1, .standalone, width(count), item: fields.weekday) ?? ""
        case "Q", "q":
            let quarter = (fields.month - 1) / 3
            if count <= 2 { return digits.text(quarter + 1, minimum: count) }
            return names.name(type: 2, letter == UInt8(ascii: "Q") ? .format : .standalone, width(min(count, 5)), item: quarter) ?? ""
        case "a":
            return names.name(type: 4, .format, width(min(count, 5)), item: fields.hour < 12 ? 0 : 1) ?? ""
        case "b":
            // "noon" when the time, as the pattern shows it, is 12:00. ICU4C does not write "midnight".
            let wide: ICUNameWidth = count <= 3 ? .abbreviated : count == 5 ? .narrow : .wide
            if fields.hour == 12, !hasMinute || fields.minute == 0, !hasSecond || fields.second == 0,
               let noon = names.name(type: 4, .format, wide, item: 3) {
                return noon
            }
            return text(of: UInt8(ascii: "a"), count, fields)
        case "B":
            // The day period of the hour by the rule of the locale: "in the morning", "at night".
            guard let rule = dayPeriodRule else { return text(of: UInt8(ascii: "a"), count, fields) }
            let wide: ICUNameWidth = count <= 3 ? .abbreviated : count == 5 ? .narrow : .wide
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
        case "h":
            return digits.text(fields.hour % 12 == 0 ? 12 : fields.hour % 12, minimum: count)
        case "H":
            return digits.text(fields.hour, minimum: count)
        case "K":
            return digits.text(fields.hour % 12, minimum: count)
        case "k":
            return digits.text(fields.hour == 0 ? 24 : fields.hour, minimum: count)
        case "m":
            return digits.text(fields.minute, minimum: count)
        case "s":
            return digits.text(fields.second, minimum: count)
        case "S":
            // The first digits of the fraction of the second, cut, not rounded.
            let three = digits.text(fields.millisecond, minimum: 3)
            return count <= 3 ? String(three.prefix(count)) : three + digits.text(0, minimum: count - 3)
        case "A":
            return digits.text(((fields.hour * 60 + fields.minute) * 60 + fields.second) * 1000 + fields.millisecond, minimum: count)
        default:
            return ""
        }
    }
}

extension ICUDateFormat {
    // The public functions below all call `resolve`, which is internal. So the object files of an
    // app show which of them the app uses. The manifest tool reads that: a function that takes an
    // identifier at run time needs a list of the locales or calendars to ship.

    /// A formatter for a date style, a time style, or both, with a calendar and a locale that the code names.
    public func formatter(date: ICUDateStyle? = nil, time: ICUDateStyle? = nil, calendar: ICUCalendarIdentifier, in locale: ICULocale) -> ICUDateFormatter {
        named(date, time, calendar, String(cString: locale.identifier))
    }

    /// A formatter with a calendar that the code names, in a locale that is known only at run time.
    public func formatter(date: ICUDateStyle? = nil, time: ICUDateStyle? = nil, calendar: ICUCalendarIdentifier, inLocaleIdentifier identifier: String) -> ICUDateFormatter {
        named(date, time, calendar, identifier)
    }

    /// A formatter with a calendar that is known only at run time. The result is nil when the data does not have the calendar.
    public func formatter(date: ICUDateStyle? = nil, time: ICUDateStyle? = nil, forCalendarIdentifier calendar: String, in locale: ICULocale) -> ICUDateFormatter? {
        resolve(date, time, nil, calendar, String(cString: locale.identifier))
    }

    /// A formatter with a calendar and a locale that are known only at run time. The result is nil when the data does not have the calendar.
    public func formatter(date: ICUDateStyle? = nil, time: ICUDateStyle? = nil, forCalendarIdentifier calendar: String, inLocaleIdentifier identifier: String) -> ICUDateFormatter? {
        resolve(date, time, nil, calendar, identifier)
    }

    /// A formatter for a pattern in the syntax of CLDR, for example "d MMM y".
    public func formatter(pattern: String, calendar: ICUCalendarIdentifier, inLocaleIdentifier identifier: String) -> ICUDateFormatter {
        guard let formatter = resolve(nil, nil, pattern, String(cString: calendar.identifier), identifier) else {
            preconditionFailure("the data tables for date formatting do not have the calendar \(String(cString: calendar.identifier))")
        }
        return formatter
    }

    /// A formatter for a pattern, with a calendar and a locale that are known only at run time.
    public func formatter(pattern: String, forCalendarIdentifier calendar: String, inLocaleIdentifier identifier: String) -> ICUDateFormatter? {
        resolve(nil, nil, pattern, calendar, identifier)
    }

    func named(_ date: ICUDateStyle?, _ time: ICUDateStyle?, _ calendar: ICUCalendarIdentifier, _ locale: String) -> ICUDateFormatter {
        let name = String(cString: calendar.identifier)
        guard let formatter = resolve(date, time, nil, name, locale) else {
            // The app linked the anchor of the calendar, so its data target says that it has the calendar.
            preconditionFailure("the data tables for date formatting do not have the calendar \(name)")
        }
        return formatter
    }

    func resolve(_ date: ICUDateStyle?, _ time: ICUDateStyle?, _ rawPattern: String?, _ calendar: String, _ locale: String) -> ICUDateFormatter? {
        let namesTable = TableReader(table: self.names, locales: self.locales, kind: 2, name: "dates/names")
        let patternsTable = TableReader(table: self.patterns, locales: self.locales, kind: 4, name: "dates/patterns")
        let numbersTable = TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")
        guard let names = CalendarNames(table: namesTable, calendar: calendar, locale: locale) else { return nil }
        let patterns = CalendarTable(table: patternsTable)
        guard patterns.has(calendar: names.calendarCode) else { return nil }
        // Not every calendar has its fields in this version.
        guard CalendarSystem.supported.contains(names.calendar) else { return nil }
        let place = LocaleStart(table: patternsTable, kind: "dates/patterns", identifier: locale)
        let numbersPlace = LocaleStart(table: numbersTable, kind: "numbers", identifier: locale)
        if Recorder.isOn { Recorder.write("key\tdates/patterns\tcalendar\t\(names.calendar)") }

        let numbers = NumbersTable(table: numbersTable)
        var fieldDigits: [UInt8: Digits] = [:]

        /// A pattern of a set (0 date, 1 time, 3 date-time "at time"). CLDR can give numbering systems for the
        /// fields of a date or a time pattern; they go to `fieldDigits`.
        func stored(_ set: Int, _ style: ICUDateStyle) -> String {
            let text = patterns.text(from: place.start, group: names.calendarCode << 8 | set, item: style.rawValue, kind: "dates/patterns") ?? ""
            let parts = text.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            if parts.count == 2, set <= 1 {
                let letters = set == 0 ? ICUDateFormatter.dateLetters : Set("abBhHKkjmsSA".utf8)
                fieldDigits.merge(ICUDateFormatter.fieldDigits(parts[1], letters: letters, pattern: parts[0], table: numbers)) { _, new in new }
            }
            return parts.first ?? ""
        }

        let pattern: String
        if let rawPattern {
            pattern = rawPattern
        } else if let date, let time {
            // ICU4C always takes the "at time" form of the pattern that joins a date and a time.
            pattern = DatePattern.combine(glue: stored(3, date), date: stored(0, date), time: stored(1, time))
        } else if let date {
            pattern = stored(0, date)
        } else if let time {
            pattern = stored(1, time)
        } else {
            pattern = ""
        }
        return ICUDateFormatter(pattern: pattern, names: names, digits: numbers.defaultDigits(from: numbersPlace.start), fieldDigits: fieldDigits,
                                isComplete: names.isComplete && place.isComplete && numbersPlace.isComplete)
    }
}

// The skeleton of a field set of ICU4X's date formatting (decision 108): which fields to show (year, month, day,
// weekday, time, zone) and how long (long, medium, short), turned into a skeleton of ICU, whose pattern the pattern
// generator then finds as ICU4C's DateTimePatternGenerator does.
//
// The rules are those of ICU4X's data generation (provider/source/src/datetime/semantic_skeletons.rs, version 2.4.0,
// gen_date_components and the variants of make_packed_skeleton_data): the lengths of the fields come from the date
// pattern of the locale of the same length (CLDR's dateSkeletons, which ICU4X reads, are the skeletons of those
// patterns), filtered to the fields of the set; a month or a day without a year has its own lengths. Where ICU4X then
// matches the skeleton with its own matcher, the library takes ICU4C's pattern generator: the bar is ICU4C's output.

import Core
import DatePatterns

/// What a field set asks for, for one skeleton.
package struct FieldSetRequest: Sendable, Hashable {
    package var year = false, month = false, day = false, weekday = false
    /// The length of the date fields: `.long`, `.medium` or `.short` (`.full` is taken as `.long`).
    package var length = DateStyle.medium
    /// The fields of the time ("j", "jm", "jms", "jmsSSS"), or nil.
    package var time: String?
    /// The letters of the zone ("zzzz", "v", "VVVV", "O"), or nil.
    package var zone: String?
    /// Numeric fields padded for a column ("05/06/2025").
    package var column = false
    /// 0: the year as the locale writes it in the length; 1: the full year ("y"); 2: the full year with the era.
    package var yearVariant = 0

    package init() {}

    /// The fields of the date pattern of the length, by their letter: "y" "yy", "M" "MMM", "d", "G", "E".
    static func lengths(of pattern: String) -> [Character: String] {
        var result: [Character: String] = [:]
        // By Unicode scalars: a combining mark after a quote ("'̌" in nnh) must not hide the quote.
        var quoted = false, previous: Character?, run = ""
        func flush() {
            if let letter = previous, !run.isEmpty {
                // Stand-alone month and weekday letters count as the format letters; the cyclic year (U) and the related
                // year (r) count as the year.
                let key: Character = letter == "L" ? "M" : letter == "c" || letter == "e" ? "E" : letter == "U" || letter == "r" || letter == "u" || letter == "Y" ? "y" : letter
                if result[key] == nil || key == "y" { result[key, default: ""] += String(repeating: key == "y" ? letter : key, count: run.count) }
            }
            run = ""
        }
        for scalar in pattern.unicodeScalars {
            let c = Character(scalar)
            if c == "'" { flush(); previous = nil; quoted.toggle(); continue }
            if quoted { continue }
            if c.isASCII && c.isLetter {
                if c != previous { flush(); previous = c }
                run.append(c)
            } else {
                flush()
                previous = nil
            }
        }
        flush()
        return result
    }

    /// The skeleton, for the date pattern of the locale of the length.
    package func skeleton(datePattern: String) -> String {
        let bag = FieldSetRequest.lengths(of: datePattern)
        let long = length == .long || length == .full, medium = length == .medium
        var text = ""
        if year {
            let hasEra = bag["G"] != nil
            if yearVariant == 0 || hasEra {
                text += (bag["G"] ?? "") + (bag["y"] ?? "y")
            } else {
                text += yearVariant == 2 ? "Gy" : "y"
            }
        }
        if month {
            var letters = bag["M"] ?? (long ? "MMMM" : medium ? "MMM" : "M")
            if !year {
                if long { letters = "MMMM" } else if medium { letters = "MMM" } else if !day { letters = "M" }
            }
            if column && letters.count <= 2 { letters = "MM" }
            text += letters
        }
        if weekday { text += long ? "EEEE" : "E" }
        if day {
            var letters = bag["d"] ?? "d"
            if !year && (long || medium || !month) { letters = "d" }
            if column { letters = "dd" }
            text += letters
        }
        if let time { text += column ? "j" + time : time }
        if let zone { text += zone }
        return text
    }
}

extension DateFormat {
    /// The pattern of a field set: the skeleton from the date pattern of the length, and the best pattern for it.
    package static func fieldSet(_ request: FieldSetRequest) -> ChoosePattern {
        { patterns, patternsStart, names, numbers, numbersStart in
            let list = patterns.listLocation(from: patternsStart, calendar: names.calendarCode)
            let style = request.length == .full ? DateStyle.long : request.length
            let stored = patterns.text(from: list.start, group: list.calendar << 8 | 0, item: style.rawValue, kind: "dates/patterns") ?? ""
            let datePattern = String(stored.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
            let skeleton = request.skeleton(datePattern: datePattern)
            return PatternGenerator(patterns: patterns, patternsStart: patternsStart, names: names, numbers: numbers, numbersStart: numbersStart,
                                    calendarCode: names.calendarCode).bestPattern(skeleton, options: request.column ? [.hourLength] : [])
        }
    }

    /// The skeleton of a field set in a locale and a calendar (for the date ranges of the product DateIntervals). nil when
    /// the data has no such calendar.
    package func skeleton(fieldSet request: FieldSetRequest, calendar: CalendarIdentifier, locale: String) -> String? {
        final class Box: @unchecked Sendable { var skeleton: String? }
        let box = Box()
        _ = resolve(nil, nil, nil, calendar, locale, choose: { patterns, patternsStart, names, _, _ in
            let list = patterns.listLocation(from: patternsStart, calendar: names.calendarCode)
            let style = request.length == .full ? DateStyle.long : request.length
            let stored = patterns.text(from: list.start, group: list.calendar << 8 | 0, item: style.rawValue, kind: "dates/patterns") ?? ""
            box.skeleton = request.skeleton(datePattern: String(stored.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""))
            return ""
        })
        return box.skeleton
    }

    /// A formatter for a field set (the DateTimeFormatter of the product DateTimeFormats builds on it). nil when the data
    /// has no such calendar.
    package func formatter(fieldSet request: FieldSetRequest, calendar: CalendarIdentifier, locale: String) -> DatePatternFormatter? {
        resolve(nil, nil, nil, calendar, locale, choose: DateFormat.fieldSet(request))
    }
}

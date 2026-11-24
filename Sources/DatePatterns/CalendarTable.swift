// The reader of the tables of a kind with calendars (dates/names, dates/patterns). In the module DatePatterns, with the
// date formatting that reads them (decision 123).

import CData
import Core

/// A table of a kind with calendars (dates/names, dates/patterns): a key is a calendar, a set and
/// an item, and the section has the calendars of the table, the fallbacks of root, and a list of strings.
package struct CalendarTable: Sendable {
    package let table: TableReader

    package init(table: TableReader) { self.table = table }

    /// True when the table has the calendar in full.
    func has(calendar code: Int) -> Bool {
        table.section != 0 && table.bytes.u32(table.section) >> code & 1 == 1
    }

    private var fallbackCount: Int { table.bytes.u32(table.section + 4) }

    /// The set that root names as "the same as this set", by a binary search in the section.
    package func fallback(_ group: Int) -> Int? {
        let section = table.section
        guard section != 0 else { return nil }
        var low = 0, high = fallbackCount - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = table.bytes.u16(section + 8 + 4 * middle)
            if candidate == group { return table.bytes.u16(section + 8 + 4 * middle + 2) }
            if candidate < group { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    // Decision 98.
    /// Where the date, time and joining patterns of a calendar other than the Gregorian one are looked up,
    /// as ICU4C finds its list of them (DateTimePatterns): the list is whole in the first locale of the chain that has
    /// any of them; where no locale has it, root's list, which for most calendars is an alias that is looked up again
    /// from the locale ("/LOCALE/calendar/generic/DateTimePatterns": Hebrew is generic, dangi is Chinese; the fallback
    /// of the set of date patterns, which is the same). Each item is then found as CLDR resolves it from that locale,
    /// in that calendar. The Gregorian calendar: the locale and the calendar themselves.
    package func listLocation(from start: Int?, calendar code: Int) -> (start: Int?, calendar: Int) {
        guard code != (calendarCodes["gregorian"] ?? 1) else { return (start, code) }
        var calendar = code
        for _ in 0..<4 {
            var step = start, last = start
            while let locale = step {
                for set in 0...2 {
                    for item in 0..<4 where table.reference(locale: locale, key: (calendar << 8 | set) << 16 | item) != nil { return (locale, calendar) }
                }
                last = locale
                step = table.locales.parent(locale)
            }
            guard let next = fallback(calendar << 8) else { return (last, calendar) }
            calendar = next >> 8
        }
        return (start, code)
    }

    // Decision 96.
    /// The pattern that joins a date and a time, for a style (0 full to 3 short), as ICU4C finds it (CalendarData
    /// and DateTimePatternGenerator::setDateTimeFromCalendar): the "at time" pattern of the calendar in the locale and
    /// its parents, else the one of the Gregorian calendar, else the standard pattern of the calendar (with the
    /// fallbacks of its set), else the one of the Gregorian calendar. Root's alias from "at time" to the standard
    /// pattern is not ICU4C's order.
    package func joiningPattern(from start: Int?, calendar code: Int, style: Int) -> String? {
        let gregorian = calendarCodes["gregorian"] ?? 1
        for calendar in [code, gregorian] {
            // ICU's list of "at time" patterns is whole in the first locale of the chain that has any of them. An item
            // comes from that locale or its parents; one that no locale has is the standard pattern of that style, as
            // root's alias gives it in that locale.
            if let found = table.find(from: start, key: (calendar << 8 | 3) << 16 | style) { return table.string(found.reference) }
            var step = start
            while let locale = step {
                if (0..<4).contains(where: { table.reference(locale: locale, key: (calendar << 8 | 3) << 16 | $0) != nil }) {
                    return text(from: locale, group: calendar << 8 | 2, item: style, kind: "dates/patterns")
                }
                step = table.locales.parent(locale)
            }
        }
        let list = listLocation(from: start, calendar: code)
        return text(from: list.start, group: list.calendar << 8 | 2, item: style, kind: "dates/patterns")
            ?? text(from: start, group: gregorian << 8 | 2, item: style, kind: "dates/patterns")
    }

    /// The text of one item: the locale and its parents, then the same for the fallback of the set.
    package func text(from start: Int?, group wanted: Int, item: Int, kind: String) -> String? {
        var group = wanted
        for _ in 0..<8 {
            if let found = table.find(from: start, key: group << 16 | item) {
                if Recorder.isOn { Recorder.write("read\t\(kind)\t\(table.locales.name(found.locale))\t\(group >> 8)\t\(group & 255)\t\(item)") }
                return table.string(found.reference)
            }
            guard let next = fallback(group) else { break }
            group = next
        }
        // A set can inherit the items of another set: the eras of the Japanese calendar.
        if let inherited = fallback(wanted | 128) { return text(from: start, group: inherited, item: item, kind: kind) }
        return nil
    }

    /// The items that a set has. Root has every item of every set, or a fallback to a set that has them.
    /// The items of a set that it inherits are added.
    func items(_ wanted: Int) -> [Int] {
        guard let root = table.locales.locale("und".utf8), let range = table.entries(root) else { return [] }
        var group = wanted
        var result: [Int] = []
        for _ in 0..<8 {
            var entry = table.lowerBound(range, key: group << 16)
            while entry < range.upperBound, table.key(entry) >> 16 == group {
                result.append(table.key(entry) & 0xFFFF)
                entry += 1
            }
            guard result.isEmpty, let next = fallback(group) else { break }
            group = next
        }
        if let inherited = fallback(wanted | 128) { result = Set(result).union(items(inherited)).sorted() }
        return result
    }

    /// The strings of the section: the identifiers of the skeletons. nil when the table has none.
    package var strings: StringList? {
        let section = table.section
        guard section != 0, table.sectionLength > 8 + 4 * fallbackCount else { return nil }
        return StringList(bytes: table.bytes, at: section + 8 + 4 * fallbackCount)
    }
}

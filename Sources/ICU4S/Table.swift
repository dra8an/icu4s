// The part that every kind of text shares: the reader of the list of locales, the reader of a
// table, and the start of a lookup in a locale.
//
// This module names no data. The list and a table come in through a value such as
// `ICUDisplayNames.regions` or `ICUDateNames.table`, which the C data header declares.

@_exported import CICU4SData

extension ICULocale: @unchecked @retroactive Sendable {}

/// A reader of bytes in place. All numbers are little-endian.
package struct Bytes: @unchecked Sendable {
    let base: UnsafeRawPointer

    func u8(_ offset: Int) -> Int { Int(base.load(fromByteOffset: offset, as: UInt8.self)) }
    func u16(_ offset: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt16.self))) }
    func u32(_ offset: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }
}

/// The list of the locales of a data set, in format 3 (see tools/tables.py). Every table of the data set shares it.
package struct LocaleList: Sendable {
    let bytes: Bytes

    init(_ pointer: UnsafePointer<UInt8>) { bytes = Bytes(base: UnsafeRawPointer(pointer)) }

    var isValid: Bool { bytes.u32(0) == 0x4C53_3449 && bytes.u16(4) == 3 }   // "I4SL", format 3
    var count: Int { bytes.u32(12) }
    /// A number that each table of the same data set carries too.
    var stamp: Int { bytes.u32(16) }
    private var records: Int { bytes.u32(20) }
    private var identifiers: Int { bytes.u32(24) }

    func identifier(_ locale: Int) -> UnsafeRawBufferPointer {
        let start = identifiers + bytes.u16(records + 4 * locale)
        return UnsafeRawBufferPointer(start: bytes.base + start + 1, count: bytes.u8(start))
    }

    package func name(_ locale: Int) -> String { String(decoding: identifier(locale), as: UTF8.self) }

    package func parent(_ locale: Int) -> Int? { let value = bytes.u16(records + 4 * locale + 2); return value == 0xFFFF ? nil : value }

    /// The index of a locale, by a binary search on the bytes of its identifier.
    package func locale(_ wanted: String.UTF8View) -> Int? {
        var low = 0, high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = identifier(middle)
            if candidate.elementsEqual(wanted) { return middle }
            if candidate.lexicographicallyPrecedes(wanted) { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

/// A reader of one table in format 3 (see tools/tables.py).
package struct TableReader: Sendable {
    let bytes: Bytes
    package let locales: LocaleList

    /// Stops when the bytes are not a table of this kind, or when the table and the list are of 2 different data sets.
    package init(table: UnsafePointer<UInt8>, locales list: UnsafePointer<UInt8>, kind: Int, name: String) {
        bytes = Bytes(base: UnsafeRawPointer(table))
        locales = LocaleList(list)
        precondition(locales.isValid, "the list of locales of the data has an unknown format")
        precondition(bytes.u32(0) == 0x4B53_3449 && bytes.u16(4) == 3 && bytes.u16(6) == kind, "the data table \(name) has an unknown format")
        precondition(bytes.u32(12) == locales.stamp, "the data table \(name) and the list of locales are of 2 different data sets")
    }

    private var localeCount: Int { bytes.u32(16) }
    private var indexes: Int { bytes.u32(24) }
    private var firsts: Int { bytes.u32(28) }
    private var keys: Int { bytes.u32(32) }
    private var references: Int { bytes.u32(36) }
    private var pool: Int { bytes.u32(40) }
    private var keySize: Int { bytes.u32(48) }
    /// The offset of the section of the kind, or 0.
    var section: Int { bytes.u32(52) }
    var sectionLength: Int { bytes.u32(56) }
    private var notComplete: Int { bytes.u32(60) }

    package func string(_ reference: Int) -> String {
        let start = pool + reference
        return String(decoding: UnsafeRawBufferPointer(start: bytes.base + start + 2, count: bytes.u16(start)), as: UTF8.self)
    }

    /// The text reference of an entry.
    package func referenceOf(entry: Int) -> Int { bytes.u32(references + 4 * entry) }

    /// The bytes of a value of a kind whose values have a 32-bit length (converters).
    package func largeValue(_ reference: Int) -> UnsafeRawBufferPointer {
        let start = pool + reference
        return UnsafeRawBufferPointer(start: bytes.base + start + 4, count: bytes.u32(start))
    }

    /// The offset in the table of a value that is bytes, not text, and its length.
    func value(_ reference: Int) -> (at: Int, count: Int) {
        (pool + reference + 2, bytes.u16(pool + reference))
    }

    /// The entries of a locale, or nil when the locale has none in this table.
    package func entries(_ locale: Int) -> Range<Int>? {
        var low = 0, high = localeCount - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = bytes.u16(indexes + 2 * middle)
            if candidate == locale { return bytes.u32(firsts + 4 * middle)..<bytes.u32(firsts + 4 * middle + 4) }
            if candidate < locale { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    /// True when a cut removed a part of the data that this locale has in this kind.
    func isNotComplete(_ locale: Int) -> Bool {
        notComplete != 0 && bytes.u8(notComplete + locale / 8) >> (locale % 8) & 1 == 1
    }

    package func key(_ entry: Int) -> Int { keySize == 2 ? bytes.u16(keys + 2 * entry) : bytes.u32(keys + 4 * entry) }

    /// The first entry of a range with a key that is not below the wanted key.
    package func lowerBound(_ range: Range<Int>, key wanted: Int) -> Int {
        var low = range.lowerBound, high = range.upperBound
        while low < high {
            let middle = (low + high) / 2
            if key(middle) < wanted { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// The text reference of a key in the own entries of one locale.
    package func reference(locale: Int, key wanted: Int) -> Int? {
        guard let range = entries(locale) else { return nil }
        let entry = lowerBound(range, key: wanted)
        guard entry < range.upperBound, key(entry) == wanted else { return nil }
        return bytes.u32(references + 4 * entry)
    }

    /// The parent of a locale of the list: the next place where a lookup goes on.
    package func parent(_ locale: Int) -> Int? { locales.parent(locale) }

    /// The text of a key in a locale or its parents, and the locale that has it.
    package func find(from start: Int?, key: Int) -> (reference: Int, locale: Int)? {
        var step = start
        while let current = step {
            if let reference = reference(locale: current, key: key) { return (reference, current) }
            step = locales.parent(current)
        }
        return nil
    }
}

/// Where the lookups of one locale identifier start in one table.
package struct LocaleStart: Sendable {
    /// The index of the locale that a lookup starts from.
    package let start: Int?
    /// The locale that the caller asked for, in canonical form.
    package let requested: String
    /// The locale of the data that the texts start from. It is "und" when the data has nothing for the language.
    let source: String
    /// True when the texts are the same as the full data gives for the locale that the caller asked for.
    package let isComplete: Bool
    /// True when the list has the locale that the caller asked for (else the lookup starts at a shorter identifier).
    package let isExact: Bool
    /// The locale of the list that the lookup starts at ("fr" for "fr-TH"; "und" when the list has nothing for it).
    package let found: String

    package init(table: TableReader, kind: String, identifier: String) {
        let list = table.locales
        let requested = canonicalLocale(identifier)
        // The lookup starts at the longest prefix of the identifier that the list has.
        var candidate = requested
        var start = list.locale(candidate.utf8)
        while start == nil, let dash = candidate.lastIndex(of: "-") {
            candidate = String(candidate[..<dash])
            start = list.locale(candidate.utf8)
        }
        if start == nil {
            candidate = "und"
            start = list.locale(candidate.utf8)
        }
        if Recorder.isOn { Recorder.write("resolve\t\(kind)\t\(requested)\t\(candidate)") }
        // The texts come from the first locale, from the start up, that has entries in this table.
        var source = "und"
        var step = start
        while let current = step {
            if table.entries(current) != nil { source = list.name(current); break }
            step = list.parent(current)
        }
        self.start = start
        self.requested = requested
        self.source = source
        self.isComplete = candidate == requested && start.map { !table.isNotComplete($0) } == true
        self.isExact = candidate == requested
        self.found = candidate
    }
}

/// The keywords of a locale identifier: the `-u-` extension of BCP 47 ("th-TH-u-ca-buddhist-nu-thai") or ICU's form
/// ("th_TH@calendar=buddhist;numbers=thai"), by their keys of BCP 47 ("ca", "nu", "hc", "fw", "rg", "tz"), and the
/// identifier without them. The values are in lower case, and a calendar has the name that ICU4C and the data use
/// ("gregory" is "gregorian", "ethioaa" is "ethiopic-amete-alem").
package struct LocaleKeywords: Sendable {
    /// The identifier up to its first extension ("-u-", "-t-", "-x-", ...) or "@", with "-" between its parts.
    package let base: String
    package let values: [String: String]

    /// The keys of ICU4C's form that have another key in BCP 47.
    static let legacyKeys = ["calendar": "ca", "numbers": "nu", "hours": "hc", "timezone": "tz", "collation": "co", "currency": "cu",
                             "measure": "ms"]
    static let calendarAliases = ["gregory": "gregorian", "ethioaa": "ethiopic-amete-alem", "islamicc": "islamic-civil"]

    package init(_ identifier: String) {
        var values: [String: String] = [:]
        var text = Substring(identifier)
        if let at = text.firstIndex(of: "@") {
            for pair in text[text.index(after: at)...].split(separator: ";") {
                let sides = pair.split(separator: "=", maxSplits: 1).map { $0.trimmingSpaces.lowercased() }
                guard sides.count == 2, !sides[0].isEmpty else { continue }
                values[LocaleKeywords.legacyKeys[sides[0]] ?? sides[0]] = sides[1]
            }
            text = text[..<at]
        }
        let parts = text.split(separator: "-", omittingEmptySubsequences: false).flatMap { $0.split(separator: "_", omittingEmptySubsequences: false) }
        var baseCount = parts.count
        if let singleton = parts.indices.dropFirst().first(where: { parts[$0].count == 1 }) {
            baseCount = singleton
            var index = singleton, inUnicode = false
            var key: String?, value: [Substring] = []
            func close() {
                if let key, values[key] == nil {
                    var text = value.isEmpty ? "true" : value.joined(separator: "-").lowercased()
                    // ICU4C's legacy value of "-u-ms-uksystem" is "imperial", which its unit preferences do not
                    // read (only "@measure=uksystem" works there).
                    if key == "ms" && text == "uksystem" { text = "imperial" }
                    values[key] = text
                }
                key = nil
                value = []
            }
            while index < parts.count {
                let part = parts[index]
                if part.count == 1 {
                    close()
                    // Everything after "x" is private use, also a "u".
                    if part.lowercased() == "x" { break }
                    inUnicode = part.lowercased() == "u"
                } else if inUnicode {
                    if part.count == 2 {
                        close()
                        key = part.lowercased()
                    } else if key != nil {
                        value.append(part)
                    }
                }
                index += 1
            }
            close()
        }
        if let calendar = values["ca"] { values["ca"] = LocaleKeywords.calendarAliases[calendar] ?? calendar }
        base = parts[..<baseCount].joined(separator: "-")
        self.values = values
    }

    package subscript(key: String) -> String? { values[key] }
}

extension Substring {
    var trimmingSpaces: Substring {
        var text = self
        while text.first == " " { text = text.dropFirst() }
        while text.last == " " { text = text.dropLast() }
        return text
    }
}

/// "de_at" and "de-AT" give "de-AT". "root" gives "und". Keywords are left out. This is not a full BCP 47 parser.
func canonicalLocale(_ identifier: String) -> String {
    let parts = LocaleKeywords(identifier).base.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
    guard let language = parts.first?.lowercased(), language != "root" else { return "und" }
    var result = [language]
    for part in parts.dropFirst() {
        if part.count == 4, part.allSatisfy(\.isLetter) {
            result.append(part.prefix(1).uppercased() + part.dropFirst().lowercased())
        } else if part.count == 2 || (part.count == 3 && part.allSatisfy(\.isNumber)) {
            result.append(part.uppercased())
        } else {
            result.append(part.lowercased())
        }
    }
    return result.joined(separator: "-")
}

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

    /// Where the date, time and joining patterns of a calendar other than the Gregorian one are looked up (decision 98),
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

    /// The pattern that joins a date and a time, for a style (0 full to 3 short), as ICU4C finds it (CalendarData
    /// and DateTimePatternGenerator::setDateTimeFromCalendar): the "at time" pattern of the calendar in the locale and
    /// its parents, else the one of the Gregorian calendar, else the standard pattern of the calendar (with the
    /// fallbacks of its set), else the one of the Gregorian calendar. Root's alias from "at time" to the standard
    /// pattern is not ICU4C's order (decision 96).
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

/// A sorted list of strings in the section of a table: the identifiers of skeletons, or of time zones.
package struct StringList: Sendable {
    let bytes: Bytes
    let at: Int

    var count: Int { bytes.u32(at) }

    package func string(_ index: Int) -> UnsafeRawBufferPointer {
        let start = at + 4 + bytes.u16(at + 4 + 2 * index)
        return UnsafeRawBufferPointer(start: bytes.base + start + 1, count: bytes.u8(start))
    }

    /// The index of a string, by a binary search on its bytes.
    func index(of wanted: String) -> Int? {
        var low = 0, high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = string(middle)
            if candidate.elementsEqual(wanted.utf8) { return middle }
            if candidate.lexicographicallyPrecedes(wanted.utf8) { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

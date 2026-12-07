// Date intervals: "Jan 10 – 20, 2007", "10:00 – 11:30 AM" (ICU4C: the classes DateIntervalFormat and
// DateIntervalInfo of icu4c/source/i18n/dtitvfmt.cpp and dtitvinf.cpp, and udtitvfmt_open).
//
// A formatter is made for a skeleton. ICU4C's interval data has patterns for some skeletons, each with a pattern for
// the greatest field that differs ("MMMd" and "d": "MMM d – d"). The formatter takes the skeleton of the data that is
// nearest to its own, makes the widths of the fields the same as its own, and splits each pattern into a first part
// for the first date and a second part for the second date. Where there is no pattern, it writes the two dates with
// the fallback pattern of the locale ("{0} – {1}").
//
// The code follows ICU4C step by step, also where ICU4C's steps look odd, because the results must be the same.
// Patterns are worked on as UTF-16 code units, as ICU4C does.

import CData
import Core
import DatePatterns
import NumberingSystems

extension DateIntervalFormat {
    // The C value has the 6 tables; the date format reads 4 of them.
    var dateFormat: DateFormat { DateFormat(names: names, patterns: patterns, numbers: numbers, regions: regions, locales: locales) }

    /// A formatter of intervals for a skeleton ("yMMMd", "hm"), in a calendar among those that the code names and a
    /// locale that is known only at run time. nil: the calendar is none of them.
    @usableFromInline
    package func formatter(skeleton: String, capitalization: DateCapitalization = .none, calendarIdentifier: String = "gregorian",
                          among calendars: [CalendarIdentifier], inLocaleIdentifier identifier: String) -> DateIntervalSkeletonFormatter? {
        let format = dateFormat
        guard let calendar = format.chosen(calendarIdentifier, calendars) else { return nil }
        return DateIntervalSkeletonFormatter(format: format, intervals: intervals, skeleton: skeleton, capitalization: capitalization,
                                        calendar: calendar, locale: identifier)
    }
}

/// Formats a range of two moments with the pattern of a skeleton ("yMMMd": "Jan 10 – 20, 2007"), as ICU4C's
/// DateIntervalFormat. Made by `DateIntervalFormat`'s `formatter(skeleton:...)`.
public struct DateIntervalSkeletonFormatter: Sendable {
    /// The pattern for one greatest difference: the part for the first date and the part for the second date
    /// (PatternInfo of ICU4C). `laterFirst`: the first part is for the later date.
    struct Part: Sendable {
        var first: [UInt16] = [], second: [UInt16] = []
        var laterFirst = false
    }

    /// The fields that ICU4C compares, from the greatest: era, year, month, day, AM or PM, hour, minute, second,
    /// millisecond (the index of the interval patterns, kIPI_ERA ... kIPI_MILLISECOND).
    static let era = 0, year = 1, month = 2, date = 3, amPm = 4, hour = 5, minute = 6, second = 7, millisecond = 8
    /// The pattern letter of each field (fgCalendarFieldToPatternLetter) and its level (fgCalendarFieldToLevel).
    static let fieldLetters: [UInt16] = Array("GyMdahmsS".utf16)
    static let fieldLevels = [0, 10, 20, 30, 40, 50, 60, 70, 80]

    /// The formatter for the skeleton as a whole (createInstanceForSkeleton).
    let base: DatePatternFormatter
    let parts: [Part]
    /// The best patterns for the date fields and for the time fields of the skeleton, and the pattern that joins a
    /// date and a time (fDatePattern, fTimePattern, fDateTimeFormat). nil where ICU4C has none.
    let datePattern: String?, timePattern: String?, glue: String?
    let fallback: String
    let capitalization: DateCapitalization
    /// The numbering of the year as "元" for the Japanese calendar of ja; nil otherwise.
    let gannen: Digits?
    /// The formatters of the patterns of the parts, of the date and time patterns, and the pieces of the fallback and
    /// glue patterns, made once (S2, 2026-11-24: a formatter was made from its pattern for every interval).
    let made: Made

    final class Made: @unchecked Sendable {
        /// The formatters of the two parts of each field's pattern, in two arrays: an element is used in place (S2,
        /// 2026-11-24: a pair in one array was copied whole to read one of them).
        let firsts: [DatePatternFormatter?], seconds: [DatePatternFormatter?]
        let date: DatePatternFormatter?, time: DatePatternFormatter?
        let fallbackParts: (texts: [String], zeroFirst: Bool)
        let glueParts: (texts: [String], zeroFirst: Bool)?

        /// The text of two dates by the formatters of the part of a field (the first with the capitalization); nil when
        /// the part has no first formatter. The formatters are used in place, through optional chaining on the array
        /// (S2, 2026-11-24: the pair of large structs was copied out for every interval).
        func partText(_ field: Int, _ capitalization: DateCapitalization, _ x: (DateFields, ZoneContext), _ y: (DateFields, ZoneContext),
                      _ zone: TimeZoneRules?) -> String? {
            guard var out = firsts[field]?.format(x.0, x.1, zone: zone, capitalization: capitalization) else { return nil }
            if let tail = seconds[field]?.format(y.0, y.1, zone: zone, capitalization: .none) { out += tail }
            return out
        }

        init(_ f: consuming DateIntervalSkeletonFormatter.Partial) {
            func formatter(_ pattern: String) -> DatePatternFormatter {
                pattern == f.base.pattern ? f.base : f.base.applyingPattern(pattern, gannen: f.gannen)
            }
            func formatter(_ units: [UInt16]) -> DatePatternFormatter? { units.isEmpty ? nil : formatter(String(decoding: units, as: UTF16.self)) }
            (firsts, seconds) = (f.parts.map { formatter($0.first) }, f.parts.map { formatter($0.second) })
            (date, time) = (f.datePattern.map(formatter), f.timePattern.map(formatter))
            fallbackParts = DateIntervalSkeletonFormatter.twoParts(f.fallback)
            glueParts = f.glue.map(DateIntervalSkeletonFormatter.twoParts)
        }
    }

    /// What `Made` is made from: only passed into its initializer, so not copyable (no copy code; the code review of
    /// 2026-11-29).
    struct Partial: ~Copyable {
        let base: DatePatternFormatter, parts: [Part], datePattern: String?, timePattern: String?, glue: String?, fallback: String, gannen: Digits?
    }

    init?(format: DateFormat, intervals: UnsafePointer<UInt8>, skeleton: String, capitalization: DateCapitalization,
          calendar: CalendarIdentifier, locale: String) {
        // The generator of best patterns, and the tables, as the formatter for the skeleton finds them.
        final class Captured {
            var generator = PatternGenerator()
            var patterns: CalendarTable?
            var start: Int?
            var calendarCode = 0
        }
        let captured = Captured()
        guard var base = format.resolve(nil, nil, nil, calendar, locale, choose: { patterns, start, names, numbers, numbersStart in
            captured.generator = PatternGenerator(patterns: patterns, patternsStart: start, names: names, numbers: numbers,
                                                  numbersStart: numbersStart, calendarCode: names.calendarCode)
            (captured.patterns, captured.start, captured.calendarCode) = (patterns, start, names.calendarCode)
            // The pattern of the skeleton as the matcher keeps it, as ICU4C's createInstanceForSkeleton (its cache).
            return captured.generator.bestPattern(DateIntervalSkeletonFormatter.matcherSkeleton(skeleton))
        }), let patterns = captured.patterns else { return nil }
        base.capitalization = capitalization
        self.base = base
        self.capitalization = capitalization
        let generator = captured.generator
        // Every best pattern of ICU4C's interval formatter is DateFormat::getBestPattern, which caches it under the
        // skeleton as the matcher keeps it and makes it from that skeleton.
        func best(_ text: String) -> String { generator.bestPattern(DateIntervalSkeletonFormatter.matcherSkeleton(text)) }

        if base.calendar == "japanese", locale.split(separator: "-").first == "ja" {
            gannen = format.resolve(nil, nil, "y\u{5E74}", calendar, locale)?.fieldDigits[UInt8(ascii: "y")]
        } else {
            gannen = nil
        }

        let table = TableReader(table: intervals, locales: format.locales, kind: 18, name: "dates/intervals")
        if Recorder.isOn { Recorder.write("key\tdates/intervals\tcalendar\t\(base.calendar)") }
        let info = IntervalInfo(table: CalendarTable(table: table), start: LocaleStart(table: table, kind: "dates/intervals", identifier: locale).start,
                                calendarCode: captured.calendarCode)
        fallback = info.fallback

        var builder = Builder(info: info, skeleton: Array(skeleton.utf16), best: best)
        let converted = DateIntervalSkeletonFormatter.normalizedHours(Array(skeleton.utf16), best: best)
        let split = DateIntervalSkeletonFormatter.dateTimeSkeletons(converted)
        var glue: String?
        if !split.time.isEmpty && !split.date.isEmpty {
            // DateTimePatterns[kDateTime] of the Gregorian calendar, whatever the calendar: the medium date-time pattern.
            if let text = patterns.text(from: captured.start, group: 1 << 8 | 2, item: DateStyle.medium.rawValue, kind: "dates/patterns") {
                let pattern = String(text.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)[0])
                if pattern.utf16.count >= 3 { glue = pattern }
            }
        }
        builder.build(split, glue: glue)
        self.parts = builder.parts
        self.datePattern = builder.datePattern
        self.timePattern = builder.timePattern
        self.glue = glue
        made = Made(Partial(base: base, parts: builder.parts, datePattern: builder.datePattern, timePattern: builder.timePattern, glue: glue,
                            fallback: fallback, gannen: gannen))
    }

    /// The text of an interval between two points in time in a time zone (seconds from 1 January 1970 UTC).
    public func format(fromSecondsSince1970 from: Double, toSecondsSince1970 to: Double, in zone: TimeZoneRules) -> String {
        format(base.fields(secondsSince1970: from, in: zone), base.fields(secondsSince1970: to, in: zone), zone: zone)
    }

    /// The text of an interval between two local times: seconds from 1 January 1970 at an offset from UTC (the zone
    /// fields of the pattern show the offset).
    package func format(fromSecondsSince1970 from: Double, toSecondsSince1970 to: Double, offsetFromUTC offset: Int) -> String {
        func value(_ seconds: Double) -> (DateFields, ZoneContext) {
            (base.fields(secondsSince1970: seconds, offsetFromUTC: offset), ZoneContext(seconds: seconds, offset: offset, daylight: 0))
        }
        return format(value(from), value(to), zone: nil)
    }

    /// `zone`: the zone of both dates, for the names of zone fields (nil: an offset only).
    func format(_ a: (DateFields, ZoneContext), _ b: (DateFields, ZoneContext), zone: TimeZoneRules?) -> String {
        // The fields from the era down, compared without arrays (S2, 2026-11-24).
        func value(_ f: DateFields, _ field: Int) -> Int {
            switch field {
            case 0: return f.era
            case 1: return f.year
            case 2: return f.month
            case 3: return f.day
            case 4: return f.hour < 12 ? 0 : 1
            case 5: return f.hour % 12
            case 6: return f.minute
            case 7: return f.second
            default: return f.millisecond
            }
        }
        guard let field = (0..<9).first(where: { value(a.0, $0) != value(b.0, $0) }) else {
            // The same in all fields down to the millisecond: one date.
            return text(base, true, a, zone)
        }
        let sameDay = field >= DateIntervalSkeletonFormatter.amPm
        let part = parts[field]
        if part.first.isEmpty && part.second.isEmpty {
            if DateIntervalSkeletonFormatter.isFieldUnitIgnored(Array(base.pattern.utf16), field) {
                // The greatest difference is smaller than the smallest field of the pattern.
                return text(base, true, a, zone)
            }
            return fallbackFormat(base, sameDay, a, b, zone)
        }
        let (x, y) = part.laterFirst ? (b, a) : (a, b)
        if let out = made.partText(field, capitalization, x, y, zone) { return out }
        return fallbackFormat(made.seconds[field]!, sameDay, a, b, zone)
    }

    /// One date with a formatter of a pattern; `capitalize`: with the capitalization of the formatter (else none).
    private func text(_ formatter: DatePatternFormatter, _ capitalize: Bool, _ value: (DateFields, ZoneContext), _ zone: TimeZoneRules?) -> String {
        formatter.format(value.0, value.1, zone: zone, capitalization: capitalize ? capitalization : .none)
    }

    /// fallbackFormatRange: the two dates in the fallback pattern of the locale.
    private func range(_ formatter: DatePatternFormatter, _ capitalize: Bool, _ a: (DateFields, ZoneContext), _ b: (DateFields, ZoneContext),
                       _ zone: TimeZoneRules?) -> String {
        let (t, zeroFirst) = made.fallbackParts
        return zeroFirst ? t[0] + text(formatter, capitalize, a, zone) + t[1] + text(formatter, false, b, zone) + t[2]
                         : t[0] + text(formatter, capitalize, b, zone) + t[1] + text(formatter, false, a, zone) + t[2]
    }

    /// fallbackFormat: on the same day with a date and a time, the date once and the range of the times.
    private func fallbackFormat(_ formatter: DatePatternFormatter, _ sameDay: Bool, _ a: (DateFields, ZoneContext), _ b: (DateFields, ZoneContext),
                                _ zone: TimeZoneRules?) -> String {
        guard sameDay, let date = made.date, let time = made.time, let (t, timeFirst) = made.glueParts else { return range(formatter, true, a, b, zone) }
        if timeFirst {
            return t[0] + range(time, true, a, b, zone) + t[1] + text(date, false, a, zone) + t[2]
        }
        return t[0] + text(date, true, a, zone) + t[1] + range(time, false, a, b, zone) + t[2]
    }

    /// The texts before, between and after the 2 arguments of a pattern of SimpleFormatter, and whether {0} comes first.
    static func twoParts(_ pattern: String) -> (texts: [String], zeroFirst: Bool) {
        let zero: UnicodeScalar = "\u{F0000}", one: UnicodeScalar = "\u{F0001}"
        let marked = icuSimpleFormat(pattern, [String(zero), String(one)])
        var texts = [""], zeroFirst = true, seen = false
        for scalar in marked.unicodeScalars {
            if scalar == zero || scalar == one {
                if !seen { zeroFirst = scalar == zero }
                seen = true
                texts.append("")
            } else {
                texts[texts.count - 1].unicodeScalars.append(scalar)
            }
        }
        while texts.count < 3 { texts.append("") }
        return (texts, zeroFirst)
    }
}

// MARK: - The interval data of a locale (DateIntervalInfo)

struct IntervalInfo {
    static let letters = Array("GyQMwWdDEFaBhHkKmsSzv".utf8)   // DataBuild/kind_date_intervals.py

    /// The patterns of each skeleton, by the index of the greatest difference ("" where there is none).
    var patterns: [[UInt16]: [[UInt16]]] = [:]
    /// The skeletons in the order of ICU4C's hash table, which decides between two that are equally near.
    var order: [[UInt16]] = []
    var fallback = "{0} \u{2013} {1}"
    /// The first date of the fallback pattern is the later date (getDefaultOrder).
    var laterFirst = false

    /// The field of a letter of greatest difference, as ICU4C reads it; nil for the letters that it skips.
    static func field(_ letter: UInt8) -> Int? {
        switch letter {
        case UInt8(ascii: "G"): return DateIntervalSkeletonFormatter.era
        case UInt8(ascii: "y"): return DateIntervalSkeletonFormatter.year
        case UInt8(ascii: "M"): return DateIntervalSkeletonFormatter.month
        case UInt8(ascii: "d"): return DateIntervalSkeletonFormatter.date
        case UInt8(ascii: "a"), UInt8(ascii: "B"): return DateIntervalSkeletonFormatter.amPm
        case UInt8(ascii: "h"), UInt8(ascii: "H"): return DateIntervalSkeletonFormatter.hour
        case UInt8(ascii: "m"): return DateIntervalSkeletonFormatter.minute
        default: return nil
        }
    }

    /// The data as DateIntervalInfo::initializeData reads it: the locale and its parents for the calendar, then the
    /// same for the calendar that root names in its place. A pattern that is already there stays.
    init(table: CalendarTable, start: Int?, calendarCode: Int) {
        if let text = table.text(from: start, group: calendarCode << 8 | 1, item: 0, kind: "dates/intervals") {
            let units = Array(text.utf16)
            if let zero = IntervalInfo.index(of: Array("{0}".utf16), in: units), let one = IntervalInfo.index(of: Array("{1}".utf16), in: units) {
                fallback = text
                laterFirst = zero > one
            }
        }
        guard let strings = table.strings else { return }
        var insertion: [[UInt16]] = []
        var group = calendarCode << 8
        for _ in 0..<8 {
            var step = start
            while let locale = step {
                if let range = table.table.entries(locale) {
                    var entry = table.table.lowerBound(range, key: group << 16)
                    var found: [(skeleton: [UInt16], letter: UInt8, pattern: String)] = []
                    while entry < range.upperBound, table.table.key(entry) >> 16 == group {
                        let item = table.table.key(entry) & 0xFFFF
                        let skeleton = Array(String(decoding: strings.string(item >> 5), as: UTF8.self).utf16)
                        found.append((skeleton, IntervalInfo.letters[item & 31], table.table.string(table.table.referenceOf(entry: entry))))
                        entry += 1
                    }
                    // The skeletons are in the order of ICU4C's resource tables already; the letters of one skeleton are
                    // put in that order too (ASCII: "B" before "a").
                    let sorted = found.enumerated().sorted { ($0.element.skeleton == $1.element.skeleton) ? $0.element.letter < $1.element.letter : $0.offset < $1.offset }
                    for (_, item) in sorted {
                        guard let field = IntervalInfo.field(item.letter) else { continue }
                        if patterns[item.skeleton] == nil {
                            patterns[item.skeleton] = Array(repeating: [], count: 9)
                            insertion.append(item.skeleton)
                        }
                        if patterns[item.skeleton]![field].isEmpty { patterns[item.skeleton]![field] = Array(item.pattern.utf16) }
                    }
                }
                step = table.table.locales.parent(locale)
            }
            guard let next = table.fallback(group) else { break }
            group = next
        }
        order = IntervalInfo.hashOrder(insertion)
    }

    static func index(of part: [UInt16], in text: [UInt16]) -> Int? {
        guard part.count <= text.count else { return nil }
        return (0...(text.count - part.count)).first { text[$0..<($0 + part.count)].elementsEqual(part) }
    }

    /// The order in which ICU4C's hash table (uhash, with the hash of UnicodeString) gives back its keys: by the slot
    /// that each key takes when the keys are put in, in this order.
    static func hashOrder(_ keys: [[UInt16]]) -> [[UInt16]] {
        let primes = [7, 13, 31, 61, 127, 251, 509, 1021, 2039, 4093, 8191, 16381, 32749, 65521]
        func hash(_ key: [UInt16]) -> Int {
            var value: UInt32 = 0
            let step = (key.count - 32) / 32 + 1
            var index = 0
            while index < key.count {
                value = value &* 37 &+ UInt32(key[index])
                index += step
            }
            let signed = Int32(bitPattern: value)
            return Int(signed == 0 ? 1 : signed) & 0x7FFF_FFFF
        }
        func place(_ code: Int, _ key: [UInt16], _ slots: inout [(Int, [UInt16])?]) {
            let length = slots.count
            var index = (code ^ 0x400_0000) % length, jump = 0
            while slots[index] != nil {
                if jump == 0 { jump = code % (length - 1) + 1 }
                index = (index + jump) % length
            }
            slots[index] = (code, key)
        }
        var primeIndex = 4
        var slots = [(Int, [UInt16])?](repeating: nil, count: primes[primeIndex])
        var count = 0
        for key in keys {
            if count > slots.count / 2, primeIndex + 1 < primes.count {
                primeIndex += 1
                let old = slots
                slots = [(Int, [UInt16])?](repeating: nil, count: primes[primeIndex])
                for element in old.reversed() { if let element { place(element.0, element.1, &slots) } }
            }
            place(hash(key), key, &slots)
            count += 1
        }
        return slots.compactMap { $0?.1 }
    }

    func pattern(_ skeleton: [UInt16], _ field: Int) -> [UInt16] { patterns[skeleton]?[field] ?? [] }

    /// How many times each letter A to z is in a skeleton (parseSkeleton).
    static func widths(_ skeleton: [UInt16]) -> [Int] {
        var result = [Int](repeating: 0, count: 58)
        for unit in skeleton where unit >= 0x41 && unit < 0x41 + 58 { result[Int(unit) - 0x41] += 1 }
        return result
    }

    /// getBestSkeleton: the nearest skeleton of the data, and how it differs: 0 the same fields, 1 the same fields
    /// with other widths, -1 other fields, 2 the same after z, k, K, a and b are taken as v, H, h and nothing.
    func bestSkeleton(_ skeleton: [UInt16]) -> (skeleton: [UInt16], difference: Int)? {
        var input = skeleton, replaced = false
        if input.contains(where: { Array("zkKab".utf16).contains($0) }) {
            input = input.compactMap { unit in
                switch unit {
                case UInt16(UInt8(ascii: "z")): return UInt16(UInt8(ascii: "v"))
                case UInt16(UInt8(ascii: "k")): return UInt16(UInt8(ascii: "H"))
                case UInt16(UInt8(ascii: "K")): return UInt16(UInt8(ascii: "h"))
                case UInt16(UInt8(ascii: "a")), UInt16(UInt8(ascii: "b")): return nil
                default: return unit
                }
            }
            replaced = true
        }
        let inputWidths = IntervalInfo.widths(input)
        var bestDistance = Int(Int32.max), best: [UInt16]? = nil, difference = 0
        for candidate in order {
            let widths = IntervalInfo.widths(candidate)
            var distance = 0, fieldDifference = 1
            for i in 0..<58 where inputWidths[i] != widths[i] {
                if inputWidths[i] == 0 || widths[i] == 0 {
                    fieldDifference = -1
                    distance += 0x1000
                } else if i == Int(UInt8(ascii: "M")) - 0x41, (inputWidths[i] <= 2) != (widths[i] <= 2) {
                    distance += 0x100
                } else {
                    distance += abs(inputWidths[i] - widths[i])
                }
            }
            if distance < bestDistance {
                (best, bestDistance, difference) = (candidate, distance, fieldDifference)
            }
            if distance == 0 {
                difference = 0
                break
            }
        }
        if replaced && difference != -1 { difference = 2 }
        return best.map { ($0, difference) }
    }
}

// MARK: - Making the parts (DateIntervalFormat::initializePattern)

extension DateIntervalSkeletonFormatter {
    struct Builder {
        let info: IntervalInfo
        /// The skeleton as the caller gave it (fSkeleton).
        let skeleton: [UInt16]
        let best: (String) -> String
        var parts: [Part]
        var datePattern: String?, timePattern: String?

        init(info: IntervalInfo, skeleton: [UInt16], best: @escaping (String) -> String) {
            (self.info, self.skeleton, self.best) = (info, skeleton, best)
            parts = Array(repeating: Part(laterFirst: info.laterFirst), count: 9)
        }

        func bestPattern(_ units: [UInt16]) -> String { best(String(decoding: units, as: UTF16.self)) }

        /// setPatternInfo with no first part: only the second part and the order change.
        mutating func setSecond(_ field: Int, _ pattern: String) {
            parts[field].second = Array(pattern.utf16)
            parts[field].laterFirst = info.laterFirst
        }

        /// setIntervalPattern(field, pattern, order): the order from a prefix, then the split into two parts.
        mutating func set(_ field: Int, _ given: [UInt16], laterFirst: Bool? = nil) {
            var pattern = given, order = laterFirst ?? info.laterFirst
            let latest = Array("latestFirst:".utf16), earliest = Array("earliestFirst:".utf16)
            if pattern.starts(with: latest) {
                order = true
                pattern.removeFirst(latest.count)
            } else if pattern.starts(with: earliest) {
                order = false
                pattern.removeFirst(earliest.count)
            }
            let split = DateIntervalSkeletonFormatter.splitPoint(pattern)
            parts[field] = Part(first: Array(pattern[..<split]), second: Array(pattern[split...]), laterFirst: order)
        }

        mutating func build(_ split: (date: [UInt16], normalizedDate: [UInt16], time: [UInt16], normalizedTime: [UInt16]), glue: String?) {
            let found = setSeparateDateTimePatterns(split.normalizedDate, split.normalizedTime)
            func timeOnly() {
                // A time with no date: the time with a short date, for a difference of a day or more.
                let withDate = Array("yMd".utf16) + split.time
                let pattern = bestPattern(withDate)
                for field in [DateIntervalSkeletonFormatter.date, DateIntervalSkeletonFormatter.month, DateIntervalSkeletonFormatter.year] { setSecond(field, pattern) }
                setSecond(DateIntervalSkeletonFormatter.era, bestPattern([UInt16(UInt8(ascii: "G"))] + withDate))
            }
            if !found {
                if !split.time.isEmpty && split.date.isEmpty { timeOnly() }
                return
            }
            if split.time.isEmpty { return }
            if split.date.isEmpty {
                timeOnly()
                return
            }
            // A date and a time. A difference in a field that the skeleton does not have: the skeleton with that field.
            var extended = skeleton
            for (field, letter) in [(DateIntervalSkeletonFormatter.date, "d"), (DateIntervalSkeletonFormatter.month, "M"),
                                    (DateIntervalSkeletonFormatter.year, "y"), (DateIntervalSkeletonFormatter.era, "G")] {
                let unit = letter.utf16.first!
                if !split.date.contains(unit) {
                    extended.insert(unit, at: 0)
                    setSecond(field, bestPattern(extended))
                }
            }
            // A difference within the day: the date, joined to the interval of the times.
            guard let glue else { return }
            let date = bestPattern(split.date)
            for field in [DateIntervalSkeletonFormatter.amPm, DateIntervalSkeletonFormatter.hour, DateIntervalSkeletonFormatter.minute] {
                let part = parts[field]
                if !part.first.isEmpty {
                    let time = String(decoding: part.first + part.second, as: UTF16.self)
                    set(field, Array(icuSimpleFormat(glue, [time, date]).utf16), laterFirst: part.laterFirst)
                }
            }
        }

        /// setSeparateDateTimePtn: the patterns of the data for the skeleton of the time, or else of the date.
        mutating func setSeparateDateTimePatterns(_ date: [UInt16], _ time: [UInt16]) -> Bool {
            var wanted = time.isEmpty ? date : time
            guard let found = info.bestSkeleton(wanted) else { return false }
            var bestSkeleton = found.skeleton
            let difference = found.difference
            if !date.isEmpty { datePattern = bestPattern(date) }
            if !time.isEmpty { timePattern = bestPattern(time) }
            if difference == -1 { return false }
            var extended: ([UInt16], [UInt16]) = ([], [])
            if time.isEmpty {
                _ = setFromData(DateIntervalSkeletonFormatter.date, wanted, bestSkeleton, difference, extend: true, aliased: false, &extended)
                let isExtended = setFromData(DateIntervalSkeletonFormatter.month, wanted, bestSkeleton, difference, extend: true, aliased: false, &extended)
                // From here ICU4C's skeleton and best skeleton are the extended ones, which later steps change in place.
                let aliased = isExtended
                if isExtended { (wanted, bestSkeleton) = extended }
                for field in [DateIntervalSkeletonFormatter.year, DateIntervalSkeletonFormatter.era] {
                    if aliased { (wanted, bestSkeleton) = extended }
                    _ = setFromData(field, wanted, bestSkeleton, difference, extend: true, aliased: aliased, &extended)
                }
            } else {
                for field in [DateIntervalSkeletonFormatter.minute, DateIntervalSkeletonFormatter.hour, DateIntervalSkeletonFormatter.amPm] {
                    _ = setFromData(field, wanted, bestSkeleton, difference, extend: false, aliased: false, &extended)
                }
            }
            return true
        }

        /// setIntervalPattern(field, skeleton, bestSkeleton, differenceInfo, extendedSkeleton, extendedBestSkeleton).
        /// `extended` is the pair of ICU4C's extended skeletons, shared by the calls; `aliased`: the skeleton and the
        /// best skeleton are that pair (a change of the pair changes them). True: the pattern is from an extended skeleton.
        mutating func setFromData(_ field: Int, _ givenSkeleton: [UInt16], _ givenBest: [UInt16], _ givenDifference: Int,
                                  extend: Bool, aliased: Bool, _ extended: inout ([UInt16], [UInt16])) -> Bool {
            var skeleton = givenSkeleton, best = givenBest, difference = givenDifference
            var pattern = info.pattern(best, field)
            if pattern.isEmpty {
                if DateIntervalSkeletonFormatter.isFieldUnitIgnored(best, field) { return false }
                if field == DateIntervalSkeletonFormatter.amPm {
                    pattern = info.pattern(best, DateIntervalSkeletonFormatter.hour)
                    if !pattern.isEmpty {
                        set(field, DateIntervalSkeletonFormatter.adjustFieldWidth(skeleton, best, pattern, difference,
                                                                             suppressDayPeriod: self.skeleton.contains(UInt16(UInt8(ascii: "J")))))
                    }
                    return false
                }
                if extend {
                    let letter = DateIntervalSkeletonFormatter.fieldLetters[field]
                    extended = ([letter] + skeleton, [letter] + best)
                    if aliased { (skeleton, best) = extended }
                    pattern = info.pattern(extended.1, field)
                    if pattern.isEmpty && difference == 0 {
                        let found = info.bestSkeleton(extended.1)
                        difference = found?.difference ?? 0
                        if let found, found.difference != -1 {
                            pattern = info.pattern(found.skeleton, field)
                            best = found.skeleton
                        }
                    }
                }
            }
            guard !pattern.isEmpty else { return false }
            let suppress = self.skeleton.contains(UInt16(UInt8(ascii: "J")))
            if difference != 0 || suppress {
                set(field, DateIntervalSkeletonFormatter.adjustFieldWidth(skeleton, best, pattern, difference, suppressDayPeriod: suppress))
            } else {
                set(field, pattern)
            }
            return extend && !extended.0.isEmpty
        }
    }

    /// staticGetSkeleton of ICU4C (DateTimeMatcher::set and PtnSkeleton::getSkeleton): the skeleton as the matcher keeps
    /// it. One run of letters for each field, the last one given, in the order of the fields; seconds added to minutes
    /// with a fraction; with an hour of 24 (and with j, J or C) no day period. ICU4C's DateFormat::getBestPattern caches
    /// its best pattern under this skeleton and makes the pattern from it: "jjjjh" is "h" ("2 AM"), "jjjjjEa" is
    /// "Ejjjjj" (a narrow day period).
    static func matcherSkeleton(_ text: String) -> String {
        let dayPeriod = 10, hour = 11, minute = 12, second = 13, fraction = 14
        var letters = [UInt8](repeating: 0, count: 16), lengths = [Int](repeating: 0, count: 16)
        let bytes = Array(text.utf8)
        var index = 0, quoted = false
        while index < bytes.count {
            let byte = bytes[index]
            var end = index + 1
            if byte == UInt8(ascii: "'") {
                quoted.toggle()
            } else if !quoted {
                while end < bytes.count, bytes[end] == byte { end += 1 }
                if let field = PatternGenerator.field(of: byte) { (letters[field], lengths[field]) = (byte, end - index) }
            }
            index = end
        }
        if lengths[minute] > 0 && lengths[fraction] > 0 && lengths[second] == 0 { (letters[second], lengths[second]) = (UInt8(ascii: "s"), 1) }
        if lengths[hour] > 0 && letters[hour] != UInt8(ascii: "h") && letters[hour] != UInt8(ascii: "K") { lengths[dayPeriod] = 0 }
        var out: [UInt8] = []
        for field in 0..<16 {
            for _ in 0..<lengths[field] { out.append(letters[field]) }
        }
        return String(decoding: out, as: UTF8.self)
    }

    /// normalizeHourMetacharacters: j, J and C, and the hour letters, become the hour and the day period of the locale.
    static func normalizedHours(_ skeleton: [UInt16], best: (String) -> String) -> [UInt16] {
        var result = skeleton
        var hourLetter: UInt16 = 0, dayPeriod: UInt16 = 0
        var hourStart = 0, hourLength = 0, dayStart = 0, dayLength = 0
        let hours = Array("jJChHkK".utf16), periods = Array("abB".utf16)
        for (i, unit) in result.enumerated() {
            if hours.contains(unit) {
                if hourLetter == 0 { (hourLetter, hourStart) = (unit, i) }
                hourLength += 1
            } else if periods.contains(unit) {
                if dayPeriod == 0 { (dayPeriod, dayStart) = (unit, i) }
                dayLength += 1
            } else if hourLetter != 0 && dayPeriod != 0 {
                break
            }
        }
        guard hourLetter != 0 else { return result }
        var converted = Array(best(String(decoding: [hourLetter], as: UTF16.self)).utf16)
        let quote = UInt16(UInt8(ascii: "'"))
        while let first = converted.firstIndex(of: quote) {
            let second = converted[(first + 1)...].firstIndex(of: quote) ?? first
            converted.removeSubrange(first...second)
        }
        var hourChar = UInt16(UInt8(ascii: "H"))
        if converted.contains(UInt16(UInt8(ascii: "h"))) {
            hourChar = UInt16(UInt8(ascii: "h"))
        } else if converted.contains(UInt16(UInt8(ascii: "K"))) {
            hourChar = UInt16(UInt8(ascii: "K"))
        } else if converted.contains(UInt16(UInt8(ascii: "k"))) {
            hourChar = UInt16(UInt8(ascii: "k"))
        }
        if converted.contains(UInt16(UInt8(ascii: "b"))) {
            dayPeriod = UInt16(UInt8(ascii: "b"))
        } else if converted.contains(UInt16(UInt8(ascii: "B"))) {
            dayPeriod = UInt16(UInt8(ascii: "B"))
        } else if dayPeriod == 0 {
            dayPeriod = UInt16(UInt8(ascii: "a"))
        }
        var replacement = [hourChar]
        if hourChar != UInt16(UInt8(ascii: "H")) && hourChar != UInt16(UInt8(ascii: "k")) {
            let count = dayLength >= 5 || hourLength >= 5 ? 5 : dayLength >= 3 || hourLength >= 3 ? 3 : 1
            replacement += Array(repeating: dayPeriod, count: count)
        }
        result.replaceSubrange(hourStart..<(hourStart + hourLength), with: replacement)
        if dayStart > hourStart { dayStart += replacement.count - hourLength }
        // As ICU4C's UnicodeString::remove, which pins its start and length to the text: the hour letters need not be
        // together ("kaCC": k, a, CC), and then the day period's start can fall before the text (it was a trap; found
        // 2026-11-26 by the interval monkey with MONKEY_SEED=22: "dkkaaaCCCC").
        let start = min(max(dayStart, 0), result.count)
        result.removeSubrange(start..<(start + min(max(dayLength, 0), result.count - start)))
        return result
    }

    /// getDateTimeSkeleton: the date letters and the time letters of a skeleton, and their normalized forms
    /// (y and d once, E up to EEE as EEE, M and MM as M, one hour letter, m, z and v once).
    static func dateTimeSkeletons(_ skeleton: [UInt16]) -> (date: [UInt16], normalizedDate: [UInt16], time: [UInt16], normalizedTime: [UInt16]) {
        var date: [UInt16] = [], normalizedDate: [UInt16] = [], time: [UInt16] = [], normalizedTime: [UInt16] = []
        var eCount = 0, dCount = 0, monthCount = 0, yCount = 0, minuteCount = 0, vCount = 0, zCount = 0
        var hourChar: UInt16 = 0
        for unit in skeleton {
            switch Character(UnicodeScalar(unit) ?? " ") {
            case "E": date.append(unit); eCount += 1
            case "d": date.append(unit); dCount += 1
            case "M": date.append(unit); monthCount += 1
            case "y": date.append(unit); yCount += 1
            case "G", "Y", "u", "Q", "q", "L", "l", "W", "w", "D", "F", "g", "e", "c", "U", "r":
                normalizedDate.append(unit)
                date.append(unit)
            case "h", "H", "k", "K":
                time.append(unit)
                if hourChar == 0 { hourChar = unit }
            case "m": time.append(unit); minuteCount += 1
            case "z": zCount += 1; time.append(unit)
            case "v": vCount += 1; time.append(unit)
            case "a", "V", "Z", "j", "s", "S", "A", "b", "B":
                time.append(unit)
                normalizedTime.append(unit)
            default: break
            }
        }
        normalizedDate += Array(repeating: UInt16(UInt8(ascii: "y")), count: yCount)
        if monthCount != 0 {
            normalizedDate += Array(repeating: UInt16(UInt8(ascii: "M")), count: monthCount < 3 ? 1 : min(monthCount, 5))
        }
        if eCount != 0 {
            normalizedDate += Array(repeating: UInt16(UInt8(ascii: "E")), count: eCount <= 3 ? 1 : min(eCount, 5))
        }
        if dCount != 0 { normalizedDate.append(UInt16(UInt8(ascii: "d"))) }
        if hourChar != 0 { normalizedTime.append(hourChar) }
        if minuteCount != 0 { normalizedTime.append(UInt16(UInt8(ascii: "m"))) }
        if zCount != 0 { normalizedTime.append(UInt16(UInt8(ascii: "z"))) }
        if vCount != 0 { normalizedTime.append(UInt16(UInt8(ascii: "v"))) }
        return (date, normalizedDate, time, normalizedTime)
    }

    static func isLetter(_ unit: UInt16) -> Bool {
        (unit >= 0x61 && unit <= 0x7A) || (unit >= 0x41 && unit <= 0x5A)
    }

    /// splitPatternInto2Part: the first part ends where a pattern letter comes for the second time.
    static func splitPoint(_ pattern: [UInt16]) -> Int {
        var repeated = [Bool](repeating: false, count: 58)
        var inQuote = false, previous: UInt16 = 0, count = 0, found = false
        var i = 0
        while i < pattern.count {
            let unit = pattern[i]
            if unit != previous && count > 0 {
                if !repeated[Int(previous) - 0x41] {
                    repeated[Int(previous) - 0x41] = true
                } else {
                    found = true
                    break
                }
                count = 0
            }
            if unit == UInt16(UInt8(ascii: "'")) {
                if i + 1 < pattern.count && pattern[i + 1] == UInt16(UInt8(ascii: "'")) { i += 1 } else { inQuote.toggle() }
            } else if !inQuote && isLetter(unit) {
                previous = unit
                count += 1
            }
            i += 1
        }
        if count > 0 && !found && !repeated[Int(previous) - 0x41] { count = 0 }
        return i - count
    }

    /// The level of a pattern letter: the larger, the smaller the field (SimpleDateFormat::getLevelFromChar).
    static func level(_ unit: UInt16) -> Int {
        switch Character(UnicodeScalar(unit) ?? " ") {
        case "G", "O", "V", "X", "Z", "g", "l", "v", "x", "z": return 0
        case "U", "Y", "r", "u", "y": return 10
        case "D", "L", "M", "Q", "q", "w": return 20
        case "E", "F", "W", "c", "d", "e": return 30
        case "A", "a": return 40
        case "H", "K", "h", "k": return 50
        case "m": return 60
        case "s": return 70
        case "S": return 80
        default: return -1
        }
    }

    /// isFieldUnitIgnored: true when every field of the pattern is greater than the field.
    static func isFieldUnitIgnored(_ pattern: [UInt16], _ field: Int) -> Bool {
        let fieldLevel = fieldLevels[field]
        var inQuote = false, previous: UInt16 = 0, count = 0
        var i = 0
        while i < pattern.count {
            let unit = pattern[i]
            if unit != previous && count > 0 {
                if fieldLevel <= level(previous) { return false }
                count = 0
            }
            if unit == UInt16(UInt8(ascii: "'")) {
                if i + 1 < pattern.count && pattern[i + 1] == UInt16(UInt8(ascii: "'")) { i += 1 } else { inQuote.toggle() }
            } else if !inQuote && isLetter(unit) {
                previous = unit
                count += 1
            }
            i += 1
        }
        if count > 0 && fieldLevel <= level(previous) { return false }
        return true
    }

    static func replacingAll(_ text: [UInt16], _ old: [UInt16], _ new: [UInt16]) -> [UInt16] {
        guard !old.isEmpty else { return text }
        var out: [UInt16] = [], i = 0
        while i < text.count {
            if i + old.count <= text.count && text[i..<(i + old.count)].elementsEqual(old) {
                out += new
                i += old.count
            } else {
                out.append(text[i])
                i += 1
            }
        }
        return out
    }

    /// findReplaceInPattern: a replacement outside the quoted texts of a pattern.
    static func replacingOutsideQuotes(_ text: [UInt16], _ old: String, _ new: String) -> [UInt16] {
        let quote = UInt16(UInt8(ascii: "'"))
        let old = Array(old.utf16), new = Array(new.utf16)
        guard var first = text.firstIndex(of: quote) else { return replacingAll(text, old, new) }
        var result: [UInt16] = [], source = text
        while true {
            let second = source[(first + 1)...].firstIndex(of: quote) ?? source.count - 1
            result += replacingAll(Array(source[..<first]), old, new)
            result += source[first...second]
            source.removeFirst(second + 1)
            guard let next = source.firstIndex(of: quote) else { break }
            first = next
        }
        return result + replacingAll(source, old, new)
    }

    /// u_isWhitespace, or a space: what UnicodeString::trim takes away.
    static func isTrimmed(_ scalar: UnicodeScalar) -> Bool {
        if scalar == " " || (0x09...0x0D).contains(scalar.value) || (0x1C...0x1F).contains(scalar.value) { return true }
        if [0x00A0, 0x2007, 0x202F].contains(scalar.value) { return false }
        switch scalar.properties.generalCategory {
        case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
        default: return false
        }
    }

    /// adjustFieldWidth: the widths of the fields of the input skeleton in a pattern of the best skeleton of the data.
    static func adjustFieldWidth(_ input: [UInt16], _ bestMatch: [UInt16], _ pattern: [UInt16], _ difference: Int, suppressDayPeriod: Bool) -> [UInt16] {
        var adjusted = pattern
        let inputWidths = IntervalInfo.widths(input)
        var bestWidths = IntervalInfo.widths(bestMatch)
        if suppressDayPeriod {
            for old in ["\u{A0}a", "\u{202F}a", "a\u{A0}", "a\u{202F}", "a"] { adjusted = replacingOutsideQuotes(adjusted, old, "") }
            adjusted = replacingOutsideQuotes(adjusted, "  ", " ")
            var scalars = Array(String(decoding: adjusted, as: UTF16.self).unicodeScalars)
            while let last = scalars.last, isTrimmed(last) { scalars.removeLast() }
            while let first = scalars.first, isTrimmed(first) { scalars.removeFirst() }
            var text = ""
            text.unicodeScalars.append(contentsOf: scalars)
            adjusted = Array(text.utf16)
        }
        if difference == 2 {
            if input.contains(UInt16(UInt8(ascii: "z"))) { adjusted = replacingOutsideQuotes(adjusted, "v", "z") }
            if input.contains(UInt16(UInt8(ascii: "K"))) { adjusted = replacingOutsideQuotes(adjusted, "h", "K") }
            if input.contains(UInt16(UInt8(ascii: "k"))) { adjusted = replacingOutsideQuotes(adjusted, "H", "k") }
            if input.contains(UInt16(UInt8(ascii: "b"))) { adjusted = replacingOutsideQuotes(adjusted, "a", "b") }
        }
        let aIndex = Int(UInt8(ascii: "a")) - 0x41, bIndex = Int(UInt8(ascii: "b")) - 0x41
        if adjusted.contains(UInt16(UInt8(ascii: "a"))) && bestWidths[aIndex] == 0 { bestWidths[aIndex] = 1 }
        if adjusted.contains(UInt16(UInt8(ascii: "b"))) && bestWidths[bIndex] == 0 { bestWidths[bIndex] = 1 }

        func widened(_ letter: UInt16, _ count: Int) -> Int {
            let key = Int(letter == UInt16(UInt8(ascii: "L")) ? UInt16(UInt8(ascii: "M")) : letter) - 0x41
            let fieldCount = bestWidths[key], inputCount = inputWidths[key]
            return fieldCount == count && inputCount > fieldCount ? inputCount - fieldCount : 0
        }
        var inQuote = false, previous: UInt16 = 0, count = 0
        var i = 0
        while i < adjusted.count {
            let unit = adjusted[i]
            if unit != previous && count > 0 {
                let more = widened(previous, count)
                if more > 0 {
                    adjusted.insert(contentsOf: Array(repeating: previous, count: more), at: i)
                    i += more
                }
                count = 0
            }
            if unit == UInt16(UInt8(ascii: "'")) {
                if i + 1 < adjusted.count && adjusted[i + 1] == UInt16(UInt8(ascii: "'")) { i += 1 } else { inQuote.toggle() }
            } else if !inQuote && isLetter(unit) {
                previous = unit
                count += 1
            }
            i += 1
        }
        if count > 0 {
            let more = widened(previous, count)
            if more > 0 { adjusted += Array(repeating: previous, count: more) }
        }
        return adjusted
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension DateIntervalSkeletonFormatter {
    /// A formatter of intervals for a skeleton ("yMMMd", "hm"), in a calendar among those that the code names and a
    /// locale that is known only at run time. nil: the calendar is none of them.
    @_alwaysEmitIntoClient
    public init?(skeleton: String, capitalization: DateCapitalization = .none, calendarIdentifier: String = "gregorian", among calendars: [CalendarIdentifier], locale: String) {
        guard let made = DateIntervalFormat.tables.formatter(skeleton: skeleton, capitalization: capitalization, calendarIdentifier: calendarIdentifier, among: calendars, inLocaleIdentifier: locale) else { return nil }
        self = made
    }
}

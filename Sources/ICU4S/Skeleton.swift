// The best pattern of a locale for a skeleton: "yMMMd" gives "d. MMM y" in German.
//
// This is a port of the date-time pattern generator of ICU4C (i18n/dtptngen.cpp), function by
// function, so that the result is the same pattern. The names in the comments are those of ICU4C.

/// One row of the table of pattern letters: the letter, its field, how it shows the field
/// (a number is above 0, a name is below 0), and the smallest count of letters for the row.
private struct FieldRow {
    let letter: UInt8
    let field: Int
    let type: Int
    let minimum: Int
}

private let numeric = 0x100, delta = 0x10
private let narrow = -0x101, shorter = -0x102, short = -0x103, long = -0x104
private let extraField = 0x10000, missingField = 0x1000

// The fields, in the order of ICU4C.
private let eraField = 0, yearField = 1, quarterField = 2, monthField = 3, weekOfYearField = 4, weekOfMonthField = 5
private let weekdayField = 6, dayOfYearField = 7, dayOfWeekInMonthField = 8, dayField = 9, dayPeriodField = 10
private let hourField = 11, minuteField = 12, secondField = 13, fractionField = 14, zoneField = 15, fieldCount = 16

private func row(_ letter: Character, _ field: Int, _ type: Int, _ minimum: Int) -> FieldRow {
    FieldRow(letter: letter.asciiValue!, field: field, type: type, minimum: minimum)
}

/// dtTypes of ICU4C.
private let rows: [FieldRow] = [
    row("G", eraField, short, 1), row("G", eraField, long, 4), row("G", eraField, narrow, 5),
    row("y", yearField, numeric, 1), row("Y", yearField, numeric + delta, 1), row("u", yearField, numeric + 2 * delta, 1),
    row("r", yearField, numeric + 3 * delta, 1), row("U", yearField, short, 1), row("U", yearField, long, 4), row("U", yearField, narrow, 5),
    row("Q", quarterField, numeric, 1), row("Q", quarterField, short, 3), row("Q", quarterField, long, 4), row("Q", quarterField, narrow, 5),
    row("q", quarterField, numeric + delta, 1), row("q", quarterField, short - delta, 3), row("q", quarterField, long - delta, 4),
    row("q", quarterField, narrow - delta, 5),
    row("M", monthField, numeric, 1), row("M", monthField, short, 3), row("M", monthField, long, 4), row("M", monthField, narrow, 5),
    row("L", monthField, numeric + delta, 1), row("L", monthField, short - delta, 3), row("L", monthField, long - delta, 4),
    row("L", monthField, narrow - delta, 5), row("l", monthField, numeric + delta, 1),
    row("w", weekOfYearField, numeric, 1),
    row("W", weekOfMonthField, numeric, 1),
    row("E", weekdayField, short, 1), row("E", weekdayField, long, 4), row("E", weekdayField, narrow, 5), row("E", weekdayField, shorter, 6),
    row("c", weekdayField, numeric + 2 * delta, 1), row("c", weekdayField, short - 2 * delta, 3), row("c", weekdayField, long - 2 * delta, 4),
    row("c", weekdayField, narrow - 2 * delta, 5), row("c", weekdayField, shorter - 2 * delta, 6),
    row("e", weekdayField, numeric + delta, 1), row("e", weekdayField, short - delta, 3), row("e", weekdayField, long - delta, 4),
    row("e", weekdayField, narrow - delta, 5), row("e", weekdayField, shorter - delta, 6),
    row("d", dayField, numeric, 1), row("d", dayField, short, 3), row("g", dayField, numeric + delta, 1),
    row("D", dayOfYearField, numeric, 1),
    row("F", dayOfWeekInMonthField, numeric, 1),
    row("a", dayPeriodField, short, 1), row("a", dayPeriodField, long, 4), row("a", dayPeriodField, narrow, 5),
    row("b", dayPeriodField, short - delta, 1), row("b", dayPeriodField, long - delta, 4), row("b", dayPeriodField, narrow - delta, 5),
    row("B", dayPeriodField, short - 3 * delta, 1), row("B", dayPeriodField, long - 3 * delta, 4), row("B", dayPeriodField, narrow - 3 * delta, 5),
    row("H", hourField, numeric + 10 * delta, 1), row("k", hourField, numeric + 11 * delta, 1), row("h", hourField, numeric, 1),
    row("K", hourField, numeric + delta, 1),
    row("J", hourField, numeric + 5 * delta, 1), row("j", hourField, numeric + 6 * delta, 1), row("C", hourField, numeric + 7 * delta, 1),
    row("m", minuteField, numeric, 1),
    row("s", secondField, numeric, 1), row("A", secondField, numeric + delta, 1),
    row("S", fractionField, numeric, 1),
    row("v", zoneField, short - 2 * delta, 1), row("v", zoneField, long - 2 * delta, 4),
    row("z", zoneField, short, 1), row("z", zoneField, long, 4),
    row("Z", zoneField, narrow - delta, 1), row("Z", zoneField, long - delta, 4), row("Z", zoneField, short - delta, 5),
    row("O", zoneField, short - delta, 1), row("O", zoneField, long - delta, 4),
    row("V", zoneField, short - delta, 1), row("V", zoneField, long - delta, 2), row("V", zoneField, long - 1 - delta, 3),
    row("V", zoneField, long - 2 - delta, 4),
    row("X", zoneField, narrow - delta, 1), row("X", zoneField, short - delta, 2), row("X", zoneField, long - delta, 4),
    row("x", zoneField, narrow - delta, 1), row("x", zoneField, short - delta, 2), row("x", zoneField, long - delta, 4),
]

/// getCanonicalIndex of ICU4C: the row of a run of one letter. nil for text that is not a field.
private func canonicalRow(_ token: [UInt8]) -> FieldRow? {
    guard let letter = token.first, token.allSatisfy({ $0 == letter }) else { return nil }
    var index = 0
    while index < rows.count {
        if rows[index].letter != letter { index += 1; continue }
        if index + 1 == rows.count || rows[index + 1].letter != letter { return rows[index] }
        if rows[index + 1].minimum <= token.count { index += 1; continue }
        return rows[index]
    }
    return nil
}

/// FormatParser of ICU4C: runs of one letter, and each other character alone.
/// ICU4C reads at most 50 tokens of a pattern, and so does this code: what comes after them is not a
/// part of the skeleton of the pattern (the long date of Toki Pona has 57 tokens).
private func tokens(_ pattern: String) -> [[UInt8]] {
    var result: [[UInt8]] = []
    let bytes = Array(pattern.utf8)
    var index = 0, count = 0
    func isLetter(_ byte: UInt8) -> Bool { (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) }
    while index < bytes.count, count < 50 {
        // A character outside of the first plane is 2 tokens in ICU4C (2 units of UTF-16).
        count += bytes[index] >= 0xF0 ? 2 : 1
        let byte = bytes[index]
        if isLetter(byte) {
            var end = index + 1
            while end < bytes.count, bytes[end] == byte { end += 1 }
            result.append(Array(bytes[index..<end]))
            index = end
        } else if byte < 0x80 {
            result.append([byte])
            index += 1
        } else {
            // One character of more bytes: one token.
            var end = index + 1
            while end < bytes.count, bytes[end] & 0xC0 == 0x80 { end += 1 }
            result.append(Array(bytes[index..<end]))
            index = end
        }
    }
    return result
}

/// getQuoteLiteral of ICU4C: the tokens of a quoted text, from its first quote to its last. Returns the index of the last token.
private func quoteLiteral(_ items: [[UInt8]], from start: Int) -> (text: [UInt8], end: Int) {
    var text = items[start]
    var index = start + 1
    while index < items.count {
        if items[index] == [39] {
            if index + 1 < items.count, items[index + 1] == [39] {
                text += items[index] + items[index + 1]
                index += 2
                continue
            }
            text += items[index]
            break
        }
        text += items[index]
        index += 1
    }
    return (text, index)
}

/// PtnSkeleton of ICU4C: for each field, how a skeleton or a pattern shows it.
private struct Skeleton: Equatable {
    var type = [Int](repeating: 0, count: fieldCount)
    var letter = [UInt8](repeating: 0, count: fieldCount)       // original
    var length = [Int](repeating: 0, count: fieldCount)
    var baseLetter = [UInt8](repeating: 0, count: fieldCount)   // baseOriginal
    var baseLength = [Int](repeating: 0, count: fieldCount)

    var mask: Int { (0..<fieldCount).reduce(0) { type[$1] != 0 ? $0 | 1 << $1 : $0 } }
    var base: [UInt8] { (0..<fieldCount).flatMap { [UInt8](repeating: baseLetter[$0], count: baseLength[$0]) } }
    func sameOriginal(_ other: Skeleton) -> Bool { letter == other.letter && length == other.length }

    /// DateTimeMatcher::set of ICU4C.
    init(_ pattern: String) {
        let items = tokens(pattern)
        var index = 0
        while index < items.count {
            let value = items[index]
            if value == [39] {
                index = quoteLiteral(items, from: index).end + 1
                continue
            }
            if let row = canonicalRow(value) {
                letter[row.field] = value[0]
                length[row.field] = value.count
                baseLetter[row.field] = row.letter
                baseLength[row.field] = row.minimum
                type[row.field] = row.type > 0 ? row.type + value.count : row.type
            }
            index += 1
        }
        // Minutes and a fraction of a second, with no seconds: the seconds are added.
        if length[minuteField] != 0 && length[fractionField] != 0 && length[secondField] == 0 {
            set(secondField, rows.first { $0.field == secondField }!, numericLength: 1)
        }
        if length[hourField] != 0 {
            if letter[hourField] == UInt8(ascii: "h") || letter[hourField] == UInt8(ascii: "K") {
                // An hour of 12 with no day period: "a" is added.
                if length[dayPeriodField] == 0 { set(dayPeriodField, rows.first { $0.field == dayPeriodField }!, numericLength: 0) }
            } else {
                // An hour of 24 has no day period.
                type[dayPeriodField] = 0
                (letter[dayPeriodField], length[dayPeriodField], baseLetter[dayPeriodField], baseLength[dayPeriodField]) = (0, 0, 0, 0)
            }
        }
    }

    private mutating func set(_ field: Int, _ row: FieldRow, numericLength: Int) {
        (letter[field], length[field], baseLetter[field], baseLength[field]) = (row.letter, row.minimum, row.letter, row.minimum)
        type[field] = row.type > 0 ? row.type + numericLength : row.type
    }

    /// DateTimeMatcher::getDistance of ICU4C: how far another skeleton is, and which fields it lacks or adds.
    func distance(to other: Skeleton, include: Int) -> (distance: Int, missing: Int, extra: Int) {
        var result = 0, missing = 0, extra = 0
        for field in 0..<fieldCount {
            let mine = include & 1 << field == 0 ? 0 : type[field], theirs = other.type[field]
            if mine == theirs { continue }
            if mine == 0 {
                result += extraField
                extra |= 1 << field
            } else if theirs == 0 {
                result += missingField
                missing |= 1 << field
            } else {
                result += abs(mine - theirs)
            }
        }
        return (result, missing, extra)
    }
}

/// What the pattern for a skeleton takes from the skeleton, beside the fields. With no option, the hour, the
/// minute and the second have the lengths of the pattern of the locale: "hhmm" gives "h:mm a" in English.
public struct ICUSkeletonOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// The hour has the length that the skeleton gives: "hhmm" gives "hh:mm a".
    public static let hourLength = ICUSkeletonOptions(rawValue: 1 << 11)
    public static let minuteLength = ICUSkeletonOptions(rawValue: 1 << 12)
    public static let secondLength = ICUSkeletonOptions(rawValue: 1 << 13)
    public static let allLengths: ICUSkeletonOptions = [.hourLength, .minuteLength, .secondLength]
}

/// The simple formatter of ICU with any number of arguments: "{0} ({2}: {1})".
package func icuSimpleFormat(_ format: String, _ values: [String]) -> String {
    PatternGenerator.simpleFormat(format, values)
}

/// The patterns of one locale and one calendar, and the best pattern for a skeleton.
package struct PatternGenerator {
    private struct Entry {
        let base: [UInt8]
        let skeleton: Skeleton
        var pattern: String
        var skeletonWasSpecified: Bool
    }

    /// PatternMap of ICU4C: 52 lists, by the first letter of the base skeleton. The order matters: of 2
    /// patterns at the same distance, the first one wins.
    private var map = [[Entry]](repeating: [], count: 52)
    private var appendFormats = [String](repeating: "", count: fieldCount)
    private var fieldNames = [String](repeating: "", count: fieldCount)
    private var dateTimeFormats = [String](repeating: "{1} {0}", count: 4)
    private var decimal = "."
    /// The hour letter of the locale, and the first allowed form of the hour ("hB").
    private var defaultHour: UInt8 = UInt8(ascii: "H")
    private var firstAllowed = "H"

    /// A generator with no patterns (createEmptyInstance of ICU4C).
    package init() { defaultHour = 0 }

    /// addPattern and addPatternWithSkeleton of ICU4C.
    mutating func addPattern(_ pattern: String, skeleton: String? = nil, override: Bool) { add(pattern, skeleton: skeleton, override: override) }

    private static func bucket(_ letter: UInt8) -> Int { letter >= 97 ? Int(letter) - 97 + 26 : Int(letter) - 65 }

    /// addPatternWithOptionalSkeleton of ICU4C.
    private mutating func add(_ pattern: String, skeleton specified: String?, override: Bool) {
        let skeleton = Skeleton(specified ?? pattern)
        let base = skeleton.base
        guard let first = base.first else { return }
        let list = map[PatternGenerator.bucket(first)]
        // A pattern with the same base skeleton.
        if let same = list.first(where: { $0.base == base }), !same.skeletonWasSpecified || (specified != nil && !override) {
            if !override { return }
        }
        // A pattern with the same skeleton.
        if let same = list.first(where: { $0.skeleton.sameOriginal(skeleton) }) {
            if !override || (specified != nil && same.skeletonWasSpecified) { return }
        }
        // PatternMap::add: the same base and the same types is the same element.
        if let index = list.firstIndex(where: { $0.base == base && $0.skeleton.type == skeleton.type }) {
            map[PatternGenerator.bucket(first)][index].pattern = pattern
            map[PatternGenerator.bucket(first)][index].skeletonWasSpecified = specified != nil
        } else {
            map[PatternGenerator.bucket(first)].append(Entry(base: base, skeleton: skeleton, pattern: pattern, skeletonWasSpecified: specified != nil))
        }
    }

    /// The generator of a calendar in a locale, from the tables of patterns, names and numbers.
    /// `start`: where the lookups of the locale start in each table.
    /// `standardPatterns`: false for createInstanceNoStdPat of ICU4C, a generator without the date and time styles of the locale.
    package init(patterns: CalendarTable, patternsStart: Int?, names: CalendarNames, numbers: NumbersTable, numbersStart: Int?, calendarCode: Int,
         standardPatterns: Bool = true) {
        // addCanonicalItems: each of these letters alone is a pattern.
        for letter in "GyQMwWEDFdaHmsSv" { add(String(letter), skeleton: nil, override: false) }
        // addICUPatterns: the 4 time patterns and the 4 date patterns.
        func stored(_ set: Int, _ item: Int) -> String? {
            // The date and time patterns are ICU's list (decision 98); the append items are found from the locale.
            let list = set < 2 ? patterns.listLocation(from: patternsStart, calendar: calendarCode) : (start: patternsStart, calendar: calendarCode)
            return patterns.text(from: list.start, group: list.calendar << 8 | set, item: item, kind: "dates/patterns")
                .map { String($0.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)[0]) }
        }
        for set in [1, 0] where standardPatterns {
            for style in 0..<4 {
                if let pattern = stored(set, style) { add(pattern, skeleton: nil, override: false) }
            }
        }
        // addCLDRData: the append items, the names of the fields, the patterns of the skeletons.
        let appendRequests = [0: 0, 1: 1, 2: 2, 3: 3, 4: 4, 6: 6, 9: 5, 11: 7, 12: 8, 13: 9, 15: 10]   // field -> item of the append items
        for field in 0..<fieldCount {
            appendFormats[field] = appendRequests[field].flatMap { stored(6, $0) } ?? "{0} \u{251C}{2}: {1}\u{2524}"
            fieldNames[field] = names.table.find(from: names.start, key: 1 << 16 | field).map { names.table.string($0.reference) } ?? "F\(field)"
        }
        // The skeletons of the locale come first, then those of its parents that it does not have, each in the
        // order of their identifiers: the order in which ICU4C reads its resource bundles.
        let table = patterns.table
        if let strings = patterns.strings {
            var seen: Set<Int> = []
            var group = calendarCode << 8 | 5
            for _ in 0..<8 {
                var step = patternsStart
                while let locale = step {
                    if let range = table.entries(locale) {
                        var entry = table.lowerBound(range, key: group << 16)
                        var found: [(name: String, pattern: String)] = []
                        while entry < range.upperBound, table.key(entry) >> 16 == group {
                            let item = table.key(entry) & 0xFFFF
                            if seen.insert(item).inserted {
                                found.append((String(decoding: strings.string(item), as: UTF8.self), table.string(table.referenceOf(entry: entry))))
                            }
                            entry += 1
                        }
                        // A skeleton with plural forms ("yw|one", "yw|other"): ICU4C does not read the forms, and has
                        // an empty pattern for the skeleton. So does this code: the best pattern of "yw" is empty.
                        var plural: Set<String> = []
                        for (name, pattern) in found {
                            if let bar = name.firstIndex(of: "|") {
                                let skeleton = String(name[..<bar])
                                if plural.insert(skeleton).inserted { add("", skeleton: skeleton, override: true) }
                            } else {
                                add(pattern, skeleton: name, override: true)
                            }
                        }
                    }
                    step = table.locales.parent(locale)
                }
                guard let next = patterns.fallback(group) else { break }
                group = next
            }
        }
        // setDateTimeFromCalendar: the patterns that join a date and a time, in the "at time" form.
        for style in 0..<4 { dateTimeFormats[style] = patterns.joiningPattern(from: patternsStart, calendar: calendarCode, style: style) ?? "{1} {0}" }
        // setDecimalSymbols.
        let digits = numbers.defaultDigits(from: numbersStart)
        decimal = numbers.symbol(0, system: digits.system, from: numbersStart) ?? "."
        // getAllowedHourFormats.
        if let cycle = names.hourCycle() {
            let parts = cycle.split(separator: "|", maxSplits: 1).map(String.init)
            if let letter = parts.first?.utf8.first { defaultHour = letter }
            if parts.count > 1, let first = parts[1].split(separator: " ").first { firstAllowed = String(first) }
        }
        // The keyword hc names the hour letter of j (getAllowedHourFormats of ICU4C); C keeps the first allowed form.
        let hourLetters: [String: UnicodeScalar] = ["h24": "k", "h23": "H", "h12": "h", "h11": "K"]
        if let letter = hourLetters[names.keywords["hc"] ?? ""] { defaultHour = UInt8(ascii: letter) }
    }

    /// mapSkeletonMetacharacters of ICU4C: "j" is the hour of the locale, "C" its first allowed form, "J" an hour with no day period.
    private func mapped(_ skeleton: String) -> (skeleton: String, usesCapitalJ: Bool) {
        var out = "", usesCapitalJ = false, quoted = false
        let bytes = Array(skeleton.utf8)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte == 39 {
                quoted.toggle()
            } else if !quoted {
                if byte == UInt8(ascii: "j") || byte == UInt8(ascii: "C") {
                    var extra = 0
                    while index + 1 < bytes.count, bytes[index + 1] == byte { extra += 1; index += 1 }
                    let hourLength = 1 + (extra & 1)
                    var periodLength = extra < 2 ? 1 : 3 + (extra >> 1)
                    var hour = UInt8(ascii: "h"), period: Character = "a"
                    if byte == UInt8(ascii: "j") {
                        hour = defaultHour
                    } else {
                        hour = firstAllowed.utf8.first ?? UInt8(ascii: "H")
                        if firstAllowed.hasSuffix("B") { period = "B" } else if firstAllowed.hasSuffix("b") { period = "b" }
                    }
                    if hour == UInt8(ascii: "H") || hour == UInt8(ascii: "k") { periodLength = 0 }
                    out += String(repeating: period, count: periodLength) + String(repeating: Character(UnicodeScalar(hour)), count: hourLength)
                } else if byte == UInt8(ascii: "J") {
                    out += "H"
                    usesCapitalJ = true
                } else {
                    out.unicodeScalars.append(UnicodeScalar(byte))
                }
            }
            index += 1
        }
        return (out, usesCapitalJ)
    }

    /// getBestRaw of ICU4C: the pattern whose skeleton is nearest.
    private func bestRaw(_ source: Skeleton, include: Int) -> (entry: Entry, missing: Int, extra: Int)? {
        var best: (entry: Entry, missing: Int, extra: Int)?
        var bestDistance = Int.max, bestMissing = -1
        for list in map {
            for trial in list {
                // yearLengthIsCompatible: a pattern with a year of 2 digits is only for a skeleton with a year of 2 digits.
                if source.type[yearField] > 0 && trial.skeleton.type[yearField] > 0 && trial.skeleton.length[yearField] == 2 && source.length[yearField] != 2 {
                    continue
                }
                let (distance, missing, extra) = source.distance(to: trial.skeleton, include: include)
                if distance < bestDistance || (distance == bestDistance && bestMissing < missing) {
                    bestDistance = distance
                    bestMissing = missing
                    // getPatternFromSkeleton: the first pattern of the list with the same skeleton.
                    best = (list.first { $0.skeleton.sameOriginal(trial.skeleton) } ?? trial, missing, extra)
                    if distance == 0 { return best }
                }
            }
        }
        return best
    }

    /// adjustFieldTypes of ICU4C: the fields of a pattern get the lengths that the skeleton asks for.
    private func adjusted(_ pattern: String, _ request: Skeleton, specified: Skeleton?, usesCapitalJ: Bool, fixFraction: Bool,
                          options: ICUSkeletonOptions) -> String {
        var out: [UInt8] = []
        let items = tokens(pattern)
        var index = 0
        while index < items.count {
            var field = items[index]
            if field == [39] {
                let (text, end) = quoteLiteral(items, from: index)
                out += text
                index = end + 1
                continue
            }
            index += 1
            // isPatternSeparator, and text that is not a field.
            guard let row = canonicalRow(field) else { out += field; continue }
            let type = row.field
            if fixFraction && type == secondField {
                field += Array(decimal.utf8) + [UInt8](repeating: request.letter[fractionField], count: request.length[fractionField])
            } else if request.type[type] != 0 {
                let requestLetter = request.letter[type]
                var requestLength = request.length[type]
                if requestLetter == UInt8(ascii: "E") && requestLength < 3 { requestLength = 3 }
                var length = requestLength
                if (type == hourField || type == minuteField || type == secondField) && options.rawValue & 1 << type == 0 {
                    length = field.count
                } else if let specified, requestLetter != UInt8(ascii: "c"), requestLetter != UInt8(ascii: "e") {
                    let patternIsNumeric = row.type > 0, requestIsNumeric = request.type[type] > 0
                    if specified.length[type] == requestLength || (patternIsNumeric && !requestIsNumeric) || (requestIsNumeric && !patternIsNumeric) {
                        length = field.count
                    }
                }
                var letter = type != hourField && type != monthField && type != weekdayField && (type != yearField || requestLetter == UInt8(ascii: "Y"))
                    ? requestLetter : field[0]
                if letter == UInt8(ascii: "E") && length < 3 { letter = UInt8(ascii: "e") }
                if type == hourField {
                    if usesCapitalJ || requestLetter == defaultHour {
                        letter = defaultHour
                    } else if requestLetter == UInt8(ascii: "h") && defaultHour == UInt8(ascii: "K") {
                        letter = UInt8(ascii: "K")
                    } else if requestLetter == UInt8(ascii: "H") && defaultHour == UInt8(ascii: "k") {
                        letter = UInt8(ascii: "k")
                    } else if requestLetter == UInt8(ascii: "k") && defaultHour == UInt8(ascii: "H") {
                        letter = UInt8(ascii: "H")
                    } else if requestLetter == UInt8(ascii: "K") && defaultHour == UInt8(ascii: "h") {
                        letter = UInt8(ascii: "h")
                    }
                }
                field = [UInt8](repeating: letter, count: length)
            }
            out += field
        }
        return String(decoding: out, as: UTF8.self)
    }

    /// getBestAppending of ICU4C: a pattern for some fields; a field that no pattern has is added with the append items.
    private func bestAppending(_ request: Skeleton, fields: Int, usesCapitalJ: Bool, options: ICUSkeletonOptions) -> String {
        guard fields != 0, var found = bestRaw(request, include: fields) else { return "" }
        var result = adjusted(found.entry.pattern, request, specified: found.entry.skeletonWasSpecified ? found.entry.skeleton : nil,
                              usesCapitalJ: usesCapitalJ, fixFraction: false, options: options)
        var missing = found.missing
        var lastMissing = 0
        let secondAndFraction = 1 << secondField | 1 << fractionField
        while missing != 0 {
            if lastMissing == missing { break }
            if missing & secondAndFraction == 1 << fractionField && fields & secondAndFraction == secondAndFraction {
                result = adjusted(result, request, specified: found.entry.skeletonWasSpecified ? found.entry.skeleton : nil,
                                  usesCapitalJ: usesCapitalJ, fixFraction: true, options: options)
                missing &= ~(1 << fractionField)
                continue
            }
            let starting = missing
            guard let next = bestRaw(request, include: missing) else { break }
            found = next
            let part = adjusted(found.entry.pattern, request, specified: found.entry.skeletonWasSpecified ? found.entry.skeleton : nil,
                                usesCapitalJ: usesCapitalJ, fixFraction: false, options: options)
            let foundMask = starting & ~found.missing
            // getTopBitNumber: the highest field that was found.
            var top = 0
            if foundMask != 0 { top = min(Int.bitWidth - 1 - foundMask.leadingZeroBitCount, zoneField) }
            result = PatternGenerator.simpleFormat(appendFormats[top], [result, part, "'" + fieldNames[top] + "'"])
            // As in ICU4C: the mask of this turn is also "the last mask", so the loop ends after one field that it adds.
            missing = found.missing
            lastMissing = missing
        }
        return result
    }

    /// The simple formatter of ICU with any number of arguments: "{0} ({2}: {1})".
    static func simpleFormat(_ format: String, _ values: [String]) -> String {
        var out = ""
        let scalars = Array(format.unicodeScalars)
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
            } else if scalar == "{", index + 2 < scalars.count, scalars[index + 2] == "}", let digit = next, digit.value >= 48, digit.value <= 57,
                      Int(digit.value) - 48 < values.count {
                out += values[Int(digit.value) - 48]
                index += 3
            } else {
                out.unicodeScalars.append(scalar)
                index += 1
            }
        }
        return out
    }

    /// getBestPattern of ICU4C.
    package func bestPattern(_ skeletonText: String, options: ICUSkeletonOptions = []) -> String {
        let (text, usesCapitalJ) = mapped(skeletonText)
        let request = Skeleton(text)
        guard let found = bestRaw(request, include: -1) else { return "" }
        if found.missing == 0 && found.extra == 0 {
            return adjusted(found.entry.pattern, request, specified: found.entry.skeletonWasSpecified ? found.entry.skeleton : nil,
                            usesCapitalJ: usesCapitalJ, fixFraction: false, options: options)
        }
        let dateMask = (1 << dayPeriodField) - 1
        let timeMask = (1 << fieldCount) - 1 - dateMask
        let needed = request.mask
        let date = bestAppending(request, fields: needed & dateMask, usesCapitalJ: usesCapitalJ, options: options)
        let time = bestAppending(request, fields: needed & timeMask, usesCapitalJ: usesCapitalJ, options: options)
        if date.isEmpty { return time }
        if time.isEmpty { return date }
        // The pattern that joins them: by the length of the month, and by a day of the week.
        var style = 3
        if request.baseLength[monthField] == 4 {
            style = request.baseLength[weekdayField] > 0 ? 0 : 1
        } else if request.baseLength[monthField] == 3 {
            style = 2
        }
        return DatePattern.combine(glue: dateTimeFormats[style], date: date, time: time)
    }
}

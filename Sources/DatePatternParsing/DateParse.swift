// ICU4C's SimpleDateFormat::parse and subParse in strict mode (setLenient(false), which also turns off the 4 leniencies
// UDAT_PARSE_ALLOW_WHITESPACE, ALLOW_NUMERIC, PARTIAL_LITERAL_MATCH and MULTIPLE_PATTERNS_FOR_MATCH), on the formatter's
// pattern, names and calendar (overnight T22, decisions 219, 229). The fields that a text gives are matched to a day by
// the formatter's own calendar function: the day whose fields the formatter writes as these (a search over the days),
// so that a parser reads what its formatter writes in every calendar, and an impossible date is no day (strict).
//
// Offsets are UTF-16 code units, as ICU4C's parse position.

import CData
import Core
import DatePatterns
import NumberingSystems
import ParsingCore

/// What a text gave, as plain numbers (the copy rule); `unset` where the pattern has no such field.
package struct DateParseFields: Sendable {
    package static let unset = Int.min
    package var era = unset, year = unset, extendedYear = unset, relatedYear = unset
    /// The month as a number (M, MM, L, LL), or the item of its name; and whether it is a leap month.
    package var monthNumber = unset, monthName = unset, isLeapMonth = false
    package var day = unset, dayOfYear = unset, weekday = unset, localWeekday = unset, quarter = unset
    /// The hour of a 24-hour clock (H, k), or of a 12-hour clock (h, K: 0 to 11) with am or pm (a, b: 0 or 1).
    package var hourOfDay = unset, hour = unset, amPm = unset
    package var minute = unset, second = unset, millisecond = unset
    /// A day period of the locale (B: its item), whose middle gives the hour when there is none.
    package var dayPeriod = unset
    /// The offset from UTC that the text gave, in seconds.
    package var offset = unset
    /// A year of 2 digits read with a window: the year if it is the window's first year (ICU4C's ambiguousYear).
    package var ambiguousYear = false
}

/// The rules of a parser, made once from a formatter: a final class of lets.
package final class DateParseRules: Sendable {
    let items: [PatternItem]
    let names: CalendarNames
    let calendar: String
    let calendarFunction: icu4s_calendar_function
    /// The digits of the numbering system when they are not decimal digits of Unicode (hanidec), else empty.
    let digitStrings: [[UInt16]]
    let minus: [UInt16]
    /// Whether the parser can read the pattern: no letter that it does not read, no numbering by rules.
    package let isSupported: Bool
    /// The first year of the window of a year of 2 digits; nil: such a year is an error (decision 219).
    let twoDigitYearStart: Int?
    /// The largest month and day numbers of the calendar (ICU4C's getMaximum, for its range check).
    let maxMonth: Int, maxDay: Int, minYear: Int
    /// The era of a pattern with no era field (see init).
    let defaultEra: Int
    /// The era, year and extended year of 2026-01-01 (the day 20,454), and the calendar's mean year in days: the start of
    /// the search for a year.
    let reference: (era: Int, year: Int, extendedYear: Int)
    let yearLength: Double
    let isChinese: Bool
    /// The names, by letter and count: each a list of (item, text in UTF-16).
    let nameLists: [Int: [(item: Int, text: [UInt16])]]
    /// The leap month patterns of the locale ("闰{0}"), by set (41–47), as prefix and suffix.
    let leapPatterns: [Int: (prefix: [UInt16], suffix: [UInt16])]
    /// The rule of the day periods (B): for each hour its period ("a" + item), or nil.
    let dayPeriodRule: [UInt8]?

    package init(_ formatter: DatePatternFormatter, twoDigitYearStart: Int? = nil) {
        let state = formatter.state
        items = state.items
        names = state.names
        calendar = state.names.calendar
        calendarFunction = state.calendarFunction
        self.twoDigitYearStart = twoDigitYearStart
        let digits = state.digits
        if let strings = digits.digits, !(strings[0].unicodeScalars.count == 1 && ParseText.decimalDigit(strings[0].unicodeScalars.first!.value) == 0) {
            digitStrings = strings.map { Array($0.utf16) }
        } else {
            digitStrings = []
        }
        minus = Array(digits.minusSign.utf16)
        isChinese = calendar == "chinese" || calendar == "dangi"
        let readable = Set("GyuUrMLdDEecQqabBhHKkmsSAzZOXxVv".utf8)
        // Digits by place only: not numbers by rules, nor the systems that the formatter writes by code (roman, hebr,
        // hanidays, jpanyear).
        func byPlace(_ digits: Digits) -> Bool { digits.rules == nil && (digits.digits != nil || digits.system == "latn") }
        var supported = byPlace(digits) && state.fieldDigits.values.allSatisfy(byPlace)
        for case .field(let letter, _) in items where !readable.contains(letter) { supported = false }
        // Zone names are not read yet: only offsets (GMT, ISO); z, v and V give offsets only as GMT text.
        isSupported = supported
        let thirteen = ["hebrew", "coptic", "ethiopic", "ethiopic-amete-alem"].contains(calendar)
        maxMonth = thirteen ? 13 : 12
        // ICU4C's getMaximum(DAY_OF_MONTH): 30 in these, 31 in the others (also Islamic: 31, a workaround in its table).
        maxDay = ["hebrew", "chinese", "dangi", "coptic", "ethiopic", "ethiopic-amete-alem"].contains(calendar) ? 30 : 31
        // ICU4C's getMinimum(YEAR): -5,000,000 in these, 1 in the others.
        minYear = ["hebrew", "persian", "indian"].contains(calendar) ? -5_000_000 : 1
        // The era of a pattern with no era: as ICU4C's Calendar fills it, the current era (Japanese: of 2026-01-01, as
        // no clock is read; the others have one era from long ago), but the first cycle in the Chinese calendars
        // (ChineseCalendar::handleGetExtendedYear: internalGet(UCAL_ERA, 1)).
        var fields = icu4s_date_fields()
        state.calendarFunction(1_767_225_600, 0, &fields)    // 2026-01-01
        defaultEra = isChinese ? 1 : Int(fields.era)
        reference = (era: Int(fields.era), year: Int(fields.year), extendedYear: Int(fields.extendedYear))
        yearLength = calendar.hasPrefix("islamic") ? 354.367 : 365.2425
        dayPeriodRule = state.dayPeriodRule
        // The names that the pattern's fields read.
        var lists: [Int: [(item: Int, text: [UInt16])]] = [:]
        func list(_ type: Int, _ context: NameContext, _ width: NameWidth) -> [(item: Int, text: [UInt16])] {
            state.names.names(type: type, context, width).map { ($0.item, Array($0.name.utf16)) }
        }
        var leap: [Int: (prefix: [UInt16], suffix: [UInt16])] = [:]
        for case .field(let letter, let count) in items {
            let key = DateParseRules.key(letter, count)
            switch letter {
            case UInt8(ascii: "G"): lists[key] = list(3, .format, count == 5 ? .narrow : count == 4 ? .wide : .abbreviated)
            case UInt8(ascii: "M"), UInt8(ascii: "L"):
                guard count == 3 || count == 4 else { break }
                let standalone = letter == UInt8(ascii: "L")
                lists[key] = list(0, standalone ? .standalone : .format, count == 4 ? .wide : .abbreviated)
                let set = (standalone ? 44 : 41) + (count == 3 ? 1 : 0)
                if let pattern = state.names.name(state.names.calendarCode << 8 | set, 0), let sides = DateParseRules.split(pattern) {
                    leap[set] = sides
                }
            case UInt8(ascii: "E"):
                lists[key] = list(1, .format, count == 4 ? .wide : count == 5 ? .narrow : count == 6 ? .short : .abbreviated)
            case UInt8(ascii: "e"), UInt8(ascii: "c"):
                guard count >= 3 else { break }
                lists[key] = list(1, letter == UInt8(ascii: "e") ? .format : .standalone,
                                  count == 4 ? .wide : count == 5 ? .narrow : count == 6 ? .short : .abbreviated)
            case UInt8(ascii: "Q"), UInt8(ascii: "q"):
                guard count >= 3 && count <= 5 else { break }
                lists[key] = list(2, letter == UInt8(ascii: "Q") ? .format : .standalone, count == 4 ? .wide : count == 5 ? .narrow : .abbreviated)
            case UInt8(ascii: "a"), UInt8(ascii: "b"), UInt8(ascii: "B"):
                let width: NameWidth = count == 4 ? .wide : count >= 5 ? .narrow : .abbreviated
                lists[key] = list(4, .format, width)
            case UInt8(ascii: "U"):
                let group = state.names.calendarCode << 8 | 40
                var years: [(item: Int, text: [UInt16])] = []
                for item in 0..<60 { if let name = state.names.name(group, item) { years.append((item, Array(name.utf16))) } }
                lists[key] = years
            default: break
            }
        }
        nameLists = lists
        leapPatterns = leap
    }

    static func key(_ letter: UInt8, _ count: Int) -> Int { Int(letter) << 8 | min(count, 255) }

    /// A pattern with "{0}" as the text before and after it; nil without "{0}".
    static func split(_ pattern: String) -> (prefix: [UInt16], suffix: [UInt16])? {
        let units = Array(pattern.utf16)
        guard units.count >= 3 else { return nil }
        for at in 0...(units.count - 3) where units[at] == 0x7B && units[at + 1] == 0x30 && units[at + 2] == 0x7D {
            return (Array(units[..<at]), Array(units[(at + 3)...]))
        }
        return nil
    }
}

/// A parse of one text (ICU4C's parse with its ParsePosition), as plain numbers but the text.
struct DateParse {
    let text: [UInt16]
    let rules: DateParseRules
    var fields = DateParseFields()

    init(_ text: [UInt16], _ rules: DateParseRules) { (self.text, self.rules) = (text, rules) }

    // MARK: - The text

    func codePoint(_ at: Int) -> UInt32 {
        guard at < text.count else { return 0 }
        let lead = text[at]
        if UTF16.isLeadSurrogate(lead), at + 1 < text.count, UTF16.isTrailSurrogate(text[at + 1]) {
            return 0x10000 + ((UInt32(lead) - 0xD800) << 10) + (UInt32(text[at + 1]) - 0xDC00)
        }
        return UInt32(lead)
    }

    /// u_isUWhiteSpace or PatternProps::isWhiteSpace.
    static func isWhiteSpace(_ c: UInt32) -> Bool {
        switch c {
        case 0x09...0x0D, 0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x200E, 0x200F, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000: return true
        default: return false
        }
    }

    /// PatternProps::isWhiteSpace.
    static func isPatternWhiteSpace(_ c: UInt32) -> Bool {
        switch c { case 0x09...0x0D, 0x20, 0x85, 0x200E, 0x200F, 0x2028, 0x2029: return true; default: return false }
    }

    /// matchStringWithOptionalDot: the length in the text of a case-insensitive prefix match of `data` (or of `data`
    /// without its last ".").
    func matchLength(_ at: Int, _ data: [UInt16]) -> Int {
        guard !data.isEmpty else { return 0 }
        var t = at, d = 0
        while t < text.count && d < data.count {
            let a = codePoint(t), b = DateParse.codePointOf(data, d)
            guard ParseText.equalFolded(a, b) else { break }
            t += a > 0xFFFF ? 2 : 1
            d += b > 0xFFFF ? 2 : 1
        }
        if d == data.count || (data.last == 0x2E && d == data.count - 1) { return t - at }
        return 0
    }

    static func codePointOf(_ units: [UInt16], _ at: Int) -> UInt32 {
        let lead = units[at]
        if UTF16.isLeadSurrogate(lead), at + 1 < units.count, UTF16.isTrailSurrogate(units[at + 1]) {
            return 0x10000 + ((UInt32(lead) - 0xD800) << 10) + (UInt32(units[at + 1]) - 0xDC00)
        }
        return UInt32(lead)
    }

    /// matchString: the longest name (and, for months, its leap form); the item and the end, or nil.
    func matchName(_ at: Int, _ list: [(item: Int, text: [UInt16])],
                   leap: (prefix: [UInt16], suffix: [UInt16])? = nil) -> (item: Int, end: Int, leap: Bool)? {
        var best = 0, bestItem = -1, bestLeap = false
        for entry in list {
            let length = matchLength(at, entry.text)
            if length > best { (best, bestItem, bestLeap) = (length, entry.item, false) }
            if let leap {
                let length = matchLength(at, leap.prefix + entry.text + leap.suffix)
                if length > best { (best, bestItem, bestLeap) = (length, entry.item, true) }
            }
        }
        return bestItem >= 0 ? (bestItem, at + best, bestLeap) : nil
    }

    // MARK: - Numbers

    /// A decimal digit at `at`: its value and length.
    func digit(_ at: Int) -> (value: Int, length: Int)? {
        guard at < text.count else { return nil }
        let c = codePoint(at)
        let value = ParseText.decimalDigit(c)
        if value >= 0 { return (value, c > 0xFFFF ? 2 : 1) }
        for (value, string) in rules.digitStrings.enumerated() where !string.isEmpty && at + string.count <= text.count {
            if Array(text[at..<at + string.count]) == string { return (value, string.count) }
        }
        return nil
    }

    /// parseInt with the field's number format (integers, no grouping, strict): an optional minus sign where it is
    /// allowed, then digits; up to `limit` (the text's end, or the field's width when fields abut). The value and the
    /// end, or nil.
    func number(_ at: Int, limit: Int, allowNegative: Bool) -> (value: Int, end: Int)? {
        var t = at, negative = false
        if allowNegative && t < limit {
            if !rules.minus.isEmpty && t + rules.minus.count <= limit && Array(text[t..<t + rules.minus.count]) == rules.minus {
                (t, negative) = (t + rules.minus.count, true)
            } else if text[t] == 0x2D {
                (t, negative) = (t + 1, true)
            }
        }
        var value = 0, any = false
        while t < limit, let (d, length) = digit(t), t + length <= limit {
            if value < Int(Int32.max) { value = value * 10 + d }
            t += length
            any = true
        }
        guard any else { return nil }
        return (negative ? -value : value, t)
    }

    /// The number of decimal digits between two offsets (countDigits).
    func countDigits(_ from: Int, _ to: Int) -> Int {
        var count = 0, t = from
        while t < to {
            let c = codePoint(t)
            if ParseText.decimalDigit(c) >= 0 { count += 1 }
            t += c > 0xFFFF ? 2 : 1
        }
        return count
    }

    // MARK: - The parse

    static func isNumeric(_ letter: UInt8, _ count: Int) -> Bool {
        switch letter {
        case UInt8(ascii: "y"), UInt8(ascii: "d"), UInt8(ascii: "k"), UInt8(ascii: "H"), UInt8(ascii: "m"), UInt8(ascii: "s"),
             UInt8(ascii: "S"), UInt8(ascii: "D"), UInt8(ascii: "F"), UInt8(ascii: "w"), UInt8(ascii: "W"), UInt8(ascii: "h"),
             UInt8(ascii: "K"), UInt8(ascii: "Y"), UInt8(ascii: "u"), UInt8(ascii: "g"), UInt8(ascii: "A"), UInt8(ascii: "r"):
            return true
        case UInt8(ascii: "M"), UInt8(ascii: "e"), UInt8(ascii: "c"), UInt8(ascii: "L"), UInt8(ascii: "Q"), UInt8(ascii: "q"):
            return count < 3
        default: return false
        }
    }

    /// SimpleDateFormat::parse: the fields of the pattern in turn, the literals as they are (a run of white space in
    /// the pattern needs at least one in the text), and runs of numeric fields with no text between them read with
    /// fixed widths, the first one less wide at each try. The end (the parse position), or the error index as a
    /// negative number less 1.
    mutating func parse(from start: Int = 0) -> Int {
        var pos = start
        let items = rules.items
        var index = 0
        var abutStart = -1, abutPos = 0, abutPass = 0
        // After a missing field (an era), ICU4C skips the white space that follows it in the pattern.
        var skipWhiteSpace = false
        while index < items.count {
            switch items[index] {
            case .literal(let literal):
                abutStart = -1
                var units = Array(literal.utf16)
                if skipWhiteSpace {
                    while let first = units.first, DateParse.isPatternWhiteSpace(UInt32(first)) { units.removeFirst() }
                    skipWhiteSpace = false
                }
                guard let end = matchLiteral(units, pos) else { return -pos - 1 }
                pos = end
                index += 1
            case .field(let letter, var count):
                skipWhiteSpace = false
                let numeric = DateParse.isNumeric(letter, count)
                if numeric {
                    if abutStart < 0, index + 1 < items.count, case .field(let next, let nextCount) = items[index + 1],
                       DateParse.isNumeric(next, nextCount) {
                        (abutStart, abutPos, abutPass) = (index, pos, 0)
                    }
                } else {
                    abutStart = -1
                }
                if abutStart >= 0 {
                    if index == abutStart {
                        count -= abutPass
                        abutPass += 1
                        if count == 0 { return -pos - 1 }
                    }
                    var at = pos
                    let result = subParse(&at, letter, count, obeyCount: true, allowNegative: false)
                    if result < 0 {
                        index = abutStart
                        pos = abutPos
                        continue
                    }
                    pos = result
                } else if letter != UInt8(ascii: "l") {
                    // ICU4C's subParse moves the position past the white space before a field, also when it fails.
                    var at = pos
                    let result = subParse(&at, letter, count, obeyCount: false, allowNegative: true)
                    if result == -at - 1 {
                        skipWhiteSpace = true
                        pos = at
                    } else if result <= 0 {
                        return -at - 1
                    } else {
                        pos = result
                    }
                }
                index += 1
            }
        }
        return pos
    }

    /// matchLiterals (strict): white space in the pattern needs at least one white space in the text and takes all;
    /// every other character must be the same. The end, or nil.
    func matchLiteral(_ literal: [UInt16], _ start: Int) -> Int? {
        var p = 0, t = start
        while p < literal.count && t < text.count {
            var needWhiteSpace = false
            while p < literal.count && DateParse.isPatternWhiteSpace(UInt32(literal[p])) {
                needWhiteSpace = true
                p += 1
            }
            if needWhiteSpace {
                let tStart = t
                while t < text.count && DateParse.isWhiteSpace(UInt32(text[t])) { t += 1 }
                if t == tStart { return nil }
                if p >= literal.count { break }
            }
            if t >= text.count || literal[p] != text[t] { return nil }
            p += 1
            t += 1
        }
        // A literal that the text ends before: ICU4C's loop stops at the end of the text, and the parse goes on there
        // (the next field fails at the end).
        return t
    }

    /// subParse: one field at `start`, which moves past the white space before it (ICU4C's reference). The end; -start
    /// for an error at the start; -start-1 for a field that may be missing (an era).
    mutating func subParse(_ start: inout Int, _ letter: UInt8, _ count: Int, obeyCount: Bool, allowNegative: Bool) -> Int {
        while true {
            guard start < text.count else { return -start }
            let c = codePoint(start)
            if !DateParse.isWhiteSpace(c) { break }
            start += c > 0xFFFF ? 2 : 1
        }
        let limit = obeyCount ? start + count : text.count
        if obeyCount && limit > text.count { return -start }
        let key = DateParseRules.key(letter, count)
        let numericFirst: Bool
        switch letter {
        case UInt8(ascii: "k"), UInt8(ascii: "H"), UInt8(ascii: "h"), UInt8(ascii: "K"), UInt8(ascii: "y"), UInt8(ascii: "Y"),
             UInt8(ascii: "U"), UInt8(ascii: "S"):
            numericFirst = true
        case UInt8(ascii: "e"), UInt8(ascii: "c"), UInt8(ascii: "M"), UInt8(ascii: "L"), UInt8(ascii: "Q"), UInt8(ascii: "q"):
            numericFirst = count <= 2
        case UInt8(ascii: "G"): numericFirst = rules.isChinese
        default: numericFirst = false
        }
        var value = 0, gotNumber = false, end = start
        if numericFirst {
            var parsedLeap = false
            if (letter == UInt8(ascii: "M") || letter == UInt8(ascii: "L")), let leap = rules.leapPatterns[47] ?? numericLeap() {
                // A leap month as a number: the locale's pattern around the number ("闰{0}").
                if matchLength(start, leap.prefix) == leap.prefix.count || leap.prefix.isEmpty,
                   let (number, numberEnd) = number(start + leap.prefix.count, limit: limit, allowNegative: false),
                   leap.suffix.isEmpty || matchLength(numberEnd, leap.suffix) > 0, !(leap.prefix.isEmpty && leap.suffix.isEmpty) {
                    (value, end, gotNumber, parsedLeap) = (number, numberEnd + (leap.suffix.isEmpty ? 0 : matchLength(numberEnd, leap.suffix)), true, true)
                    fields.isLeapMonth = true
                }
            }
            if !parsedLeap, let (number, numberEnd) = number(start, limit: limit, allowNegative: allowNegative) {
                (value, end, gotNumber) = (number, numberEnd, true)
                if letter == UInt8(ascii: "M") || letter == UInt8(ascii: "L") { fields.isLeapMonth = false }
            }
            if gotNumber, let bias = DateParse.bias(letter, count), !rangeOK(letter, value, bias) { return -start }
        }
        switch letter {
        case UInt8(ascii: "k"), UInt8(ascii: "H"), UInt8(ascii: "h"), UInt8(ascii: "K"):
            if value < 0 || value > 24 { return -start }
            if !gotNumber { return -start }
        case UInt8(ascii: "y"), UInt8(ascii: "Y"), UInt8(ascii: "S"):
            if !gotNumber { return -start }
        default: break
        }
        switch letter {
        case UInt8(ascii: "G"):
            if rules.isChinese {
                guard gotNumber else { return -start }
                fields.era = value
                return end
            }
            guard let list = rules.nameLists[key], let found = matchName(start, list) else { return -start - 1 }
            fields.era = found.item
            return found.end
        case UInt8(ascii: "y"):
            // Exactly 2 code points read, both digits (ICU4C: moveIndex32(start, 2) == the end, u_isdigit of both).
            let twoCodePoints = codePointCount(start, end) == 2 && countDigits(start, end) == 2
            if gotNumber, twoCodePoints, !rules.isChinese, count < 3, rules.calendar != "japanese" {
                // A year of 2 digits: in the window the caller gives (decision 219), else an error. As ICU4C: not in the
                // Chinese calendars, nor in the Japanese one (its haveDefaultCentury is false: era years are small).
                guard let first = rules.twoDigitYearStart else { return -start }
                let ambiguous = first % 100
                fields.ambiguousYear = value == ambiguous
                value += (first / 100) * 100 + (value < ambiguous ? 100 : 0)
            }
            fields.year = value
            return end
        case UInt8(ascii: "U"):
            if let list = rules.nameLists[key], let found = matchName(start, list) {
                fields.year = found.item + 1
                return found.end
            }
            return -start
        case UInt8(ascii: "M"), UInt8(ascii: "L"):
            if gotNumber {
                fields.monthNumber = value
                return end
            }
            guard let list = rules.nameLists[key] else { return -start }
            let set = (letter == UInt8(ascii: "L") ? 44 : 41) + (count == 3 ? 1 : 0)
            guard let found = matchName(start, list, leap: rules.leapPatterns[set]) else { return -start }
            fields.monthName = found.item
            fields.isLeapMonth = found.leap
            return found.end
        case UInt8(ascii: "k"):
            fields.hourOfDay = value == 24 ? 0 : value
            return end
        case UInt8(ascii: "H"):
            fields.hourOfDay = value
            return end
        case UInt8(ascii: "S"):
            var digits = countDigits(start, end)
            var millis = value
            if digits < 3 {
                while digits < 3 { millis *= 10; digits += 1 }
            } else {
                while digits > 3 { millis /= 10; digits -= 1 }
            }
            fields.millisecond = millis
            return end
        case UInt8(ascii: "e"):
            if gotNumber { fields.localWeekday = value; return end }
            fallthrough
        case UInt8(ascii: "E"):
            guard let list = rules.nameLists[key], let found = matchName(start, list) else { return -start }
            fields.weekday = found.item
            return found.end
        case UInt8(ascii: "c"):
            if gotNumber { fields.localWeekday = value; return end }
            guard let list = rules.nameLists[key], let found = matchName(start, list) else { return -start }
            fields.weekday = found.item
            return found.end
        case UInt8(ascii: "a"):
            guard let list = rules.nameLists[key] else { return -start }
            let ampm = list.filter { $0.item <= 1 }
            guard let found = matchName(start, ampm) else { return -start }
            fields.amPm = found.item
            return found.end
        case UInt8(ascii: "h"):
            fields.hour = value == 12 ? 0 : value
            return end
        case UInt8(ascii: "K"):
            fields.hour = value
            return end
        case UInt8(ascii: "Q"), UInt8(ascii: "q"):
            if gotNumber { fields.quarter = value; return end }
            guard let list = rules.nameLists[key], let found = matchName(start, list) else { return -start }
            fields.quarter = found.item + 1
            return found.end
        case UInt8(ascii: "b"):
            // am or pm first, then noon and midnight (ICU4C reads the abbreviated and narrow names of these).
            if let list = rules.nameLists[key], let found = matchName(start, list.filter { $0.item <= 1 }) {
                fields.amPm = found.item
                return found.end
            }
            guard count == 3 || count == 5, let list = rules.nameLists[key],
                  let found = matchName(start, list.filter { $0.item == 2 || $0.item == 3 }) else { return -start }
            fields.dayPeriod = found.item
            return found.end
        case UInt8(ascii: "B"):
            guard let list = rules.nameLists[key], let found = matchName(start, list.filter { $0.item >= 2 }) else { return -start }
            fields.dayPeriod = found.item
            return found.end
        case UInt8(ascii: "z"), UInt8(ascii: "Z"), UInt8(ascii: "O"), UInt8(ascii: "X"), UInt8(ascii: "x"), UInt8(ascii: "v"), UInt8(ascii: "V"):
            guard let (offset, offsetEnd) = parseOffset(start, letter, count) else { return -start }
            fields.offset = offset
            return offsetEnd
        case UInt8(ascii: "d") where count >= 3:
            // A day as a name or an ordinal ("1st"): not read yet (only the locales that have such names).
            break
        default:
            break
        }
        // The other numeric fields: d, D, m, s, u, r, A.
        guard let (number, numberEnd) = number(start, limit: limit, allowNegative: allowNegative) else { return -start }
        if obeyCount && numberEnd < start + count { return -start }
        if let bias = DateParse.bias(letter, count), !rangeOK(letter, number, bias) { return -start }
        switch letter {
        case UInt8(ascii: "d"): fields.day = number
        case UInt8(ascii: "D"): fields.dayOfYear = number
        case UInt8(ascii: "m"): fields.minute = number
        case UInt8(ascii: "s"): fields.second = number
        case UInt8(ascii: "u"): fields.extendedYear = number
        case UInt8(ascii: "r"): fields.relatedYear = number
        case UInt8(ascii: "A"):
            fields.hourOfDay = number / 3_600_000
            fields.minute = number / 60_000 % 60
            fields.second = number / 1000 % 60
            fields.millisecond = number % 1000
        default: return -start
        }
        return numberEnd
    }

    /// The number of code points between two offsets.
    func codePointCount(_ from: Int, _ to: Int) -> Int {
        var count = 0, t = from
        while t < to { t += codePoint(t) > 0xFFFF ? 2 : 1; count += 1 }
        return count
    }

    /// The numeric leap month pattern (set 47), as prefix and suffix.
    func numericLeap() -> (prefix: [UInt16], suffix: [UInt16])? {
        guard let pattern = rules.names.name(rules.names.calendarCode << 8 | 47, 0) else { return nil }
        return DateParseRules.split(pattern)
    }

    /// gFieldRangeBias of ICU4C: the fields whose number is checked against the calendar's range.
    static func bias(_ letter: UInt8, _ count: Int) -> Int? {
        switch letter {
        case UInt8(ascii: "M"), UInt8(ascii: "L"): return 1
        case UInt8(ascii: "d"), UInt8(ascii: "m"), UInt8(ascii: "s"), UInt8(ascii: "c"): return 0
        default: return nil
        }
    }

    /// The range check (strict): month 1 to the calendar's largest, day 1 to its largest, minute and second 0 to 59,
    /// c 1 to 7.
    func rangeOK(_ letter: UInt8, _ value: Int, _ bias: Int) -> Bool {
        switch letter {
        case UInt8(ascii: "M"), UInt8(ascii: "L"): return value >= 1 && value <= rules.maxMonth
        case UInt8(ascii: "d"): return value >= 1 && value <= rules.maxDay
        case UInt8(ascii: "m"), UInt8(ascii: "s"): return value >= 0 && value <= 59
        case UInt8(ascii: "c"): return value >= 1 && value <= 7
        default: return true
        }
    }

    // MARK: - Offsets

    /// An offset from UTC: the GMT forms of root ("GMT", "GMT+1", "GMT+01:00", "UTC", "UT"), and for Z, X and x the
    /// ISO forms ("Z", "+01", "+0100", "+01:00", "+010000", "+01:00:00"). The offset in seconds and the end.
    func parseOffset(_ start: Int, _ letter: UInt8, _ count: Int) -> (Int, Int)? {
        let iso = letter == UInt8(ascii: "X") || letter == UInt8(ascii: "x") || (letter == UInt8(ascii: "Z") && count != 4)
        if iso {
            if letter != UInt8(ascii: "x"), start < text.count, text[start] == 0x5A { return (0, start + 1) }    // Z
            if let found = isoOffset(start, colon: letter == UInt8(ascii: "Z") && count == 5 || count == 3 || count == 5) { return found }
            if letter == UInt8(ascii: "Z") { return gmtOffset(start) }
            return nil
        }
        return gmtOffset(start)
    }

    /// ±HH, ±HHmm, ±HH:mm, ±HHmmss, ±HH:mm:ss.
    func isoOffset(_ start: Int, colon: Bool) -> (Int, Int)? {
        guard start < text.count, text[start] == 0x2B || text[start] == 0x2D else { return nil }
        let sign = text[start] == 0x2D ? -1 : 1
        func two(_ at: Int) -> Int? {
            guard at + 1 < text.count, let a = asciiDigit(text[at]), let b = asciiDigit(text[at + 1]) else { return nil }
            return a * 10 + b
        }
        guard let hours = two(start + 1), hours <= 23 else { return nil }
        var t = start + 3, minutes = 0, seconds = 0
        let separated = t < text.count && text[t] == 0x3A
        if separated { t += 1 }
        if let m = two(t), m <= 59 {
            minutes = m
            t += 2
            if separated ? (t < text.count && text[t] == 0x3A) : true {
                let s0 = separated ? t + 1 : t
                if let s = two(s0), s <= 59 { (seconds, t) = (s, s0 + 2) }
            }
        } else if separated {
            return nil
        }
        _ = colon
        return (sign * (hours * 3600 + minutes * 60 + seconds), t)
    }

    func asciiDigit(_ unit: UInt16) -> Int? { unit >= 0x30 && unit <= 0x39 ? Int(unit - 0x30) : nil }

    /// The localized GMT format of root: "GMT" (or "UTC", "UT"), then nothing or a sign with hours and optional minutes
    /// and seconds ("+1", "+01:00", "+01:00:00").
    func gmtOffset(_ start: Int) -> (Int, Int)? {
        var t = start
        for zero in ["GMT", "UTC", "UT"] {
            let units = Array(zero.utf16)
            if matchLength(t, units) == units.count { t += units.count; break }
        }
        guard t > start else { return nil }
        guard t < text.count, text[t] == 0x2B || text[t] == 0x2D else { return (0, t) }
        let sign = text[t] == 0x2D ? -1 : 1
        t += 1
        guard let h1 = t < text.count ? asciiDigit(text[t]) : nil else { return (0, t - 1) }
        var hours = h1
        t += 1
        if t < text.count, let h2 = asciiDigit(text[t]) { hours = hours * 10 + h2; t += 1 }
        guard hours <= 23 else { return nil }
        var minutes = 0, seconds = 0
        if t + 2 < text.count, text[t] == 0x3A, let m1 = asciiDigit(text[t + 1]), let m2 = asciiDigit(text[t + 2]) {
            minutes = m1 * 10 + m2
            t += 3
            if t + 2 < text.count, text[t] == 0x3A, let s1 = asciiDigit(text[t + 1]), let s2 = asciiDigit(text[t + 2]) {
                seconds = s1 * 10 + s2
                t += 3
            }
        }
        guard minutes <= 59, seconds <= 59 else { return nil }
        return (sign * (hours * 3600 + minutes * 60 + seconds), t)
    }
}

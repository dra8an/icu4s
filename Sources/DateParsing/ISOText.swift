// The machine forms of dates and times: ISO 8601 as RFC 9557 extends it ("2025-01-05T10:07:03+01:00[Europe/Berlin]
// [u-ca=hebrew]"), Temporal's grammar. A port of ICU4X's ixdtf (utils/ixdtf/src/parsers: datetime.rs, time.rs,
// timezone.rs, annotations.rs; version 2.4.0) and of how ICU4X makes its values of it (components/calendar/src/ixdtf.rs,
// components/time/src/ixdtf.rs). No locale data. Overnight T20 (decisions 218, 219, 227).

import CalendarCore
import CalendarSimple

/// What a text in the form gives, as plain numbers (the project's copy rule; internal, with no enums, so that an app
/// carries no metadata of it): the zone's name and the calendar as the ranges of their bytes in the text.
struct ISORecord {
    /// The kinds of `offset` and `zone`.
    static let none: UInt8 = 0, utc: UInt8 = 1, offset: UInt8 = 2, name: UInt8 = 3

    var hasDate = false
    var year: Int32 = 0
    var month: UInt8 = 0, day: UInt8 = 0
    var hasTime = false
    var hour: UInt8 = 0, minute: UInt8 = 0, second: UInt8 = 0
    /// The digits of the fraction of the second (any number), and the first 9 of them as nanoseconds.
    var fractionDigits = 0
    var nanosecond: UInt32 = 0
    /// The offset after the time: none, utc ("Z"), or offset ("+01:00", `offsetSeconds`, with its sign).
    var offset = ISORecord.none
    var offsetSeconds: Int32 = 0
    /// Whether the offset has seconds ("+01:00:00"): ICU4X's full-precision offset, which is never the same as an
    /// annotation's offset (minutes only).
    var offsetHasSeconds = false
    /// The time zone annotation: none, offset ("[+01:00]", `zoneOffsetSeconds`), or name ("[Europe/Berlin]").
    var zone = ISORecord.none
    var zoneOffsetSeconds: Int32 = 0
    var zoneStart = 0, zoneEnd = 0
    /// The value of the first calendar annotation ("[u-ca=hebrew]"); an empty range: none.
    var calendarStart = 0, calendarEnd = 0
}

/// A text read in the form: a final class of lets (the project's copy rule).
@usableFromInline
package final class ISOText: Sendable {
    let record: ISORecord
    /// The calendar annotation's value ("hebrew"), or nil.
    package let calendar: String?
    /// The zone annotation's name ("Europe/Berlin"), or nil.
    @usableFromInline
    package let zoneName: String?

    /// Reads a date and time (`time: false`: the date first, the time optional) or a time (`time: true`: Temporal's
    /// time grammar, with an optional "T"); nil if the text is not in the form.
    @usableFromInline
    package init?(_ text: String, time: Bool) {
        var text = text
        let read: (ISORecord, String?, String?)? = text.withUTF8 { bytes in
            var reader = ISOReader(bytes: bytes)
            guard time ? reader.readTimeText() : reader.readDateTimeText() else { return nil }
            let record = reader.record
            func string(_ start: Int, _ end: Int) -> String? {
                end > start ? String(decoding: UnsafeBufferPointer(rebasing: bytes[start..<end]), as: UTF8.self) : nil
            }
            return (record, string(record.calendarStart, record.calendarEnd), string(record.zoneStart, record.zoneEnd))
        }
        guard let read else { return nil }
        (record, calendar, zoneName) = read
    }

    /// Whether the text has "Z" after its time.
    package var isUTC: Bool { record.offset == ISORecord.utc }
    /// The offset after the time in seconds ("+01:00": 3600), or nil.
    package var offsetSeconds: Int32? { record.offset == ISORecord.offset ? record.offsetSeconds : nil }

    /// Whether the calendar annotation, if any, names the calendar `identifier` (the data's name: "gregorian"). As ICU4X,
    /// the annotation must be the calendar's identifier of BCP 47 ("gregory"), exactly.
    package func names(calendar identifier: String) -> Bool {
        guard let calendar else { return true }
        switch identifier {
        case "gregorian": return calendar == "gregory"
        case "ethiopic-amete-alem": return calendar == "ethioaa"
        default: return calendar == identifier
        }
    }

    /// The date in a calendar (the text's date is ISO's); nil without a date, or if the text names another calendar.
    package func date<C: CalendarProtocol>(calendar: C) -> PlainDate<C>? {
        guard record.hasDate, names(calendar: C.calendarIdentifier) else { return nil }
        let day = GregorianArithmetic.fixedFromGregorian(year: record.year, month: record.month, day: record.day)
        return PlainDate.fromRataDie(day, calendar: calendar)
    }

    /// The time of day; nil without a time, or with more than 9 digits of the second's fraction (ICU4X's
    /// `ExcessivePrecision`). A leap second (60) is 59, as Temporal constrains it.
    package var time: PlainTime? {
        guard record.hasTime, record.fractionDigits <= 9 else { return nil }
        return try? PlainTime(hour: Int(record.hour), minute: Int(record.minute), second: Int(min(record.second, 59)),
                              nanosecond: Int(record.nanosecond))
    }
}

/// The reader: the bytes, where it is, and what it has read; plain numbers (the project's copy rule).
struct ISOReader {
    let bytes: UnsafeBufferPointer<UInt8>
    var at = 0
    var record = ISORecord()
    /// Whether the calendar annotation that was kept is critical ("[!u-ca=...]").
    var calendarCritical = false

    init(bytes: UnsafeBufferPointer<UInt8>) { self.bytes = bytes }

    // MARK: - The bytes

    var atEnd: Bool { at >= bytes.count }
    var peek: UInt8? { at < bytes.count ? bytes[at] : nil }

    /// The next byte if `test` holds for it (ICU4X's `next_if`).
    mutating func take(_ test: (UInt8) -> Bool) -> UInt8? {
        guard let byte = peek, test(byte) else { return nil }
        at += 1
        return byte
    }

    mutating func take(_ byte: UInt8) -> Bool { take { $0 == byte } != nil }

    /// The next byte as a digit, or nil (at the end, or not a digit).
    mutating func digit() -> Int? {
        guard let byte = peek, byte >= 0x30, byte <= 0x39 else { return nil }
        at += 1
        return Int(byte - 0x30)
    }

    /// `count` digits as a number, or nil.
    mutating func digits(_ count: Int) -> Int? {
        var value = 0
        for _ in 0..<count {
            guard let digit = digit() else { return nil }
            value = value * 10 + digit
        }
        return value
    }

    static func isDigit(_ byte: UInt8) -> Bool { byte >= 0x30 && byte <= 0x39 }
    static func isLetter(_ byte: UInt8) -> Bool { (byte | 0x20) >= 0x61 && (byte | 0x20) <= 0x7A }
    static func isSign(_ byte: UInt8) -> Bool { byte == 0x2B || byte == 0x2D }    // + -
    static func isKeyLeading(_ byte: UInt8) -> Bool { byte >= 0x61 && byte <= 0x7A || byte == 0x5F }    // a-z _
    static func isKey(_ byte: UInt8) -> Bool { isKeyLeading(byte) || isDigit(byte) || byte == 0x2D }
    static func isZoneLeading(_ byte: UInt8) -> Bool { isLetter(byte) || byte == 0x5F || byte == 0x2E }    // _ .
    static func isZone(_ byte: UInt8) -> Bool { isZoneLeading(byte) || isDigit(byte) || byte == 0x2D || byte == 0x2B }

    static let colon: UInt8 = 0x3A, hyphen: UInt8 = 0x2D, open: UInt8 = 0x5B, close: UInt8 = 0x5D
    static let equals: UInt8 = 0x3D, bang: UInt8 = 0x21, slash: UInt8 = 0x2F

    // MARK: - Texts

    /// A date, an optional time with its offset, the annotations, and the end (ICU4X's `parse`).
    mutating func readDateTimeText() -> Bool {
        guard readDate() else { return false }
        if take({ $0 == 0x54 || $0 == 0x74 || $0 == 0x20 }) != nil {    // T t space
            guard readTime(), readDateTimeOffset() else { return false }
        }
        return readAnnotations() && atEnd
    }

    /// A time with an optional "T", its offset, the annotations, and the end; a text that is also a month and day
    /// ("1214") or a year and month ("2021-12") is none (ICU4X's `parse_time`, Temporal's ambiguity rule).
    mutating func readTimeText() -> Bool {
        var start = self
        _ = take { $0 == 0x54 || $0 == 0x74 }
        guard readTime(), readDateTimeOffset(), readAnnotations(), atEnd else { return false }
        var other = start
        if other.readMonthDayStart() { return false }
        return !start.readYearMonthStart()
    }

    // MARK: - Dates

    mutating func readYear() -> Int32? {
        if let sign = take(ISOReader.isSign) {
            guard let value = digits(6), !(sign == ISOReader.hyphen && value == 0) else { return nil }
            return Int32(sign == ISOReader.hyphen ? -value : value)
        }
        return digits(4).map { Int32($0) }
    }

    mutating func readMonth() -> UInt8? {
        guard let month = digits(2), (1...12).contains(month) else { return nil }
        return UInt8(month)
    }

    mutating func readDate() -> Bool {
        guard let year = readYear() else { return false }
        let hyphenated = take(ISOReader.hyphen)
        guard let month = readMonth() else { return false }
        guard take(ISOReader.hyphen) == hyphenated, let day = digits(2),
              day >= 1, day <= Int(GregorianArithmetic.daysInMonth(year: year, month: month)) else { return false }
        (record.hasDate, record.year, record.month, record.day) = (true, year, month, UInt8(day))
        return true
    }

    /// A month and day at the start ("12-14", "--1214"), with a day that the month can have (ICU4X's
    /// `parse_month_day`, without its end).
    mutating func readMonthDayStart() -> Bool {
        if take(ISOReader.hyphen) { guard take(ISOReader.hyphen) else { return false } }
        guard let month = readMonth() else { return false }
        _ = take(ISOReader.hyphen)
        guard let day = digits(2) else { return false }
        let shortMonth = month == 2 || month == 4 || month == 6 || month == 9 || month == 11
        if shortMonth && day >= 31 || month == 2 && day == 30 { return false }
        return day <= 31
    }

    /// A year and month at the start ("2021-12", "202112"; ICU4X's `parse_year_month`, without its end).
    mutating func readYearMonthStart() -> Bool {
        guard readYear() != nil else { return false }
        _ = take(ISOReader.hyphen)
        return readMonth() != nil
    }

    // MARK: - Times

    /// Two digits of minutes or seconds: nil when they are not there and need not be (no separator before them);
    /// -1 when the text is wrong.
    mutating func minuteOrSecond(max: Int, separated: Bool) -> Int? {
        if !separated && (peek.map(ISOReader.isDigit) ?? false) == false { return nil }
        guard let value = digits(2), value <= max else { return -1 }
        return value
    }

    mutating func readTime() -> Bool {
        guard let hour = digits(2), hour <= 23 else { return false }
        record.hasTime = true
        record.hour = UInt8(hour)
        let separated = take(ISOReader.colon)
        guard let minute = minuteOrSecond(max: 59, separated: separated) else { return true }
        guard minute >= 0 else { return false }
        record.minute = UInt8(minute)
        let secondSeparated = take(ISOReader.colon)
        if !separated && secondSeparated { return false }
        if separated && !secondSeparated { return peek.map(ISOReader.isDigit) != true }
        guard let second = minuteOrSecond(max: 60, separated: secondSeparated) else { return true }
        guard second >= 0 else { return false }
        record.second = UInt8(second)
        var digits = 0, nanosecond: UInt32 = 0
        guard readFraction(into: &digits, &nanosecond) else { return false }
        (record.fractionDigits, record.nanosecond) = (digits, nanosecond)
        return true
    }

    /// An optional fraction: "." or "," and at least one digit.
    mutating func readFraction(into count: inout Int, _ nanosecond: inout UInt32) -> Bool {
        guard take({ $0 == 0x2E || $0 == 0x2C }) != nil else { return true }
        var value: UInt32 = 0
        while let digit = digit() {
            if count < 9 { value = value * 10 + UInt32(digit) }
            count += 1
        }
        guard count > 0 else { return false }
        for _ in min(count, 9)..<9 { value *= 10 }
        nanosecond = value
        return true
    }

    // MARK: - Offsets

    /// "Z", an offset, or none, after a time.
    mutating func readDateTimeOffset() -> Bool {
        if take({ $0 == 0x5A || $0 == 0x7A }) != nil {    // Z z
            record.offset = ISORecord.utc
            return true
        }
        guard let sign = peek, ISOReader.isSign(sign) else { return true }
        guard let (sign, seconds, separated) = readMinuteOffset() else { return false }
        record.offset = ISORecord.offset
        var total = seconds
        let secondSeparated = take(ISOReader.colon)
        if !separated && secondSeparated { return false }
        if separated && !secondSeparated {
            guard peek.map(ISOReader.isDigit) != true else { return false }
        } else if let second = minuteOrSecond(max: 59, separated: secondSeparated) {
            guard second >= 0 else { return false }
            total += Int32(second)
            record.offsetHasSeconds = true
            var digits = 0, nanosecond: UInt32 = 0
            guard readFraction(into: &digits, &nanosecond) else { return false }
        }
        record.offsetSeconds = sign * total
        return true
    }

    /// A sign, hours, and optional minutes: the sign (1 or -1), the seconds without it, and whether ":" separated the
    /// minutes (false when there are no minutes, as ICU4X).
    mutating func readMinuteOffset() -> (Int32, Int32, Bool)? {
        guard let signByte = take(ISOReader.isSign), let hour = digits(2), hour <= 23 else { return nil }
        let sign: Int32 = signByte == ISOReader.hyphen ? -1 : 1
        let separated = take(ISOReader.colon)
        guard let minute = minuteOrSecond(max: 59, separated: separated) else { return (sign, Int32(hour * 3600), false) }
        guard minute >= 0 else { return nil }
        return (sign, Int32(hour * 3600 + minute * 60), separated)
    }

    // MARK: - Annotations

    /// The time zone annotation, if the first bracket is one, then the key-value annotations.
    mutating func readAnnotations() -> Bool {
        guard readZoneAnnotation() else { return false }
        while peek == ISOReader.open {
            guard readKeyValue() else { return false }
        }
        return true
    }

    /// "[Europe/Berlin]", "[!+01:00]": a bracket that does not hold "key=" (ICU4X's `parse_ambiguous_tz_annotation`).
    mutating func readZoneAnnotation() -> Bool {
        guard peek == ISOReader.open else { return true }
        var look = at + 1
        if look < bytes.count && bytes[look] == ISOReader.bang { look += 1 }
        guard look < bytes.count else { return false }
        if ISOReader.isKeyLeading(bytes[look]) {
            while true {
                look += 1
                guard look < bytes.count else { return false }
                if bytes[look] == ISOReader.equals { return true }    // a key-value annotation
                if bytes[look] == ISOReader.close { break }
            }
        }
        at += 1
        _ = take(ISOReader.bang)
        if let sign = peek, ISOReader.isSign(sign) {
            guard let (sign, seconds, _) = readMinuteOffset() else { return false }
            if let next = peek, next == ISOReader.colon || ISOReader.isDigit(next) { return false }
            (record.zone, record.zoneOffsetSeconds) = (ISORecord.offset, sign * seconds)
        } else {
            let start = at
            guard take(ISOReader.isZoneLeading) != nil else { return false }
            while let byte = take({ $0 != ISOReader.close }) {
                if byte == ISOReader.slash {
                    guard take(ISOReader.isZone) != nil else { return false }
                } else if !ISOReader.isZone(byte) {
                    return false
                }
            }
            (record.zone, record.zoneStart, record.zoneEnd) = (ISORecord.name, start, at)
        }
        return take(ISOReader.close)
    }

    /// "[u-ca=hebrew]", "[!key=value-value]": the first calendar is kept; another calendar with a different value is an
    /// error when either is critical; any other key is an error when it is critical (ICU4X's `parse_annotations`).
    mutating func readKeyValue() -> Bool {
        at += 1
        let critical = take(ISOReader.bang)
        let keyStart = at
        guard take(ISOReader.isKeyLeading) != nil else { return false }
        while let byte = take({ $0 != ISOReader.equals }) {
            guard ISOReader.isKey(byte) else { return false }
        }
        let keyEnd = at
        guard take(ISOReader.equals) else { return false }
        let valueStart = at
        guard take({ ISOReader.isDigit($0) || ISOReader.isLetter($0) }) != nil else { return false }
        while let byte = take({ $0 != ISOReader.close }) {
            if byte == ISOReader.hyphen {
                guard take({ ISOReader.isDigit($0) || ISOReader.isLetter($0) }) != nil else { return false }
            } else if !(ISOReader.isDigit(byte) || ISOReader.isLetter(byte)) {
                return false
            }
        }
        let valueEnd = at
        guard take(ISOReader.close) else { return false }
        let isCalendar = keyEnd - keyStart == 4 && bytes[keyStart] == 0x75 && bytes[keyStart + 1] == 0x2D
            && bytes[keyStart + 2] == 0x63 && bytes[keyStart + 3] == 0x61    // u-ca
        if isCalendar {
            if record.calendarEnd == 0 {
                (record.calendarStart, record.calendarEnd, calendarCritical) = (valueStart, valueEnd, critical)
            } else if (critical || calendarCritical)
                        && !bytes[record.calendarStart..<record.calendarEnd].elementsEqual(bytes[valueStart..<valueEnd]) {
                return false
            }
            return true
        }
        return !critical
    }
}

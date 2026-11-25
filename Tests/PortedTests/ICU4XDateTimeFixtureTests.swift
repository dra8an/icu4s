// ICU4X's date-time test fixtures (components/datetime/tests/fixtures/tests/*.json, ICU4X at d39c574 of 2026-11-16):
// the cases with "semantic" options, ICU4X's field sets, on icu4s's DateTimeFormatter (decision 108). The cases are in
// Tests/Golden/icu4x-datetime-fixtures.tsv (Verification/icu4x_datetime_fixture_cases.py). The patterns of
// DateTimeFormatter come from ICU4C's pattern generator (the bar for the text is ICU4C), so where ICU4X's data or rules
// give another text, the case says so in `differences` with ICU4C's text.

import Testing
import Core
@testable import DateTimeFormats
import Dates
@testable import DatePatterns
import TestSupport

private struct FixtureCase: CustomStringConvertible {
    let file: String, number: String, locale: String, value: String
    let dateFields: String, length: String, precision: String, yearStyle: String, alignment: String, zoneStyle: String
    let expected: String
    var description: String { "\(file) #\(number) \(locale) \(value) [\(dateFields) \(length) \(precision) \(yearStyle) \(alignment) \(zoneStyle)]" }
}

private let fixtureCases: [FixtureCase] = golden("icu4x-datetime-fixtures.tsv").map { line in
    let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    return FixtureCase(file: f[0], number: f[1], locale: f[2], value: f[3], dateFields: f[4], length: f[5], precision: f[6], yearStyle: f[7],
                       alignment: f[8], zoneStyle: f[9], expected: f[10])
}

/// The calendar of the -u-ca- keyword, by the name of the data ("ethioaa" is "ethiopic-amete-alem").
private func calendarIdentifier(_ locale: String) -> String {
    let parts = locale.split(separator: "-").map(String.init)
    guard let at = parts.firstIndex(of: "ca"), at + 1 < parts.count else { return "gregorian" }
    var name = parts[at + 1]
    var next = at + 2
    // "islamic-civil", "islamic-tbla", "islamic-umalqura": the second part is a part of the name.
    while next < parts.count, parts[next].count > 2 { name += "-" + parts[next]; next += 1 }
    return name == "ethioaa" ? "ethiopic-amete-alem" : name == "gregory" ? "gregorian" : name
}

/// The text of a case on icu4s, or nil when the field set or the input is not one icu4s has.
private func text(_ c: FixtureCase) throws -> String? {
    let length: FieldSetLength = c.length == "short" ? .short : c.length == "long" ? .long : .medium
    let alignment: FieldSetAlignment = c.alignment == "column" ? .column : .auto
    let yearStyle: YearStyle = c.yearStyle == "full" ? .full : c.yearStyle == "withEra" ? .withEra : .auto
    let precision: TimePrecision? = switch c.precision {
    case "hour": .hour
    case "minute": .minute
    case "second": .second
    case "": nil
    default: c.precision.hasPrefix("subsecond") ? .subsecond(digits: Int(c.precision.dropFirst(9))!) : nil
    }
    let zone: ZoneStyle? = switch c.zoneStyle {
    case "GenericShort": .genericShort
    case "SpecificShort": .specificShort
    case "LocalizedOffsetShort": .localizedOffsetShort
    default: nil
    }
    // The value: "2020-01-21T08:25:07.000", at times with "+05:00".
    var value = Substring(c.value)
    var offset: Int?
    if let sign = value.lastIndex(where: { $0 == "+" || $0 == "-" }), value.distance(from: value.startIndex, to: sign) > 10 {
        let hours = Int(value[value.index(after: sign)...].prefix(2))!, minutes = Int(value.suffix(2))!
        offset = (hours * 3600 + minutes * 60) * (value[sign] == "-" ? -1 : 1)
        value = value[..<sign]
    }
    let numbers = value.split(whereSeparator: { "-T:".contains($0) }).map(String.init)
    let secondParts = numbers[5].split(separator: ".")
    let fraction = secondParts.count > 1 ? String(secondParts[1]) : ""
    let nanosecond = fraction.isEmpty ? 0 : Int(fraction.padding(toLength: 9, withPad: "0", startingAt: 0))!
    let date = try PlainDate(year: .extended(Int32(numbers[0])!), month: .new(UInt8(numbers[1])!), day: UInt8(numbers[2])!, calendar: Gregorian())
    let time = try PlainTime(hour: Int(numbers[3])!, minute: Int(numbers[4])!, second: Int(secondParts[0])!, nanosecond: nanosecond)
    let dateTime = PlainDateTime(date: date, time: time)
    let calendar = calendarIdentifier(c.locale)

    func plain<FS: FormatsPlainDateTime>(_ fieldSet: FS) -> String? {
        full.dateFormat.dateTimeFormatter(fieldSet, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: c.locale)?.format(dateTime)
    }
    func zoned<FS: FieldSet>(_ fieldSet: FS) -> String? {
        // ICU4X's value has an offset and no zone: a zone of that fixed offset ("Etc/GMT-5" is UTC+5).
        guard let offset, offset % 3600 == 0 else { return nil }
        let hours = offset / 3600
        let identifier = hours == 0 ? "Etc/GMT" : "Etc/GMT" + (hours > 0 ? "-" : "+") + String(abs(hours))
        let seconds = Double((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400 + Int64(time.secondOfDay) - Int64(offset))
        guard let rules = full.timeZones.zone(identifier: identifier) else { return nil }
        let instant = ZonedDateTime(secondsSince1970: seconds, zone: rules, calendar: Gregorian())
        return full.dateFormat.dateTimeFormatter(fieldSet, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: c.locale)?.format(instant)
    }

    let dateSet: DateFieldSet? = switch c.dateFields {
    case "D": .day(length, alignment: alignment)
    case "DE": .dayWeekday(length, alignment: alignment)
    case "E": .weekday(length)
    case "MD": .monthDay(length, alignment: alignment)
    case "MDE": .monthDayWeekday(length, alignment: alignment)
    case "YMD": .yearMonthDay(length, alignment: alignment, yearStyle: yearStyle)
    case "YMDE": .yearMonthDayWeekday(length, alignment: alignment, yearStyle: yearStyle)
    default: nil
    }
    let periodSet: CalendarPeriodFieldSet? = switch c.dateFields {
    case "Y": .year(length, alignment: alignment, yearStyle: yearStyle)
    case "YM": .yearMonth(length, alignment: alignment, yearStyle: yearStyle)
    case "M": .month(length, alignment: alignment)
    default: nil
    }
    if let dateSet {
        if let precision {
            let both = dateSet.withTime(precision)
            return zone.map { zoned(both.withZone($0)) } ?? plain(both)
        }
        return zone == nil ? plain(dateSet) : nil
    }
    if let periodSet { return precision == nil && zone == nil ? plain(periodSet) : nil }
    if c.dateFields.isEmpty, let precision {
        let timeSet = TimeFieldSet.time(precision, alignment: alignment)
        return zone.map { zoned(timeSet.withZone($0)) } ?? plain(timeSet)
    }
    return nil
}

/// Where ICU4X's text is not ICU4C's: the case and ICU4C 80's text (checked with ICU4C's pattern generator and
/// formatter, 2026-11-25), which is icu4s's.
private let differences: [String: String] = [
    // A weekday with a time: ICU4C's pattern for EHm is "EEE HH:mm", without ICU4X's comma.
    "components-exact-matches.json #20 en-u-hc-h23": "Tue 08:25",
    "components-exact-matches.json #21 en-u-hc-h23": "Tue 08:25:07",
    // The day in the Chinese calendar in Chinese: ICU4C's pattern "rU年MMMMdEEEE" has the day as a number; ICU4X writes
    // the day's name ("廿七").
    "components.json #0 zh-u-ca-chinese-hc-h23": "2019己亥年腊月27星期二 08:25:07",
    "components.json #1 zh-u-ca-chinese-hc-h23": "2023癸卯年二月19星期五 14:15:07",
    "components.json #2 zh-u-ca-chinese-hc-h23": "2023癸卯年闰二月2星期四 14:15:07",
    // Nine digits of the second: ICU4C (and icu4s) keep the milliseconds; ICU4X its nanoseconds (07.0123 is .012300000).
    "components.json #5 en-u-hc-h23": "14:15:07.012000000",
    // simple_test.rs: the pattern of a field set is ICU4C's pattern generator's for the skeleton of the date pattern of the
    // length; ICU4X takes the locale's own date pattern where the set is all of it. zh's long and medium date patterns are
    // numeric ("y年M月d日"): the skeleton yMd, whose best pattern is "y/M/d". hi's long one with the weekday: ICU4C's
    // "EEEE, d MMMM y", ICU4X's full date pattern "EEEE, d MMMM, y".
    "simple_test.rs EXPECTED_DATETIME #0 hi": "शुक्रवार, 22 दिसंबर 2023 को 9:22:53 pm बजे",
    "simple_test.rs EXPECTED_DATETIME #1 hi": "शुक्रवार, 22 दिसंबर 2023 को 9:22 pm बजे",
    "simple_test.rs EXPECTED_DATETIME #2 zh": "2023/12/22 21:22:53",
    "simple_test.rs EXPECTED_DATETIME #3 zh": "2023/12/22 21:22",
    "simple_test.rs EXPECTED_DATETIME #4 zh": "2023/12/22 21:22:53",
    "simple_test.rs EXPECTED_DATETIME #5 zh": "2023/12/22 21:22",
    "simple_test.rs EXPECTED_DATE #0 hi": "शुक्रवार, 22 दिसंबर 2023",
    "simple_test.rs EXPECTED_DATE #1 zh": "2023/12/22",
    "simple_test.rs EXPECTED_DATE #2 zh": "2023/12/22",
]

@Suite struct ICU4XDateTimeFixtureTests {
    @Test func fixtures() throws {
        var wrong: [String] = [], used = 0
        for c in fixtureCases {
            let made = try #require(try text(c), "\(c)")
            let key = "\(c.file) #\(c.number) \(c.locale)"
            let expected = differences[key] ?? c.expected
            if differences[key] != nil { used += 1 }
            if !made.unicodeScalars.elementsEqual(expected.unicodeScalars) { wrong.append("\(c): \(made) | expected \(expected)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(fixtureCases.count == 158 && used == differences.count)
    }
}

/// ICU4X's fixtures with "length" options: ICU4C's date and time styles, on DatePatternFormatter. The cases are in
/// Tests/Golden/icu4x-datetime-length-fixtures.tsv (the same script, --lengths); the time is taken as UTC.
@Suite struct ICU4XDateTimeLengthFixtureTests {
    @Test func lengths() throws {
        let styles: [String: DateStyle] = ["full": .full, "long": .long, "medium": .medium, "short": .short]
        var wrong: [String] = [], count = 0
        for line in golden("icu4x-datetime-length-fixtures.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let (locale, value, expected) = (f[2], f[3], f[6])
            let numbers = value.split(whereSeparator: { "-T:".contains($0) }).map(String.init)
            let date = try PlainDate(year: .extended(Int32(numbers[0])!), month: .new(UInt8(numbers[1])!), day: UInt8(numbers[2])!, calendar: Gregorian())
            let seconds = Double((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400) + Double(Int(numbers[3])! * 3600 + Int(numbers[4])! * 60)
                + Double(numbers[5].split(separator: ".")[0])!
            let formatter = try #require(full.dateFormat.formatter(date: styles[f[4]], time: styles[f[5]], calendarIdentifier: calendarIdentifier(locale),
                                                                    among: allCalendars, inLocaleIdentifier: locale))
            let made = formatter.format(secondsSince1970: seconds)
            if !made.unicodeScalars.elementsEqual(expected.unicodeScalars) { wrong.append("\(f[0]) #\(f[1]) \(locale): \(made) | ICU4X \(expected)") }
            count += 1
        }
        for line in wrong { print("DIFF " + line) }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 18)
    }
}

/// ICU4X's tests of single pattern fields (components/datetime/tests/patterns/tests: time_zones.json, dayperiods.json),
/// on DatePatternFormatter with a pattern. The cases are in Tests/Golden/icu4x-datetime-patterns.tsv
/// (Verification/icu4x_datetime_pattern_cases.py), each with ICU4C 80's text from the oracles, which is the bar: ICU4X
/// differs from it in about a third (its "midnight" for b, the UTC names of a zone without identifier, the generic
/// names of zones that keep standard time all year, ...). Not run: a case without an ICU4C text (an offset with no zone
/// identifier), and a case whose offset the zone does not have at that time (ICU4X gives a zone an offset of its
/// choosing; icu4s and ICU4C take it from the zone's rules).
@Suite struct ICU4XDateTimePatternTests {
    @Test func patterns() throws {
        var wrong: [String] = [], run = 0, notRun = 0, icu4xDiffers = 0
        for line in golden("icu4x-datetime-patterns.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let (locale, local, offsetText, zoneName, pattern, icu4x, icu4c) = (f[1], f[2], f[3], f[4], f[5], f[6], f[7])
            guard icu4c != "-" else { notRun += 1; continue }
            let numbers = local.split(whereSeparator: { "-T:".contains($0) }).map(String.init)
            let date = try PlainDate(year: .extended(Int32(numbers[0])!), month: .new(UInt8(numbers[1])!), day: UInt8(numbers[2])!, calendar: Gregorian())
            let localSeconds = Int((date.rataDie.dayNumber - RataDie.unixEpoch.dayNumber) * 86_400) + Int(numbers[3])! * 3600 + Int(numbers[4])! * 60
                + Int(numbers[5].split(separator: ".")[0])!
            let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            let made: String
            if !zoneName.isEmpty {
                // A zone that the data does not have ("EST6EDT", which ICU4C does not have either): the unknown zone, as ICU4C.
                let zone = try #require(full.timeZones.zone(identifier: zoneName) ?? full.timeZones.zone(identifier: "Etc/Unknown"), "\(zoneName)")
                let offset = offsetText.isEmpty ? { let o = zone.offset(atLocalSeconds: localSeconds); return o.standard + o.daylight }() : Int(offsetText)!
                let seconds = Double(localSeconds - offset)
                let rules = zone.offset(atSecondsSince1970: seconds)
                guard rules.standard + rules.daylight == offset else { notRun += 1; continue }
                made = formatter.format(secondsSince1970: seconds, in: zone)
            } else {
                made = formatter.format(secondsSince1970: Double(localSeconds))
            }
            run += 1
            if icu4x != icu4c { icu4xDiffers += 1 }
            if !made.unicodeScalars.elementsEqual(icu4c.unicodeScalars) { wrong.append("\(locale) \(local) [\(zoneName)] \(pattern): \(made) | ICU4C \(icu4c)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(8))")
        #expect(run + notRun == 327, "\(run) \(notRun)")
        print("ICU4X patterns: \(run) run, ICU4X differs from ICU4C in \(icu4xDiffers), \(notRun) not run")
    }
}

/// ICU4X's fixtures with "components" options (ICU4X's components bag, which is an ICU skeleton: era long "GGGG", week
/// of year "w", ...), on DatePatternFormatter with that skeleton: the 18 texts where ICU4X and ICU4C 80 agree (checked
/// 2026-11-25 with the oracles). Of the other 22 of the 40, 17 are where ICU4X matches the components its own way and
/// icu4s gives ICU4C's text (the week fields: "Yw" has no pattern in ICU4C's pattern generator; "js" is "8 AM (second:
/// 7)"; a weekday with the week-based year), and 5 have an offset with no zone (not run).
@Suite struct ICU4XDateTimeComponentsTests {
    @Test func components() throws {
        let cases: [(String, String, String, String, Double, String)] = [
            ("components-exact-matches.json #28", "en", "gregorian", "ms", 1578385507, "25:07"),
            ("components-partial-matches.json #0", "en", "gregorian", "m", 1041321907, "5"),
            ("components-partial-matches.json #2", "en", "gregorian", "GGGG", 1041321907, "Anno Domini"),
            ("components-partial-matches.json #2", "fr", "gregorian", "GGGG", 1041321907, "apr\u{E8}s J\u{E9}sus-Christ"),
            ("components-partial-matches.json #7", "en", "gregorian", "F", 1641716707, "2"),
            ("components-width-differences.json #8", "en", "gregorian", "yMMMMMd", 1578385507, "J 7, 2020"),
            ("components-width-differences.json #8", "en-u-ca-buddhist", "buddhist", "yMMMMMd", 1578385507, "J 7, 2563 BE"),
            ("components-width-differences.json #8", "fr", "gregorian", "yMMMMMd", 1578385507, "7 J 2020"),
            ("components-width-differences.json #8", "en-u-ca-coptic", "coptic", "yMMMMMd", 1578385507, "4 28, 1736 AM"),
            ("components-width-differences.json #8", "fr-u-ca-coptic", "coptic", "yMMMMMd", 1578385507, "28 4 1736 ap. D."),
            ("japanese.json #0", "en-u-ca-japanese", "japanese", "GGGGy", 1582157520, "2 Reiwa"),
            ("japanese.json #1", "en-u-ca-japanese", "japanese", "GGGGy", 1266624720, "22 Heisei"),
            ("japanese.json #2", "en-u-ca-japanese", "japanese", "GGGGy", -1352677680, "2 Sh\u{14D}wa"),
            ("japanese.json #3", "en-u-ca-japanese", "japanese", "GGGGy", -1826063280, "45 Meiji"),
            ("japanese.json #4", "en-u-ca-japanese", "japanese", "GGGGy", -1812152880, "1 Taish\u{14D}"),
            ("japanese.json #5", "en-u-ca-japanese", "japanese", "GGGGy", -2204668080, "33 Meiji"),
            ("japanese.json #6", "en-u-ca-japanese", "japanese", "GGGGy", -5360341680, "1800 Anno Domini"),
            ("japanese.json #7", "en-u-ca-japanese", "japanese", "GGGGy", -11671775280, "1600 Anno Domini"),
        ]
        #expect(cases.count == 18)
        for (name, locale, calendar, skeleton, seconds, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: seconds).unicodeScalars.elementsEqual(expected.unicodeScalars), "\(name) \(locale)")
        }
    }
}

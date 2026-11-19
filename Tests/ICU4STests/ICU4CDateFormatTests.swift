// The date format test of ICU4C: icu4c/source/test/intltest/dtfmttst.cpp.
// Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.
//
// The tests with a data table (the helpers `expect` and `expectFormat` of ICU4C) read their cases from
// Tests/Golden/dtfmttst-tables.tsv, which Verification/dtfmttst_tables.py takes from the C++ file.
// Only the half of a case that formats a date is there: the library does not parse.

import Foundation
import Testing
@testable import ICU4S
import ICU4SRelativeDateStyles
import ICU4STestSupport

/// What the tests of ICU4C set up before they run: the zone of the United States at the Pacific.
enum ICU4CSetup {
    static let zone = full.timeZones.zone(identifier: "America/Los_Angeles")!

    /// 1 January 1970 is the day 0. Before 15 October 1582 the date is in the Julian calendar, as in ICU4C.
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Int {
        if (year, month, day) >= (1582, 10, 15) { return GregorianCalendar.daysFromCivil(year, month, day) }
        let a = (14 - month) / 12, y = year + 4800 - a, m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + GregorianCalendar.floorDivide(y, 4).quotient - 32083 - 2_440_588
    }

    /// A time of the clock in a zone, as seconds from 1970 (`date(y, m, d, ...)` of ICU4C's tests; the month is from 1 here).
    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0, in zone: ICUTimeZone = zone) -> Double {
        let wall = self.day(year, month, day) * 86_400 + hour * 3600 + minute * 60 + second
        let offset = zone.offset(atLocalSeconds: wall)
        return Double(wall - offset.standard - offset.daylight)
    }

    /// A date in one of the patterns of the data tables: "yyyy MM dd", "yyyy MM dd HH:mm:ss.SSS", "yyyy MM dd HH:mm zzz".
    static func date(reference text: String) -> Double {
        var parts = text.split(whereSeparator: { " :.".contains($0) }).map(String.init)
        var offset: Int?
        if let last = parts.last, let known = ["PST": -8 * 3600, "PDT": -7 * 3600][last] {
            offset = known
            parts.removeLast()
        }
        let numbers = parts.map { Int($0)! } + [0, 0, 0, 0]
        let wall = day(numbers[0], numbers[1], numbers[2]) * 86_400 + numbers[3] * 3600 + numbers[4] * 60 + numbers[5]
        let millis = parts.count > 6 ? Double(numbers[6]) / 1000 : 0
        if let offset { return Double(wall - offset) + millis }
        let found = zone.offset(atLocalSeconds: wall)
        return Double(wall - found.standard - found.daylight) + millis
    }

    static func formatter(_ pattern: String, _ locale: String, calendar: String = "gregorian") throws -> ICUDateFormatter {
        // "es_MX", "zh@calendar=chinese"
        let parts = locale.split(separator: "@")
        let calendar = parts.count > 1 ? String(parts[1].dropFirst("calendar=".count)) : calendar
        return try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars,
                                                      inLocaleIdentifier: parts[0].replacingOccurrences(of: "_", with: "-")))
    }
}

/// TestContext: a pattern with each capitalization (the middle of a sentence is none), on 2008-07-02.
@Suite struct ICU4CDateFormatContextTests {
    @Test func TestContext() throws {
        let cases: [(String, String, ICUDateCapitalization, String)] = [
            ("fr", "MMMM y", .none, "juillet 2008"), ("fr", "MMMM y", .beginningOfSentence, "Juillet 2008"),
            ("fr", "MMMM y", .uiListOrMenu, "juillet 2008"), ("fr", "MMMM y", .standalone, "Juillet 2008"),
            ("cs", "LLLL y", .none, "\u{10D}ervenec 2008"), ("cs", "LLLL y", .beginningOfSentence, "\u{10C}ervenec 2008"),
            ("cs", "LLLL y", .uiListOrMenu, "\u{10C}ervenec 2008"), ("cs", "LLLL y", .standalone, "\u{10D}ervenec 2008"),
        ]
        for (locale, pattern, context, expected) in cases {
            var formatter = try ICU4CSetup.formatter(pattern, locale)
            formatter.capitalization = context
            #expect(formatter.format(secondsSince1970: 1_215_000_001.979, in: ICU4CSetup.zone) == expected, "\(locale) \(context)")
        }
    }
}

/// TestRelative and TestRelativeClone: the full relative date style in en for 9 offsets from today; a word for
/// -1, 0, 1 ("yesterday"), else the full date style. A formatter is a value, so a copy gives the same text.
@Suite struct ICU4CRelativeDateFormatTests {
    @Test func TestRelative() throws {
        let tables = ICURelativeDateStyleFormat(names: full.dateFormat.names, patterns: full.dateFormat.patterns, numbers: full.dateFormat.numbers,
                                                relative: full.relativeDateFormat.relative, regions: full.dateFormat.regions, locales: full.dateFormat.locales)
        let relative = try #require(tables.formatter(date: .full, among: allCalendars, inLocaleIdentifier: "en"))
        let plain = try #require(full.dateFormat.formatter(date: .full, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        let now = 1_763_000_000.0
        let words = [0: "today", -1: "yesterday", 1: "tomorrow"]
        for delta in [0, -1, 1, 2, -2, 3, -3, 300, -300] {
            let when = now + Double(delta) * 86_400
            let expected = words[delta] ?? plain.format(secondsSince1970: when, in: ICU4CSetup.zone)
            #expect(relative.format(secondsSince1970: when, in: ICU4CSetup.zone, now: now) == expected, "\(delta)")
            // TestRelativeClone.
            let copy = relative
            #expect(copy.format(secondsSince1970: when, in: ICU4CSetup.zone, now: now) == expected, "\(delta) copy")
        }
    }
}

/// TestWallyWedel: for every zone, a "zzzz" name in the form "GMT+hh:mm" has the offset of the zone at that time.
@Suite struct ICU4CZoneOffsetNameTests {
    @Test func TestWallyWedel() throws {
        let formatter = try ICU4CSetup.formatter("zzzz", "en-US")
        let now = 1_763_000_000.0
        var wrong: [String] = [], checked = 0
        for identifier in full.timeZones.identifiers {
            let zone = try #require(full.timeZones.zone(identifier: identifier))
            let parts = zone.offset(atSecondsSince1970: now)
            var offset = parts.standard + parts.daylight
            let sign = offset < 0 ? "-" : "+"
            offset = abs(offset)
            var expected = sign + String(format: "%02d:%02d", offset / 3600, offset % 3600 / 60)
            if offset % 60 != 0 { expected += String(format: ":%02d", offset % 60) }
            let text = formatter.format(secondsSince1970: now, in: zone)
            guard text.hasPrefix("GMT"), text.count != 3 else { continue }
            checked += 1
            if String(text.dropFirst(3)) != expected { wrong.append("\(identifier) \(expected) \(text)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(checked > 20, "\(checked)")
    }
}

/// TestHCInLocale: the keyword hc in the time styles and the date-time styles, at midnight and at noon (2020-01-01, the zone of the tests).
@Suite struct ICU4CHourCycleKeywordTests {
    @Test func TestHCInLocale() throws {
        let midnight = ICU4CSetup.date(2020, 1, 1, 0, 0), noon = ICU4CSetup.date(2020, 1, 1, 12, 0)
        // Midnight contains "12:", midnight contains "24:", noon contains "12:".
        let expected: [(String, Bool, Bool, Bool)] = [("en-u-hc-h11", false, false, false), ("en-u-hc-h12", true, false, true),
                                                      ("en-u-hc-h23", false, false, true), ("en-u-hc-h24", false, true, true)]
        for (locale, midnight12, midnight24, noon12) in expected {
            for style in ICUDateStyle.allCases {
                for date in [nil, style] {
                    let formatter = try #require(full.dateFormat.formatter(date: date, time: style, calendarIdentifier: "gregorian", among: allCalendars,
                                                                           inLocaleIdentifier: locale))
                    let atMidnight = formatter.format(secondsSince1970: midnight, in: ICU4CSetup.zone)
                    let atNoon = formatter.format(secondsSince1970: noon, in: ICU4CSetup.zone)
                    #expect(atMidnight.contains("12:") == midnight12, "\(locale) \(style): \(atMidnight)")
                    #expect(atMidnight.contains("24:") == midnight24, "\(locale) \(style): \(atMidnight)")
                    #expect(atNoon.contains("12:") == noon12, "\(locale) \(style): \(atNoon)")
                }
            }
        }
    }
}

@Suite struct ICU4CDateFormatTableTests {
    /// The cases of one test of ICU4C: each formats a date with a pattern, in the zone of ICU4C's tests.
    func run(_ test: String, count: Int) throws {
        var done = 0
        for line in golden("dtfmttst-tables.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields[0] == test else { continue }
            let formatter = try ICU4CSetup.formatter(fields[3], fields[1])
            let text = formatter.format(secondsSince1970: ICU4CSetup.date(reference: fields[4]), in: ICU4CSetup.zone)
            #expect(text == fields[5], "\(test), \(fields[1]): \"\(fields[3])\" of \(fields[4])")
            done += 1
        }
        #expect(done == count)
    }

    @Test func testGeneral() throws { try run("TestGeneral", count: 4) }
    @Test func testStandAloneMonths() throws { try run("TestStandAloneMonths", count: 59) }
    @Test func testStandAloneDays() throws { try run("TestStandAloneDays", count: 28) }
    @Test func testShortDays() throws { try run("TestShortDays", count: 10) }
    @Test func testNarrowNames() throws { try run("TestNarrowNames", count: 92) }
    @Test func testEras() throws { try run("TestEras", count: 8) }
    @Test func testQuarters() throws { try run("TestQuarters", count: 18) }
    @Test func testGenericTime() throws { try run("TestGenericTime", count: 20) }
    @Test func testGenericTimeZoneOrder() throws { try run("TestGenericTimeZoneOrder", count: 12) }
}

/// The tests of dtfmttst.cpp that are a list of checks, each a pattern, a point in time and the expected text
/// (Tests/Golden/dtfmttst-asserts.tsv, which Verification/dtfmttst_asserts.py takes from the C++ file). The zone is GMT.
@Suite struct ICU4CDateFormatCheckTests {
    func run(_ test: String, count: Int) throws {
        let zone = try #require(full.timeZones.zone(identifier: "GMT"))
        var done = 0
        for line in golden("dtfmttst-asserts.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields[0] == test else { continue }
            let formatter = try ICU4CSetup.formatter(fields[2], fields[1] == "root" ? "und" : fields[1])
            let text = formatter.format(secondsSince1970: Double(fields[3])! / 1000, in: zone)
            #expect(text == fields[4], "\(test), \(fields[1]): \"\(fields[2])\" at \(fields[3])")
            done += 1
        }
        #expect(done == count)
    }

    @Test func testAmPmMidnightNoon() throws { try run("TestAmPmMidnightNoon", count: 36) }
    @Test func testFlexibleDayPeriod() throws { try run("TestFlexibleDayPeriod", count: 36) }
    @Test func testDayPeriodWithLocales() throws { try run("TestDayPeriodWithLocales", count: 15) }
    @Test func testMinuteSecondFieldsInOddPlaces() throws { try run("TestMinuteSecondFieldsInOddPlaces", count: 17) }
}

@Suite struct ICU4CDateFormatTests {
    @Test func testPatternFromSkeleton() throws {
        let cases = [
            ("en", "jjmm", "h:mm\u{202F}a"), ("en", "JJmm", "hh:mm"), ("de", "jjmm", "HH:mm"), ("de", "JJmm", "HH:mm"),
            ("en", "SSSSm", "mm:ss.SSSS"), ("en", "mSSSS", "mm:ss.SSSS"), ("en", "SSSm", "mm:ss.SSS"), ("en", "mSSS", "mm:ss.SSS"),
            ("en", "SSm", "mm:ss.SS"), ("en", "mSS", "mm:ss.SS"), ("en", "Sm", "mm:ss.S"), ("en", "mS", "mm:ss.S"),
            ("en", "S", "S"), ("en", "SS", "SS"), ("en", "SSS", "SSS"), ("en", "SSSS", "SSSS"),
            ("en", "jmsSSS", "h:mm:ss.SSS\u{202F}a"), ("en", "jmSSS", "h:mm:ss.SSS\u{202F}a"),
            ("en", "sS", "s.S"), ("en", "sSS", "s.SS"), ("en", "sSSS", "s.SSS"), ("en", "sSSSS", "s.SSSS"), ("en", "sS", "s.S"),
            ("en", "msS", "mm:ss.S"), ("en", "msSS", "mm:ss.SS"), ("en", "msSSS", "mm:ss.SSS"), ("en", "msSSSS", "mm:ss.SSSS"),
        ]
        for (locale, skeleton, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.pattern == expected, "\(locale) \(skeleton)")
        }
    }
}

extension ICU4CDateFormatTests {
    /// The 3 dates are 2 of the fourth month of the year 29 of the cycle 78, the leap month after it, and the
    /// fifth month: 22 April, 22 May and 20 June 2012 (the comments of ICU4C give these dates).
    @Test func testMonthPatterns() throws {
        let dates = [ICU4CSetup.date(2012, 4, 22), ICU4CSetup.date(2012, 5, 22), ICU4CSetup.date(2012, 6, 20)]
        // A style of ICU4C, or the number of a pattern: "y-Ml-d", "G'x'y-Ml-d", "U-M-d", "U MMM d".
        let patterns = [1: "y-Ml-d", 2: "G'x'y-Ml-d", 3: "U-M-d", 4: "U MMM d"]
        let long = 0, short = -1
        let items: [(String, Int, [String])] = [
            ("root@calendar=chinese", long, ["2012(ren-chen) M04 2", "2012(ren-chen) M04bis 2", "2012(ren-chen) M05 2"]),
            ("root@calendar=chinese", short, ["2012-04-02", "2012-04bis-02", "2012-05-02"]),
            ("root@calendar=chinese", 1, ["29-4-2", "29-4bis-2", "29-5-2"]),
            ("root@calendar=chinese", 2, ["78x29-4-2", "78x29-4bis-2", "78x29-5-2"]),
            ("root@calendar=chinese", 3, ["ren-chen-4-2", "ren-chen-4bis-2", "ren-chen-5-2"]),
            ("root@calendar=chinese", 4, ["ren-chen M04 2", "ren-chen M04bis 2", "ren-chen M05 2"]),
            ("en@calendar=gregorian", 3, ["2012-4-22", "2012-5-22", "2012-6-20"]),
            ("en@calendar=chinese", long, ["Fourth Month 2, 2012(ren-chen)", "Fourth Monthbis 2, 2012(ren-chen)", "Fifth Month 2, 2012(ren-chen)"]),
            ("en@calendar=chinese", short, ["4/2/2012", "4bis/2/2012", "5/2/2012"]),
            ("zh@calendar=chinese", long, ["2012壬辰年四月初二", "2012壬辰年闰四月初二", "2012壬辰年五月初二"]),
            ("zh@calendar=chinese", short, ["2012/4/2", "2012/闰4/2", "2012/5/2"]),
            ("zh@calendar=chinese", 3, ["壬辰-4-2", "壬辰-闰4-2", "壬辰-5-2"]),
            ("zh@calendar=chinese", 4, ["壬辰 四月 2", "壬辰 闰四月 2", "壬辰 五月 2"]),
            ("zh_Hant@calendar=chinese", long, ["2012壬辰年四月初二", "2012壬辰年閏四月初二", "2012壬辰年五月初二"]),
            ("zh_Hant@calendar=chinese", short, ["2012/4/2", "2012/閏4/2", "2012/5/2"]),
            ("fr@calendar=chinese", long, ["2 sìyuè ren-chen", "2 sìyuèbis ren-chen", "2 wǔyuè ren-chen"]),
            ("fr@calendar=chinese", short, ["2/4/29", "2/4bis/29", "2/5/29"]),
            ("en@calendar=dangi", long, ["Third Monthbis 2, 2012(ren-chen)", "Fourth Month 2, 2012(ren-chen)", "Fifth Month 1, 2012(ren-chen)"]),
            ("en@calendar=dangi", short, ["3bis/2/2012", "4/2/2012", "5/1/2012"]),
            ("en@calendar=dangi", 2, ["78x29-3bis-2", "78x29-4-2", "78x29-5-1"]),
            ("ko@calendar=dangi", long, ["임진년 윤3월 2일", "임진년 4월 2일", "임진년 5월 1일"]),
            ("ko@calendar=dangi", short, ["29. 윤3. 2.", "29. 4. 2.", "29. 5. 1."]),
        ]
        for (locale, style, expected) in items {
            let parts = locale.split(separator: "@")
            let identifier = parts[0] == "root" ? "und" : parts[0].replacingOccurrences(of: "_", with: "-")
            let calendar = String(parts[1].dropFirst("calendar=".count))
            let formatter: ICUDateFormatter
            if let pattern = patterns[style] {
                formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: identifier))
            } else {
                formatter = try #require(full.dateFormat.formatter(date: style == long ? .long : .short, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: identifier))
            }
            #expect(dates.map { formatter.format(secondsSince1970: $0, in: ICU4CSetup.zone) } == expected, "\(locale), style \(style)")
            #expect(formatter.unsupportedFields.isEmpty)
        }
    }

    @Test func testFormatsWithNumberSystems() throws {
        // In UTC: 31 December 2015, 10:00; 19 Tevet 5776; the day 21 of the month 11 of the year yi-wei.
        let date = 1_451_556_000.0
        let zone = try #require(full.timeZones.zone(identifier: "UTC"))
        let items: [(String, String, ICUDateStyle, String, String)] = [
            ("haw", "gregorian", .short, "d/M/yy", "31/xii/15"),
            ("he", "hebrew", .long, "d בMMMM y", "י״ט בטבת תשע״ו"),
            ("zh", "chinese", .long, "rU年MMMd", "2015乙未年十一月廿一"),
            ("zh-Hant", "chinese", .long, "rU年MMMd", "2015乙未年冬月廿一"),
            ("ja", "chinese", .long, "U年MMMd日", "乙未年十一月二一日"),
        ]
        for (locale, calendar, style, pattern, expected) in items {
            let formatter = try #require(full.dateFormat.formatter(date: style, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: date, in: zone) == expected, "\(locale) \(calendar)")
            #expect(formatter.pattern == pattern, "\(locale) \(calendar)")
        }
    }

    /// All 16 cases: the locales alone, with the keyword rg, with hc, and with both.
    @Test func testHourCycle() throws {
        let date = -845_601_267.742   // 16 March 1943, 3:45 PM
        let cases = [
            ("en-US", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-CA", "Tuesday, March 16, 1943 at 3:45:32\u{202F}p.m."),
            ("en-GB", "Tuesday, 16 March 1943 at 15:45:32"), ("en-AU", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
            ("en-CO", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-MX", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"),
            ("en-us-u-rg-gbzzzz", "Tuesday, March 16, 1943 at 15:45:32"), ("en-us-u-rg-cazzzz", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"),
            ("en-ca-u-rg-uszzzz", "Tuesday, March 16, 1943 at 3:45:32\u{202F}p.m."), ("en-gb-u-rg-uszzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
            ("en-gb-u-rg-cazzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"), ("en-gb-u-rg-auzzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
            ("en-us-u-hc-h23", "Tuesday, March 16, 1943 at 15:45:32"), ("en-gb-u-hc-h12", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
            ("en-us-u-rg-gbzzzz-hc-h12", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-gb-u-rg-uszzzz-hc-h23", "Tuesday, 16 March 1943 at 15:45:32"),
        ]
        for (locale, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(date: .full, time: .medium, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: date, in: ICU4CSetup.zone) == expected, "\(locale)")
        }
    }

    /// The checks that format, and the names of am and pm. Not here: the checks that set other names.
    @Test func testAmPmLengths23114() throws {
        let date = ICU4CSetup.date(1999, 10, 13, 23, 58, 59)
        for (pattern, expected) in [("h:mm:ss a", "11:58:59 PM"), ("h:mm:ss aaaa", "11:58:59 หลังเที่ยง"), ("h:mm:ss aaaaa", "11:58:59 p")] {
            #expect(try ICU4CSetup.formatter(pattern, "th").format(secondsSince1970: date, in: ICU4CSetup.zone) == expected, "\(pattern)")
        }
        let names = try #require(full.dateNames.names(forCalendarIdentifier: "gregorian", inLocaleIdentifier: "th"))
        #expect(names.dayPeriods(.abbreviated)[0] == "AM" && names.dayPeriods(.wide)[0] == "ก่อนเที่ยง" && names.dayPeriods(.narrow)[0] == "a")
    }

    /// Navajo has no rules for the day periods: "B" is written as am and pm.
    @Test func testDayPeriodFallback() throws {
        let formatter = try #require(full.dateFormat.formatter(skeleton: "Bhm", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "nv"))
        #expect(formatter.format(secondsSince1970: ICU4CSetup.date(1999, 10, 13, 23, 58, 59), in: ICU4CSetup.zone) == "11:58 PM")
    }
}

extension ICU4CDateFormatTests {
    func bestPattern(_ skeleton: String, _ locale: String) throws -> String {
        try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale)).pattern
    }

    /// The skeletons that ICU4C has names for (UDAT_YEAR_QUARTER is "yQQQQ"), and their patterns in English.
    @Test func testPatterns() throws {
        let cases = [
            ("y", "y"), ("QQQQ", "QQQQ"), ("QQQ", "QQQ"), ("yQQQQ", "QQQQ y"), ("yQQQ", "QQQ y"), ("M", "L"), ("MMM", "LLL"), ("MMMM", "LLLL"),
            ("yM", "M/y"), ("yMMM", "MMM y"), ("yMMMM", "MMMM y"), ("d", "d"), ("yMd", "M/d/y"), ("yMMMd", "MMM d, y"), ("yMMMMd", "MMMM d, y"),
            ("yMEd", "EEE, M/d/y"), ("yMMMEd", "EEE, MMM d, y"), ("yMMMMEEEEd", "EEEE, MMMM d, y"), ("Md", "M/d"), ("MMMd", "MMM d"),
            ("MMMMd", "MMMM d"), ("MEd", "EEE, M/d"), ("MMMEd", "EEE, MMM d"), ("MMMMEEEEd", "EEEE, MMMM d"),
            ("j", "h\u{202F}a"), ("H", "HH"), ("m", "m"), ("jm", "h:mm\u{202F}a"), ("Hm", "HH:mm"), ("s", "s"), ("jms", "h:mm:ss\u{202F}a"),
            ("Hms", "HH:mm:ss"), ("ms", "mm:ss"), ("VVVV", "VVVV"), ("vvvv", "vvvv"), ("v", "v"), ("zzzz", "zzzz"), ("z", "z"), ("ZZZZ", "ZZZZ"),
            ("yMdZZZZ", "M/d/y, ZZZZ"), ("MMMMdVVVV", "MMMM d 'at' VVVV"),
        ]
        for (skeleton, expected) in cases {
            #expect(try bestPattern(skeleton, "en") == expected, "\(skeleton)")
        }
    }

    @Test func testQuotePattern161() throws {
        let text = try ICU4CSetup.formatter("MM/dd/yyyy 'at' hh:mm:ss a zzz", "en-US").format(secondsSince1970: ICU4CSetup.date(1997, 8, 13, 10, 42, 28), in: ICU4CSetup.zone)
        #expect(text.hasPrefix("08/13/1997 at 10:42:28 AM "))
    }

    /// 4 April 1997, 23:00 in the zone GMT.
    @Test func testDateFormatZone146() throws {
        let zone = try #require(full.timeZones.zone(identifier: "GMT"))
        let date = ICU4CSetup.date(1997, 4, 4, 23, 0, 0, in: zone)
        let cases = [
            ("04/04/97 23:00 GMT", "MM/dd/yy HH:mm z"), ("Friday, April 4, 1997 11:00:00 o'clock PM GMT", "EEEE, MMMM d, yyyy h:mm:ss 'o''clock' a z"),
            ("April 4, 1997 11:00:00 PM GMT", "MMMM d, yyyy h:mm:ss a z"), ("04-Apr-97 11:00:00 PM", "dd-MMM-yy h:mm:ss a"), ("4/4/97 11:00 PM", "M/d/yy h:mm a"),
        ]
        for (expected, pattern) in cases {
            #expect(try ICU4CSetup.formatter(pattern, "en").format(secondsSince1970: date, in: zone) == expected, "\(pattern)")
        }
    }

    @Test func testLocaleDateFormat() throws {
        let date = ICU4CSetup.date(1997, 9, 15)
        func text(_ locale: String) throws -> String {
            try #require(full.dateFormat.formatter(date: .full, time: .full, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
                .format(secondsSince1970: date, in: ICU4CSetup.zone)
        }
        #expect(try text("fr") == "lundi 15 septembre 1997 à 00:00:00 heure d’été du Pacifique nord-américain")
        #expect(try text("en-US") == "Monday, September 15, 1997 at 12:00:00\u{202F}AM Pacific Daylight Time")
    }

    /// Arabic digits in ar-EG, and Latin digits with the keyword nu (ICU4C's "numbers=latn").
    @Test func testFormattingLocaleTimeSeparator() throws {
        let zone = try #require(full.timeZones.zone(identifier: "CET"))
        for (locale, expected) in [("ar-EG", "٩:٥٢ م"), ("ar-EG-u-nu-latn", "9:52 م")] {
            let formatter = try #require(full.dateFormat.formatter(time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: 874_266_720, in: zone) == expected, "\(locale)")
        }
    }

    /// In Japanese, the medium and the short date are 10 characters, and a space is before the time.
    @Test func test6726() throws {
        let date = ICU4CSetup.date(2008, 6, 10, 12, 0)
        for style in [ICUDateStyle.medium, .short] {
            let formatter = try #require(full.dateFormat.formatter(date: style, time: .full, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "ja"))
            let text = Array(formatter.format(secondsSince1970: date, in: ICU4CSetup.zone).utf16)
            #expect(text[10] == 0x20, "\(style)")
        }
    }

    /// ICU4C parses the first text of each pair and formats the date again. Here the date of the first text is
    /// given as numbers: the year -4004 with no era is the year 4005 BC.
    @Test func testISOEra() throws {
        let formatter = try ICU4CSetup.formatter("GGG yyyy-MM-dd'T'HH:mm:ss'Z", "en-US")
        let cases = [(-4003, "BC 4004-10-23T07:00:00Z"), (4004, "AD 4004-10-23T07:00:00Z"), (-4004, "BC 4005-10-23T07:00:00Z"), (4004, "AD 4004-10-23T07:00:00Z")]
        for (year, expected) in cases {
            #expect(formatter.format(secondsSince1970: ICU4CSetup.date(year, 10, 23, 7, 0, 0), in: ICU4CSetup.zone) == expected, "\(year)")
        }
    }

    @Test func testCreateInstanceForSkeleton() throws {
        let date = ICU4CSetup.date(1998, 5, 25)
        func text(_ skeleton: String, _ locale: String, _ calendar: String = "gregorian") throws -> String {
            try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
                .format(secondsSince1970: date, in: ICU4CSetup.zone)
        }
        #expect(try text("yMMMMd", "en") == "May 25, 1998")
        #expect(try text("yMd", "en") == "5/25/1998")
        #expect(try text("yMd", "en", "ethiopic-amete-alem") == "9/17/7490 AA")
        #expect(try text("uMd", "en", "ethiopic-amete-alem") == "9/17/7490 AA")
        // TestCreateInstanceForSkeletonDefault: the locale is that of the United States.
        #expect(try text("yMMMd", "en-US") == "May 25, 1998")
    }

    /// Midnight at 7 hours behind UTC, written at 3 hours behind UTC.
    @Test func testCreateInstanceForSkeletonWithCalendar() throws {
        let formatter = try #require(full.dateFormat.formatter(skeleton: "yMdHm", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        let date = Double(ICU4CSetup.day(1998, 5, 25) * 86_400 + 7 * 3600)
        #expect(formatter.format(secondsSince1970: date, offsetFromUTC: -3 * 3600) == "5/25/1998, 04:00")
    }

    /// ICU4C asks for the names of a locale and gets those of the calendar of the locale. The library has no
    /// calendar of a locale, so the calendar is named here: Persian for "fa".
    @Test func testDFSCreateForLocale() throws {
        let persian = try #require(full.dateNames.names(forCalendarIdentifier: "persian", inLocaleIdentifier: "fa"))
        #expect(persian.months(.abbreviated)[0] == "فروردین")
        let hebrew = try #require(full.dateNames.names(forCalendarIdentifier: "hebrew", inLocaleIdentifier: "en"))
        #expect(hebrew.months(.abbreviated)[0] == "Tishri")
    }

    /// The pattern of English for the Gregorian calendar, with the Hebrew calendar.
    @Test func testChangeCalendar() throws {
        let pattern = try bestPattern("yMMMd", "en")
        let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "hebrew", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(formatter.format(secondsSince1970: ICU4CSetup.date(1998, 5, 25), in: ICU4CSetup.zone) == "Iyar 29, 5758")
    }

    /// A locale that is no language, and one of 1023 characters: a formatter, with the data of root, and no crash.
    @Test func testBogusLocaleAndLongLocale() throws {
        var long = [Character](repeating: " ", count: 1023)
        long[1] = "-"
        for locale in ["notalanguage", String(long)] {
            let formatter = try #require(full.dateFormat.formatter(time: .medium, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: 0, in: ICU4CSetup.zone) == "16:00:00" && !formatter.isComplete)
        }
    }
}

/// TestTimeZoneDisplayName of dtfmttst.cpp: 669 cases, each a locale, a zone, a point in time, a pattern with one
/// zone field, and the expected text (Tests/Golden/dtfmttst-zones.tsv, which Verification/dtfmttst_zones.py takes
/// from the C++ file).
@Suite struct ICU4CTimeZoneDisplayNameTests {
    @Test func testTimeZoneDisplayName() throws {
        var done = 0
        var wrong: [String] = []
        for line in golden("dtfmttst-zones.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            // "2004-01-15T00:00:00Z"
            let numbers = fields[2].split(whereSeparator: { "-T:Z".contains($0) }).map { Int($0)! }
            let date = Double(GregorianCalendar.daysFromCivil(numbers[0], numbers[1], numbers[2]) * 86_400 + numbers[3] * 3600 + numbers[4] * 60 + numbers[5])
            let zone = try #require(full.timeZones.zone(identifier: fields[1]), "\(fields[1])")
            let text = try ICU4CSetup.formatter(fields[3], fields[0]).format(secondsSince1970: date, in: zone)
            if text != fields[4] { wrong.append("\(fields[0]) \(fields[1]) \(fields[2]) \(fields[3]): \(text), expected \(fields[4])") }
            done += 1
        }
        #expect(done == 669)
        #expect(wrong == [], "\(wrong.count) wrong")
    }
}

/// erarulestest.cpp, the test of the Japanese eras. ICU4C asks its era rules for the era of a date; the
/// library has no such object, so the era is the one of the fields of the Japanese calendar.
@Suite struct ICU4CEraRulesTests {
    @Test func testJapanese() throws {
        let japanese = try #require(allCalendars.first { String(cString: $0.identifier) == "japanese" })
        func era(_ year: Int, _ month: Int, _ day: Int) throws -> (era: Int, year: Int) {
            let fields = try #require(japanese.fields(secondsSince1970: Double(ICU4CSetup.day(year, month, day) * 86_400), offset: 0))
            return (fields.era, fields.year)
        }
        let meiji = 232, heisei = 235
        // The era after Heisei starts in 2019.
        #expect(try era(2019, 4, 30).era == heisei && era(2019, 5, 1) == (heisei + 1, 1))
        #expect(try era(1868, 10, 23).era == meiji)
        #expect(try era(1868, 10, 22).era == 1 && era(1, 1, 1).era == 1)
        #expect(try era(0, 12, 31).era == 0 && era(-1000, 1, 1).era == 0)
        // The eras in their order: 0, 1, 232 to 236.
        let names = try #require(full.dateNames.names(forCalendarIdentifier: "japanese", inLocaleIdentifier: "en"))
        #expect(names.eras().map(\.era).filter { $0 < 2 || $0 >= meiji } == [0, 1, 232, 233, 234, 235, 236])
        #expect(CalendarSystem.japaneseEras.map(\.era) == [232, 233, 234, 235, 236])
    }
}

extension ICU4CDateFormatTests {
    /// The day of the month as a name, from the pattern for a skeleton with "ddd". The zone is GMT.
    @Test func testDayNames() throws {
        let cases: [(String, String, Int, Int, String)] = [
            ("en", "yMMMddd", 1, 1, "Jan 1st, 2026"), ("en", "yMMMddd", 1, 2, "Jan 2nd, 2026"), ("en", "yMMMddd", 1, 3, "Jan 3rd, 2026"),
            ("en", "yMMMddd", 1, 4, "Jan 4th, 2026"), ("en", "yMMMddd", 1, 5, "Jan 5th, 2026"), ("en", "yMMMddd", 1, 7, "Jan 7th, 2026"),
            ("en", "yMMMddd", 1, 9, "Jan 9th, 2026"), ("en", "yMMMddd", 1, 11, "Jan 11th, 2026"), ("en", "yMMMddd", 1, 12, "Jan 12th, 2026"),
            ("en", "yMMMddd", 1, 13, "Jan 13th, 2026"), ("en", "yMMMddd", 1, 21, "Jan 21st, 2026"), ("en", "yMMMddd", 1, 22, "Jan 22nd, 2026"),
            ("en", "yMMMddd", 1, 23, "Jan 23rd, 2026"), ("en", "yMMMddd", 1, 30, "Jan 30th, 2026"), ("en", "yMMMddd", 1, 31, "Jan 31st, 2026"),
            ("en", "yMMMdddd", 1, 31, "Jan 31st, 2026"), ("en", "yMMMddddd", 1, 31, "Jan 31st, 2026"),
            ("fr", "yMMMddd", 4, 1, "1er avr. 2026"), ("fr", "yMMMddd", 4, 2, "2 avr. 2026"), ("fr", "yMMMddd", 4, 3, "3 avr. 2026"),
            ("fr", "yMMMddd", 4, 5, "5 avr. 2026"), ("fr", "yMMMddd", 4, 10, "10 avr. 2026"), ("fr", "yMMMddd", 4, 11, "11 avr. 2026"),
            ("fr", "yMMMddd", 4, 21, "21 avr. 2026"),
        ]
        for (locale, skeleton, month, day, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            let date = Double(ICU4CSetup.day(2026, month, day) * 86_400)
            #expect(formatter.format(secondsSince1970: date) == expected, "\(locale) \(skeleton) \(month)/\(day)")
        }
    }
}

/// TestFormalChineseDate: a numbering system for each field of a pattern (ICU4C's override), "hans" written by rules.
@Suite struct ICU4CFormalChineseDateTests {
    @Test func TestFormalChineseDate() throws {
        let formatter = try #require(full.dateFormat.formatter(pattern: "y年M月d日", calendarIdentifier: "gregorian", among: allCalendars,
                                                               inLocaleIdentifier: "zh-CN", numbering: "y=hanidec;M=hans;d=hans"))
        #expect(formatter.format(secondsSince1970: ICU4CSetup.date(2009, 7, 28), in: ICU4CSetup.zone) == "二〇〇九年七月二十八日")
    }
}

/// miscdtfm.cpp test4117335: the era names of ja, and the long standard name of Asia/Tokyo, through patterns (the test
/// reads DateFormatSymbols). Not here: the daylight name "日本夏時間", which the test reads from the table of zone
/// names; formatted in 1950, when Japan had daylight saving time, ICU4C and the library both write "GMT+10:00".
@Suite struct ICU4CDateFormatMiscTests {
    @Test func test4117335() throws {
        let tokyo = try #require(full.timeZones.zone(identifier: "Asia/Tokyo"))
        let eras = try ICU4CSetup.formatter("GGGG", "ja")
        #expect(eras.format(secondsSince1970: ICU4CSetup.date(-100, 1, 1), in: tokyo) == "紀元前")
        #expect(eras.format(secondsSince1970: ICU4CSetup.date(2000, 1, 1), in: tokyo) == "西暦")
        let zone = try ICU4CSetup.formatter("zzzz", "ja")
        #expect(zone.format(secondsSince1970: ICU4CSetup.date(2000, 1, 1), in: tokyo) == "日本標準時")
        #expect(zone.format(secondsSince1970: ICU4CSetup.date(1950, 7, 1), in: tokyo) == "GMT+10:00")
    }
}

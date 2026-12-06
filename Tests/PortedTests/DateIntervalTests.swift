// The date interval tests of ICU4C: icu4c/source/test/intltest/dtifmtts.cpp and cintltst/cdateintervalformattest.c.
// Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.
//
// The tests with a data table (the helper `expect` of ICU4C) read their cases from Tests/Golden/dtifmtts-cases.tsv,
// which Verification/dtifmtts_cases.py takes from the C++ file (with the points in time of its dates).

import Testing
import DataKit
@testable import Core
@testable import DatePatterns
@testable import DateIntervals
import TestSupport

@Suite struct DateIntervalTests {
    static let data = LoadedData.full
    static let zone = data.timeZones.zone(identifier: "America/Los_Angeles")!

    /// A formatter as ICU4C's tests make one: a locale (with "-u-ca-" for a calendar) and a skeleton.
    static func formatter(_ locale: String, _ skeleton: String, calendar: String = "gregorian",
                          capitalization: DateCapitalization = .none) throws -> DateIntervalSkeletonFormatter {
        var identifier = locale, calendar = calendar
        if let range = locale.range(of: "-u-ca-") {
            calendar = String(locale[range.upperBound...])
            identifier = String(locale[..<range.lowerBound])
        }
        return try #require(data.dateIntervalFormat.formatter(skeleton: skeleton, capitalization: capitalization, calendarIdentifier: calendar,
                                                              among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(identifier)))
    }

    static func format(_ formatter: DateIntervalSkeletonFormatter, _ from: Double, _ to: Double, in zone: TimeZoneRules = zone) -> String {
        formatter.format(fromSecondsSince1970: from / 1000, toSecondsSince1970: to / 1000, in: zone)
    }

    /// The cases of one table: Tests/Golden/dtifmtts-cases.tsv (test, locale, calendar, zone, capitalization,
    /// skeleton, two points in time in milliseconds, the expected text).
    func run(_ test: String, count: Int) throws {
        var done = 0, wrong: [String] = []
        for line in golden("dtifmtts-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f[0] == test else { continue }
            let zone = try #require(Self.data.timeZones.zone(identifier: f[3]))
            let contexts: [String: DateCapitalization] = ["none": .none, "begin": .beginningOfSentence, "list": .uiListOrMenu, "alone": .standalone]
            let formatter = try Self.formatter(f[1], f[5], calendar: f[2], capitalization: contexts[f[4]]!)
            let text = Self.format(formatter, Double(f[6])!, Double(f[7])!, in: zone)
            if text != f[8] { wrong.append("\(f[1]) \(f[5]) \(f[6]) – \(f[7]): \(text) | ICU4C \(f[8])") }
            done += 1
        }
        #expect(wrong.isEmpty, "\(wrong.count) wrong: \(wrong.prefix(8))")
        #expect(done == count)
    }

    @Test func testFormat() throws { try run("testFormat", count: 305) }
    @Test func testHourMetacharacters() throws { try run("testHourMetacharacters", count: 70) }
    @Test func testFormatMillisecond() throws { try run("testFormatMillisecond", count: 47) }
    @Test func TestDateIntervalFormat() throws { try run("TestDateIntervalFormat", count: 20) }
    /// cdateintervalformattest.c: the texts (not the field positions) of 9 skeletons × 9 differences, in GMT.
    @Test func TestFPos_SkelWithSeconds() throws { try run("TestFPos_SkelWithSeconds", count: 81) }

    @Test func testYearFormats() throws {
        // April 26 and 28 of the year 113 (the Julian calendar), at the time of the clock: only the date shows.
        let from = TestSetup.date(113, 4, 26) * 1000, to = TestSetup.date(113, 4, 28) * 1000
        #expect(Self.format(try Self.formatter("en", "yyyyMd"), from, to) == "4/26/0113\u{2009}\u{2013}\u{2009}4/28/0113")
        #expect(Self.format(try Self.formatter("en", "yyMd"), from, to) == "4/26/13\u{2009}\u{2013}\u{2009}4/28/13")
        #expect(Self.format(try Self.formatter("en", "yMd"), from, to) == "4/26/113\u{2009}\u{2013}\u{2009}4/28/113")
    }

    @Test func testTicket11583_2() throws {
        #expect(Self.format(try Self.formatter("es-US", "yMMM"), 1_232_364_615_000, 1_328_787_015_000) == "ene de 2009\u{2009}\u{2013}\u{2009}feb de 2012")
    }

    /// UDAT_HOUR_MINUTE is the skeleton "jm".
    @Test func testTicket11985() throws {
        #expect(try Self.formatter("en", "jm").base.pattern == "h:mm\u{202F}a")
    }

    /// The formatter is a value; formatting in several tasks at once gives the same text.
    @Test func testTicket11669() async throws {
        let formatter = try Self.formatter("en", "yMMMd")
        let expected = Self.format(formatter, 1_232_364_615_000, 1_328_787_015_000)
        let texts = await withTaskGroup(of: String.self) { group in
            for _ in 0..<8 { group.addTask { Self.format(formatter, 1_232_364_615_000, 1_328_787_015_000) } }
            return await group.reduce(into: []) { $0.append($1) }
        }
        #expect(texts.allSatisfy { $0 == expected })
        #expect(expected == "Jan 19, 2009\u{2009}\u{2013}\u{2009}Feb 9, 2012")
    }

    /// testContext: each capitalization.
    @Test func testContext() throws {
        let start = 1_285_599_629_000.0, day = 86_400_000.0
        let cases: [(String, String, DateCapitalization, Double, String)] = [
            ("cs", "MMMEd", .none, 60, "po 27. 9.\u{2009}–\u{2009}pá 26. 11."),
            ("cs", "yMMMM", .none, 60, "září–listopad 2010"),
            ("cs", "yMMMM", .none, 1, "září 2010"),
            ("cs", "MMMEd", .beginningOfSentence, 60, "Po 27. 9.\u{2009}–\u{2009}pá 26. 11."),
            ("cs", "yMMMM", .beginningOfSentence, 60, "Září–listopad 2010"),
            ("cs", "yMMMM", .beginningOfSentence, 1, "Září 2010"),
            ("cs", "MMMEd", .uiListOrMenu, 60, "Po 27. 9.\u{2009}–\u{2009}pá 26. 11."),
            ("cs", "yMMMM", .uiListOrMenu, 60, "Září–listopad 2010"),
            ("cs", "yMMMM", .uiListOrMenu, 1, "Září 2010"),
            ("cs", "MMMEd", .standalone, 60, "po 27. 9.\u{2009}–\u{2009}pá 26. 11."),
            ("cs", "yMMMM", .standalone, 60, "září–listopad 2010"),
            ("cs", "yMMMM", .standalone, 1, "září 2010"),
        ]
        for (locale, skeleton, capitalization, days, expected) in cases {
            let formatter = try Self.formatter(locale, skeleton, capitalization: capitalization)
            #expect(Self.format(formatter, start, start + days * day) == expected)
        }
    }

    /// The text of each hour skeleton at 2019-07-16 00:00 UTC, with each value of the keyword hc.
    @Test func testTicket20707() throws {
        let utc = try #require(Self.data.timeZones.zone(identifier: "UTC"))
        let skeletons = ["hh", "HH", "kk", "KK", "jj", "JJs", "CC"]
        let expected: [String: [String]] = [
            "en-u-hc-h24": ["12\u{202F}AM", "24", "24", "12\u{202F}AM", "24", "0 (hour: 24)", "12\u{202F}AM"],
            "en-u-hc-h23": ["12\u{202F}AM", "00", "00", "12\u{202F}AM", "00", "0 (hour: 00)", "12\u{202F}AM"],
            "en-u-hc-h12": ["12\u{202F}AM", "00", "00", "12\u{202F}AM", "12\u{202F}AM", "0 (hour: 12)", "12\u{202F}AM"],
            "en-u-hc-h11": ["0\u{202F}AM", "00", "00", "0\u{202F}AM", "0\u{202F}AM", "0 (hour: 00)", "0\u{202F}AM"],
            "en": ["12\u{202F}AM", "00", "00", "12\u{202F}AM", "12\u{202F}AM", "0 (hour: 12)", "12\u{202F}AM"],
            "en-u-hc-h25": ["12\u{202F}AM", "00", "00", "12\u{202F}AM", "12\u{202F}AM", "0 (hour: 12)", "12\u{202F}AM"],
            "hi-IN-u-hc-h11": ["0\u{202F}am", "00", "00", "0\u{202F}am", "0\u{202F}am", "0 (\u{0918}\u{0902}\u{091F}\u{093E}: 00)", "\u{0930}\u{093E}\u{0924} 0"],
        ]
        for (locale, texts) in expected {
            for (skeleton, text) in zip(skeletons, texts) {
                #expect(Self.format(try Self.formatter(locale, skeleton), 1_563_235_200_000, 1_563_235_200_000, in: utc) == text, "\(locale) \(skeleton)")
            }
        }
    }

    @Test func testTicket21222GregorianEraDiff() throws {
        let gmt = try #require(Self.data.timeZones.zone(identifier: "GMT"))
        func date(_ year: Int, _ month: Int, _ day: Int) -> Double {
            (Double(TestSetup.day(year, month, day)) * 86_400 + 6 * 3600) * 1000
        }
        let formatter = try Self.formatter("en", "h")
        // The year 124 BC is the year -123.
        #expect(Self.format(formatter, date(123, 4, 5), date(124, 4, 5), in: gmt) == "4/5/123, 6\u{202F}AM\u{2009}\u{2013}\u{2009}4/5/124, 6\u{202F}AM")
        #expect(Self.format(formatter, date(-123, 4, 5), date(-122, 4, 5), in: gmt) == "4/5/124, 6\u{202F}AM\u{2009}\u{2013}\u{2009}4/5/123, 6\u{202F}AM")
        #expect(Self.format(formatter, date(-122, 4, 5), date(124, 4, 5), in: gmt) == "4/5/123 BC, 6\u{202F}AM\u{2009}\u{2013}\u{2009}4/5/124 AD, 6\u{202F}AM")
    }

    @Test func testTicket21222ROCEraDiff() throws {
        let gmt = try #require(Self.data.timeZones.zone(identifier: "GMT"))
        func date(_ year: Int) -> Double { (Double(TestSetup.day(year, 1, 2)) * 86_400 + 6 * 3600) * 1000 }
        let formatter = try Self.formatter("zh-Hant-TW", "h", calendar: "roc")
        #expect(Self.format(formatter, date(1912), date(1913), in: gmt) == "民國1/1/2 上午6時\u{2009}\u{2013}\u{2009}民國2/1/2 上午6時")
        #expect(Self.format(formatter, date(1911), date(1913), in: gmt) == "民國前1/1/2 上午6時\u{2009}\u{2013}\u{2009}民國2/1/2 上午6時")
        #expect(Self.format(formatter, date(1910), date(1911), in: gmt) == "民國前2/1/2 上午6時\u{2009}\u{2013}\u{2009}民國前1/1/2 上午6時")
    }

    @Test func testTicket21222JapaneseEraDiff() throws {
        let gmt = try #require(Self.data.timeZones.zone(identifier: "GMT"))
        func date(_ month: Int, _ day: Int) -> Double { (Double(TestSetup.day(2019, month, day)) * 86_400 + 6 * 3600) * 1000 }
        let formatter = try Self.formatter("ja", "h", calendar: "japanese")
        #expect(Self.format(formatter, date(5, 4), date(6, 5), in: gmt) == "R1/5/4 午前6時～R1/6/5 午前6時")
        #expect(Self.format(formatter, date(3, 2), date(4, 3), in: gmt) == "H31/3/2 午前6時～H31/4/3 午前6時")
        #expect(Self.format(formatter, date(3, 2), date(5, 4), in: gmt) == "H31/3/2 午前6時～R1/5/4 午前6時")
    }

    /// The pattern of the formatter for the whole skeleton.
    @Test func testTicket21939() throws {
        #expect(try Self.formatter("en-u-ca-chinese", "rMdhm").base.pattern == "M/d/r, h:mm\u{202F}a")
        #expect(try Self.formatter("en", "Lh").base.pattern == "L, h\u{202F}a")
        #expect(try Self.formatter("en-u-ca-chinese", "UH").base.pattern == "r(U), HH")
    }

    /// testStress: 34 skeletons, 6 pairs of dates, 38 locales. ICU4C checks only that each formats with no error.
    @Test func testStress() throws {
        let skeletons = ["EEEEdMMMMy", "dMMMMy", "dMMMM", "MMMMy", "EEEEdMMMM", "EdMMMy", "dMMMy", "dMMM", "MMMy", "EdMMM", "EdMy", "dMy", "dM",
                         "My", "EdM", "d", "Ed", "y", "M", "MMM", "MMMM", "hm", "hmv", "hmz", "h", "hv", "hz", "EEddMMyyyy", "EddMMy", "hhmm",
                         "hhmmzz", "hms", "dMMMMMy", "EEEEEdM"]
        let locales = ["en", "zh", "de", "ar", "en-GB", "fr", "it", "nl", "zh-TW", "ja", "pt-BR", "ru", "pl", "tr", "es", "ko", "sv", "fi", "da",
                       "pt-PT", "ro", "hu", "he", "in", "cs", "el", "no", "vi", "bg", "hr", "lt", "sk", "sl", "sr", "ca", "lv", "uk", "hi"]
        let d = { (y: Int, m: Int, day: Int, h: Int, n: Int, s: Int) in TestSetup.date(y, m, day, h, n, s) * 1000 }
        let pairs = [(d(2007, 10, 10, 10, 10, 10), d(2008, 10, 10, 10, 10, 10)), (d(2007, 10, 10, 10, 10, 10), d(2007, 11, 10, 10, 10, 10)),
                     (d(2007, 11, 10, 10, 10, 10), d(2007, 11, 20, 10, 10, 10)), (d(2007, 1, 10, 10, 0, 10), d(2007, 1, 10, 14, 10, 10)),
                     (d(2007, 1, 10, 10, 0, 10), d(2007, 1, 10, 10, 20, 10)), (d(2007, 1, 10, 10, 10, 10), d(2007, 1, 10, 10, 10, 20))]
        var empty: [String] = []
        for locale in locales {
            for skeleton in skeletons {
                let formatter = try Self.formatter(locale, skeleton)
                for (from, to) in pairs where Self.format(formatter, from, to).isEmpty { empty.append("\(locale) \(skeleton)") }
            }
        }
        #expect(empty.isEmpty, "\(empty.prefix(5))")
    }

    /// testCreateInstanceForAllLocales: "dMMMMy" in each locale and calendar, with ICU4C's quick-mode share (every
    /// fifth locale; of its calendars, those where the locale's place times the calendar's place is a multiple of 7).
    @Test func testCreateInstanceForAllLocales() throws {
        var empty: [String] = []
        for (i, locale) in full.data.locales.locales.enumerated() where i % 5 == 0 {
            for (j, calendar) in allCalendars.enumerated() where (i * j) % 7 == 0 {
                let name = String(cString: calendar.identifier)
                let formatter = try Self.formatter(locale, "dMMMMy", calendar: name)
                if Self.format(formatter, 1_285_599_629_000, 1_299_090_600_000).isEmpty { empty.append("\(locale) \(name)") }
            }
        }
        #expect(empty.isEmpty, "\(empty.prefix(5))")
    }

    /// An interval of one point in time is the date format of the skeleton. ICU4C's quick mode has 4 locales; here
    /// every eighth locale too. The comparison with ICU4C (Scripts/verify-icu4c.sh dates) has such pairs for every locale.
    @Test func testTicket20710_IntervalIdentity() throws {
        let skeletons = ["EEEEMMMMdyhmmssazzzz", "EEEEMMMMdyhhmmssazzzz", "EEEEMMMMddyyyyhhmmssvvvva", "EEEEMMMMddhmszza", "EEMMMMddyyhhzza",
                         "eeeeMMMddyyhhmma", "MMddyyyyhhmmazzzz", "hhmmazzzz", "hmmssazzzz", "hhmmsszzzz", "MMddyyyyhhmmzzzz"]
        let point = 1_563_235_200.0
        var wrong: [String] = []
        for (i, locale) in full.data.locales.locales.enumerated() where i % 8 == 0 || ["en", "es", "sr", "zh"].contains(locale) {
            for skeleton in skeletons {
                let interval = Self.format(try Self.formatter(locale, skeleton), point * 1000, point * 1000)
                let single = try #require(Self.data.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars,
                                                                         inLocaleIdentifier: LocaleForm.bcp47(locale))).format(secondsSince1970: point, in: Self.zone)
                if interval != single { wrong.append("\(locale) \(skeleton): \(interval) | \(single)") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }

    /// The 1582 change from the Julian to the Gregorian calendar (the third case of the test; the fourth sets
    /// another change date, which the calendar here does not have).
    @Test func TestFormatCalendarToResult() throws {
        let gmt = try #require(Self.data.timeZones.zone(identifier: "GMT"))
        let formatter = try Self.formatter("de", "dMMMMyHHmm")
        #expect(Self.format(formatter, 1_285_599_629_000, 1_299_090_600_000, in: gmt) == "27. September 2010 um 15:00\u{2009}\u{2013}\u{2009}2. März 2011 um 18:30")
        #expect(Self.format(formatter, 1_285_599_629_000, 1_285_599_629_000 + 7 * 3_600_000, in: gmt) == "27. September 2010, 15:00–22:00 Uhr")
        #expect(Self.format(formatter, -12_219_379_142_000, -12_219_206_342_000, in: gmt) == "4. Oktober 1582 um 00:00\u{2009}\u{2013}\u{2009}16. Oktober 1582 um 00:00")
    }
}

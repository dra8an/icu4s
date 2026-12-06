// ICU4C's data-driven calendar test (intltest/dadrcal.cpp with testdata/calendar.txt), the conversion cases
// (Tests/Golden/calendar-txt-convert.tsv, taken out by Verification/calendar_txt_cases.py). ICU4C sets the fields
// of one calendar, takes the point in time, and reads the fields of the other. The library reads fields from a
// point in time, so both directions are one check here: the point in time of the Gregorian fields has the fields
// of the other calendar. The operation cases (add, roll) are not here: the library has no calendar arithmetic.

import Testing
import DataKit
import Dates
@testable import Core
@testable import DatePatterns
import TestSupport

@Suite struct CalendarDataDrivenTests {
    static let months = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]

    /// "NAME=value,..." as numbers; a month by its name is its number from 0. An empty value is the other set's.
    static func fields(_ text: String, inheriting other: [String: Int] = [:]) -> [String: Int] {
        var out: [String: Int] = [:]
        for item in text.split(separator: ",") {
            let parts = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let value = parts[1]
            out[parts[0]] = value.isEmpty ? other[parts[0]] : months.firstIndex(of: value) ?? Int(value)!
        }
        return out
    }

    @Test func TestCalendarConversion() throws {
        var done = 0
        for line in golden("calendar-txt-convert.tsv") {
            let parts = line.split(separator: "\t").map(String.init)
            let calendar = try #require(allCalendars.first { String(cString: $0.identifier) == parts[0] }, "\(parts[0])")
            let expected = Self.fields(parts[1])
            let gregorian = Self.fields(parts[2], inheriting: expected)
            let year = gregorian["ERA"] == 0 ? 1 - gregorian["YEAR"]! : gregorian["YEAR"]!
            let noon = Double(GregorianCalendar.daysFromCivil(year, gregorian["MONTH"]! + 1, gregorian["DATE"]!) * 86_400 + 43_200)
            let got = try #require(calendar.fields(secondsSince1970: noon, offset: 0))
            var have: [String: Int] = ["ERA": got.era, "YEAR": got.year, "EXTENDED_YEAR": got.relatedYear, "MONTH": got.month - 1, "DATE": got.day,
                                       "IS_LEAP_MONTH": got.isLeapMonth ? 1 : 0]
            have = have.filter { expected[$0.key] != nil }
            #expect(have == expected, "\(line)")
            done += 1
        }
        #expect(done == 27)
    }
}

/// ICU4C's test of the international calendars (intltest/incaltst.cpp), the tables of dates
/// (Tests/Golden/incaltst-cases.tsv, taken out by Verification/incaltst_cases.py). ICU4C sets fields and reads the
/// point in time, then the other way; the library reads fields from a point in time, which checks both.
@Suite struct InternationalCalendarTests {
    static let cases = golden("incaltst-cases.tsv").map { $0.split(separator: "\t").map(String.init) }

    func fields(_ calendar: String, day: Int) throws -> DateFields {
        let identifier = try #require(allCalendars.first { String(cString: $0.identifier) == calendar }, "\(calendar)")
        return try #require(identifier.fields(secondsSince1970: Double(day * 86_400 + 43_200), offset: 0))
    }

    /// quasiGregorianTest, for TestGregorian, TestBuddhist, TestTaiwan and TestJapanese: the era and year of a
    /// Gregorian date (Julian before 15 October 1582, as in ICU4C).
    @Test func quasiGregorianTest() throws {
        let rows = Self.cases.filter { $0[0] == "quasi" }
        for row in rows {
            let n = row[2...].map { Int($0)! }
            let got = try fields(row[1], day: TestSetup.day(n[2], n[3] + 1, n[4]))
            #expect(got.era == n[0] && got.year == n[1] && got.month == n[3] + 1 && got.day == n[4], "\(row)")
        }
        #expect(rows.count == 23)
    }

    /// TestPersian: Gregorian dates and their Persian dates.
    @Test func TestPersian() throws {
        let rows = Self.cases.filter { $0[0] == "persian" }
        for row in rows {
            let n = row[1...].map { Int($0)! }
            let got = try fields("persian", day: TestSetup.day(n[0], n[1], n[2]))
            #expect(got.year == n[3] && got.month == n[4] && got.day == n[5], "\(row)")
        }
        #expect(rows.count == 44)
    }

    /// TestPersianJulianDayToYMD and TestPersianYMDToJulianDay: R.D. days (the Julian day less 1,721,425) and their
    /// Persian dates.
    @Test func TestPersianJulianDayToYMD() throws {
        let rows = Self.cases.filter { $0[0] == "rd" }
        for row in rows {
            let n = row[1...].map { Int($0)! }
            let got = try fields("persian", day: n[0] + 1_721_425 - 2_440_588)
            #expect(got.year == n[1] && got.month == n[2] && got.day == n[3], "\(row)")
        }
        #expect(rows.count == 26)
    }

    /// TestPersianJan1ToGregorian and TestGregorianToPersian: the first day of each Persian year from 1206 to 1498
    /// in the Gregorian calendar, and whether the year is a leap year.
    @Test func TestPersianJan1ToGregorian() throws {
        let rows = Self.cases.filter { $0[0] == "jan1" }
        for row in rows {
            let n = row[1...].map { Int($0)! }
            let got = try fields("persian", day: TestSetup.day(n[2], n[3], n[4]))
            #expect(got.year == n[0] && got.month == 1 && got.day == 1, "\(row)")
            if got.daysInYear != 0 { #expect(got.daysInYear == (n[1] == 1 ? 366 : 365), "\(row) leap") }
        }
        #expect(rows.count == 293)
    }

    func format(_ pattern: String, _ locale: String, _ calendar: String, _ milliseconds: Double) throws -> String {
        try TestSetup.formatter(pattern, locale, calendar: calendar).format(secondsSince1970: milliseconds / 1000, in: TestSetup.zone)
    }

    /// simpleTest: the full date style.
    func fullDate(_ locale: String, _ calendar: String, _ milliseconds: Double) throws -> String {
        try #require(TestSupport.full.dateFormat.formatter(date: .full, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            .format(secondsSince1970: milliseconds / 1000, in: TestSetup.zone)
    }

    @Test func TestBuddhistFormat() throws {
        #expect(try format("MMMM d, yyyy G", "en-US", "buddhist", 999_932_400_000) == "September 8, 2544 BE")
        let weekday = "\u{0E27}\u{0E31}\u{0E19}\u{0E40}\u{0E2A}\u{0E32}\u{0E23}\u{0E4C}\u{0E17}\u{0E35}\u{0E48}"
        let september = "\u{0E01}\u{0E31}\u{0E19}\u{0E22}\u{0E32}\u{0E22}\u{0E19}"
        #expect(try fullDate("th-TH", "buddhist", 999_932_400_000) == weekday + " 8 " + september + " \u{0E1E}.\u{0E28}. 2544")
        #expect(try fullDate("th-TH", "gregorian", 999_932_400_000) == weekday + " 8 " + september + " \u{0E04}.\u{0E28}. 2001")
    }

    @Test func TestJapaneseFormat() throws {
        #expect(try format("MMMM d, yy G", "en-US", "japanese", 999_932_400_000) == "September 8, 13 Heisei")
        #expect(try format("G y", "en-US", "japanese", -3_193_229_222_000) == "Meiji 1")
        let cases: [(String, Double)] = [
            ("\u{4EE4}\u{548C}8\u{5E74}6\u{6708}5\u{65E5}\u{91D1}\u{66DC}\u{65E5}", 1_780_642_800_000),
            ("\u{5E73}\u{6210}13\u{5E74}9\u{6708}8\u{65E5}\u{571F}\u{66DC}\u{65E5}", 999_932_400_000),
            ("\u{897F}\u{66A6}1776\u{5E74}7\u{6708}4\u{65E5}\u{6728}\u{66DC}\u{65E5}", -6_106_032_422_000),
            ("\u{662D}\u{548C}64\u{5E74}1\u{6708}6\u{65E5}\u{91D1}\u{66DC}\u{65E5}", 600_076_800_000),
            ("\u{5E73}\u{6210}\u{5143}\u{5E74}1\u{6708}9\u{65E5}\u{6708}\u{66DC}\u{65E5}", 600_336_000_000),
        ]
        for (expected, milliseconds) in cases { #expect(try fullDate("ja-JP", "japanese", milliseconds) == expected, "\(milliseconds)") }
    }

    /// The first year of an era is "元" (gannen) in the Japanese calendar of ja, with the year in a text pattern;
    /// with the narrow era (GGGGG) it is a number. (The third part of ICU4C's test turns the gannen off with an
    /// override of its own, which the library has not.)
    @Test func TestForceGannenNumbering() throws {
        let heisei1 = 600_336_000_000.0
        let text = try format("Gy\u{5E74}M\u{6708}d\u{65E5}", "ja-JP", "japanese", heisei1)
        #expect(text.count > 2 && Array(text)[2] == "\u{5143}", "\(text)")
        let numeric = try format("GGGGGy/MM/dd", "ja-JP", "japanese", heisei1)
        #expect(numeric.count > 1 && Array(numeric)[1] == "1", "\(numeric)")
    }

    @Test func TestPersianFormat() throws {
        let day = TestSetup.date(2007, 1, 18) * 1000
        #expect(try format("MMMM d, yyyy G", "en-US", "persian", day) == "Dey 28, 1385 AP")
        #expect(try format("yy-MM-dd", "en-US", "persian", day) == "85-10-28")
    }
}


/// ICU4C's calendar test (intltest/caltest.cpp): the TestBasicConversion tests, the 23 fields of 18 calendars at
/// one point in time (Tests/Golden/caltest-basic-conversion.tsv, taken out by Verification/caltest_cases.py), in
/// English and GMT. The weeks (w, W, F, Y, e) are read through the formatter, as the library computes them there.
@Suite struct CalendarBasicConversionTests {
    @Test func TestBasicConversion() throws {
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        let names = ["ERA", "YEAR", "MONTH", "WEEK_OF_YEAR", "WEEK_OF_MONTH", "DATE", "DAY_OF_YEAR", "DAY_OF_WEEK", "DAY_OF_WEEK_IN_MONTH",
                     "AM_PM", "HOUR", "HOUR_OF_DAY", "MINUTE", "SECOND", "MILLISECOND", "ZONE_OFFSET", "DST_OFFSET", "YEAR_WOY", "DOW_LOCAL",
                     "EXTENDED_YEAR", "JULIAN_DAY", "MILLISECONDS_IN_DAY", "IS_LEAP_MONTH"]
        var done = 0
        for line in golden("caltest-basic-conversion.tsv") {
            let parts = line.split(separator: "\t").map(String.init)
            let calendar = parts[0], milliseconds = Double(parts[1])!, expected = parts[2...].map { Int($0)! }
            let identifier = try #require(allCalendars.first { String(cString: $0.identifier) == calendar }, "\(calendar)")
            let f = try #require(identifier.fields(secondsSince1970: milliseconds / 1000, offset: 0))
            let weeks = try TestSetup.formatter("w|W|F|Y|e", "en", calendar: calendar).format(secondsSince1970: milliseconds / 1000, in: gmt)
                .split(separator: "|").map { Int($0)! }
            let msInDay = Int(milliseconds) % 86_400_000
            let have = [f.era, f.year, f.month - 1, weeks[0], weeks[1], f.day, f.dayOfYear, f.weekday + 1, weeks[2],
                        f.hour < 12 ? 0 : 1, f.hour % 12, f.hour, f.minute, f.second, f.millisecond, 0, 0, weeks[3], weeks[4],
                        calendar == "chinese" || calendar == "dangi" ? f.relatedYear : f.extendedYear,
                        Int(milliseconds) / 86_400_000 + 2_440_588, msInDay, f.isLeapMonth ? 1 : 0]
            for (i, name) in names.enumerated() where have[i] != expected[i] {
                Issue.record("\(calendar) \(name): \(have[i]), ICU4C \(expected[i])")
            }
            done += 1
        }
        #expect(done == 18)
    }

    func calendar(_ name: String) throws -> CalendarIdentifier {
        try #require(allCalendars.first { String(cString: $0.identifier) == name }, "\(name)")
    }

    /// The fields at 1 January 1970, 00:00 in the default zone of ICU4C's tests (PST).
    @Test func TestEpochStartFields() throws {
        let f = try #require(try calendar("gregorian").fields(secondsSince1970: 28_800, offset: -28_800))
        #expect([f.era, f.year, f.month, f.day, f.dayOfYear, f.weekday + 1, f.hour, f.minute, f.second, f.millisecond, f.offset]
                == [1, 1970, 1, 1, 1, 5, 0, 0, 0, 0, -28_800])
        let weeks = try TestSetup.formatter("w|W|F", "en-US").format(secondsSince1970: 28_800, in: TestSetup.zone)
        #expect(weeks == "1|1|1")
    }

    /// 6 May 1975: islamic-tbla is one day after islamic-civil, in the same month.
    @Test func TestIslamicTabularDates() throws {
        let noon = Double(GregorianCalendar.daysFromCivil(1975, 5, 6) * 86_400 + 43_200)
        let civil = try #require(try calendar("islamic-civil").fields(secondsSince1970: noon, offset: 0))
        let tbla = try #require(try calendar("islamic-tbla").fields(secondsSince1970: noon, offset: 0))
        #expect(civil.year == tbla.year && civil.month == tbla.month && tbla.day - civil.day == 1)
    }

    /// Dates of the Chinese calendar in years with a leap month. The cases of 1890 are ICU4C's known issue ICU-22230,
    /// which ICU4C's test skips when they fail; they are not checked here either.
    @Test func TestChineseCalendarMonthInSpecialYear() throws {
        let cases: [(Int, Int, Int, Int, Int, Bool)] = [
            (2022, 12, 15, 11, 22, false), (2023, 3, 21, 2, 30, false), (2023, 3, 22, 2, 1, true), (2033, 12, 21, 11, 30, false),
            (2033, 12, 22, 11, 1, true),
        ]
        for (year, month, day, chineseMonth, chineseDay, leap) in cases {
            let f = try #require(try calendar("chinese").fields(secondsSince1970: Double(GregorianCalendar.daysFromCivil(year, month, day) * 86_400 + 43_200), offset: 0))
            #expect(f.month == chineseMonth && f.day == chineseDay && f.isLeapMonth == leap, "\(year)-\(month)-\(day)")
        }
    }

    /// The first day of the week of a locale with no keywords: e (the day of the week, local) is 1 on that day.
    /// Not here: the cases with -u-fw-, -u-rg-, -u-sd- (no locale keywords yet), and dv, und-Thaa, und-Hira, which
    /// ICU4C gives the region of their likely subtags (MV, MV, JP); the library has no likely subtags for a locale
    /// outside its data (Verification/known-differences.md).
    @Test func TestFirstDayOfWeek() throws {
        let cases: [(String, Int)] = [("en-MV", 6), ("en-AE", 2), ("en-US", 1), ("dv-GB", 2), ("ssh", 2), ("en", 1), ("zxx", 2)]
        let sunday = Double(GregorianCalendar.daysFromCivil(2024, 1, 7) * 86_400 + 43_200)
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        for (locale, firstDay) in cases {
            // On a Sunday, e is 1 when the week starts on Sunday, 7 when it starts on Monday, ...
            let e = Int(try TestSetup.formatter("e", locale).format(secondsSince1970: sunday, in: gmt))!
            #expect((8 - e) % 7 + 1 == firstDay, "\(locale): e \(e)")
        }
    }
}

/// ICU4C's calcasts.cpp: Julian dates and their fields in the calendars islamic-civil, hebrew, indian, coptic,
/// ethiopic and ethiopic-amete-alem, in GMT (Tests/Golden/calcasts-cases.tsv, taken out by
/// Verification/calcasts_cases.py). ICU4C also sets the fields and reads the point in time; the library reads fields.
@Suite struct CalendarCaseTests {
    @Test func calendarCases() throws {
        var counts: [String: Int] = [:]
        for line in golden("calcasts-cases.tsv") {
            let parts = line.split(separator: "\t").map(String.init)
            let calendar = try #require(allCalendars.first { String(cString: $0.identifier) == parts[0] }, "\(parts[0])")
            let n = parts[2...].map { Int($0)! }
            // The Julian date 0 is 1 January 4713 BC at 12:00, -210,866,760,000 seconds from 1970.
            let seconds = -210_866_760_000 + Double(parts[1])! * 86_400
            let f = try #require(calendar.fields(secondsSince1970: seconds, offset: 0))
            // ICU4C's month of the Hebrew calendar is the index of its name (ADAR_1 is 5 in every year): `monthName`,
            // whose item 13 is the name "Adar II" of ICU4C's ADAR (6) in a leap year.
            let name = f.monthName.map { $0 == 13 ? 6 : $0 }
            let month = parts[0] == "hebrew" ? (name ?? f.month - 1) + 1 : f.month
            let have = [f.era, f.year, month, f.day, f.weekday + 1, f.hour % 12, f.minute, f.second]
            #expect(have == n, "\(line): \(have)")
            counts[parts[0], default: 0] += 1
        }
        #expect(counts == ["islamic-civil": 33, "hebrew": 63, "indian": 42, "coptic": 27, "ethiopic": 27, "ethiopic-amete-alem": 27], "\(counts)")
    }

    /// The other direction of calcasts.cpp (doTestCases sets the fields and checks the time): a PlainDate made from the
    /// era, year, month and day of each case is the case's day (decisions 102, 104). ICU4C's eras: Coptic era 0 counts
    /// back from year 1, Ethiopic era 0 is Amete Alem (5500 years more than Amete Mihret); ICU4C's Hebrew month is the
    /// slot (6 Adar I, 7 Adar or Adar II).
    @Test func calendarCasesFromFields() throws {
        var count = 0
        func check<C: CalendarProtocol>(_ calendar: C, _ year: Int32, _ month: Month, _ day: Int, _ rd: Int64, _ line: Substring) throws {
            let date = try PlainDate(year: .extended(year), month: month, day: UInt8(day), calendar: calendar, overflow: .reject)
            #expect(date.rataDie == RataDie(rd), "\(line)")
            count += 1
        }
        for line in golden("calcasts-cases.tsv") {
            let parts = line.split(separator: "\t").map(String.init)
            let n = parts[2...].map { Int($0)! }
            let (era, year, month, day) = (n[0], Int32(n[1]), n[2], n[3])
            // The Julian date of midnight (x.5) and the rata die: JD 1,721,425.5 is the rata die 1.
            let rd = Int64(Double(parts[1])! - 1_721_424.5)
            switch parts[0] {
            case "islamic-civil": try check(IslamicCivil(), year, .new(UInt8(month)), day, rd, line)
            case "indian": try check(Indian(), year, .new(UInt8(month)), day, rd, line)
            case "coptic": try check(Coptic(), era == 0 ? 1 - year : year, .new(UInt8(month)), day, rd, line)
            case "ethiopic": try check(Ethiopian(), era == 0 ? year - 5500 : year, .new(UInt8(month)), day, rd, line)
            case "ethiopic-amete-alem": try check(EthiopianAmeteAlem(), year, .new(UInt8(month)), day, rd, line)
            case "hebrew":
                let code: Month = month == 6 ? .leap(5) : .new(UInt8(month <= 5 ? month : month - 1))
                try check(Hebrew(), year, code, day, rd, line)
            default: Issue.record("\(parts[0])")
            }
        }
        #expect(count == 219)
    }

    /// The full date of ar_JO in islamic-civil, from a point in time of 2,486,076.5 milliseconds.
    @Test func IslamicCivilFormat() throws {
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        let formatter = try #require(full.dateFormat.formatter(date: .full, calendarIdentifier: "islamic-civil", among: allCalendars, inLocaleIdentifier: "ar-JO"))
        let expected = String(decoding: [0x0627, 0x0644, 0x062e, 0x0645, 0x064a, 0x0633, 0x060c, 0x0020, 0x0662, 0x0662, 0x0020, 0x0634, 0x0648, 0x0627, 0x0644,
                                         0x0020, 0x0661, 0x0663, 0x0668, 0x0669, 0x0020, 0x0647, 0x0640] as [UInt16], as: UTF16.self)
        #expect(formatter.format(secondsSince1970: 2_486.0765, in: gmt) == expected)
    }
}

/// The dates of ICU4C's TestCalendarExtremeLimit (callimts.cpp): from 1e16 to 1e17 and from -1e14 to -1e15
/// milliseconds, each 1.1 times the last, and ±4,503,599,627,370,495. ICU4C's test formats and parses them back; the
/// texts of ICU4C 80 are in Tests/Golden/extreme-dates-icu4c.txt (en, de, ja; written by its pattern oracle,
/// Verification/oracle/icu_pattern.cpp, with the seconds that the file gives).
@Suite struct CalendarLimitTests {
    @Test func TestCalendarExtremeLimit() throws {
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        // Each line: the locale, the seconds given to ICU4C, its text.
        let lines = golden("extreme-dates-icu4c.txt").map { $0.split(separator: "\t", maxSplits: 2).map(String.init) }
        #expect(lines.count == 156)
        for line in lines {
            let formatter = try TestSetup.formatter("HH:mm:ss.SSS Z, EEEE, MMMM d, yyyy G", line[0])
            #expect(formatter.format(secondsSince1970: Double(line[1])!, in: gmt) == line[2], "\(line[0]) \(line[1])")
        }
    }
}

/// ICU4C's calendar regression tests (calregts.cpp) that read fields; the others set fields, add or roll.
@Suite struct CalendarRegressionTests {
    func gregorian(_ seconds: Double) throws -> DateFields {
        let calendar = try #require(allCalendars.first { String(cString: $0.identifier) == "gregorian" })
        return try #require(calendar.fields(secondsSince1970: seconds, offset: 0))
    }

    /// 13 November 1997 is a Thursday.
    @Test func test4095407() throws {
        #expect(try gregorian(Double(GregorianCalendar.daysFromCivil(1997, 11, 13) * 86_400)).weekday + 1 == 5)
    }

    /// In UTC, the time of day is the same each day for 30 days.
    @Test func test4083167() throws {
        let first = 1_700_000_123.456
        let start = try gregorian(first)
        for day in 0..<30 {
            let f = try gregorian(first + Double(day * 86_400))
            #expect(f.hour == start.hour && f.minute == start.minute && f.second == start.second && f.millisecond == start.millisecond, "\(day)")
        }
    }

    /// Times just before 1970 (-1, 0, -1e-8, -1e-9, -1e-15 milliseconds) give fields in their ranges.
    @Test func TestUTCWrongAMPM22023() throws {
        for milliseconds in [-1, 0, -1e-8, -1e-9, -1e-15] {
            let f = try gregorian(milliseconds / 1000)
            #expect((0...23).contains(f.hour) && (0...59).contains(f.minute) && (0...59).contains(f.second) && (0...999).contains(f.millisecond)
                    && (1...31).contains(f.day) && f.offset == 0, "\(milliseconds)")
            let text = try TestSetup.formatter("a|h|w|W|F|Y", "en").format(secondsSince1970: milliseconds / 1000, in: try #require(full.timeZones.zone(identifier: "UTC")))
            #expect(text.hasPrefix("AM|") || text.hasPrefix("PM|"), "\(milliseconds): \(text)")
        }
    }
}


/// The keywords fw and rg of a locale in the week of a calendar, and the calendar of a locale (calregts.cpp,
/// ccaltst.c). ICU4C's days are 1 Sunday to 7 Saturday; here 0 to 6.
@Suite struct CalendarKeywordTests {
    func week(_ locale: String, calendar: String = "gregorian") throws -> (firstWeekday: Int, minimalDays: Int) {
        try #require(full.dateFormat.formatter(pattern: "y", calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale))).week
    }

    /// calregts.cpp: an invalid fw changes nothing.
    @Test func TestRespectUExtensionFw() throws {
        let cases = [("en-US", 0), ("en-US-u-fw-xyz", 0), ("en-US-u-fw-sun", 0), ("en-US-u-fw-mon", 1), ("en-US-u-fw-thu", 4), ("en-US-u-fw-sat", 6)]
        for (locale, day) in cases { #expect(try week(locale).firstWeekday == day, "\(locale)") }
    }

    /// caltest.cpp TestFirstDayOfWeek, the cases with keywords (fw, rg, sd, ca); the calendar is the one that the
    /// identifier asks for. The cases without keywords are in CalendarLimitTests.
    @Test func TestFirstDayOfWeekKeywords() throws {
        let cases: [(String, Int)] = [
            ("en-MV-u-ca-iso8601-fw-sun-rg-mvzzzz-sd-usca", 0), ("en-MV-u-ca-iso8601-fw-mon-rg-mvzzzz-sd-usca", 1),
            ("en-MV-u-ca-iso8601-fw-tue-rg-mvzzzz-sd-usca", 2), ("en-MV-u-ca-iso8601-fw-wed-rg-mvzzzz-sd-usca", 3),
            ("en-MV-u-ca-iso8601-fw-thu-rg-mvzzzz-sd-usca", 4), ("en-AE-u-ca-iso8601-fw-fri-rg-aezzzz-sd-usca", 5),
            ("en-MV-u-ca-iso8601-fw-sat-rg-mvzzzz-sd-usca", 6),
            ("en-MV-u-ca-iso8601-rg-mvzzzz-sd-usca", 5), ("en-MV-u-ca-iso8601-rg-aezzzz-sd-usca", 1), ("en-MV-u-ca-iso8601-rg-uszzzz-sd-usca", 0),
            ("en-MV-u-ca-iso8601-rg-gbzzzz-sd-usca", 1),
            ("en-MV-u-ca-iso8601-sd-mv00", 1), ("en-AE-u-ca-iso8601-sd-aeaj", 1), ("en-US-u-ca-iso8601-sd-usca", 1),
            ("en-u-sd-mv00", 5), ("en-u-sd-aeaj", 1), ("en-u-sd-usca", 0), ("dv-u-sd-gbsct", 1),
        ]
        for (locale, day) in cases {
            let calendar = full.dateFormat.calendarIdentifier(ofLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(try week(locale, calendar: calendar).firstWeekday == day, "\(locale)")
        }
    }

    /// ccaltst.c: fw in the ISO 8601 calendar, which else starts on Monday.
    @Test func TestFWWithISO8601() throws {
        for (day, name) in ["sun", "mon", "tue", "wed", "thu", "fri", "sat"].enumerated() {
            #expect(try week("en-u-ca-iso8601-fw-\(name)", calendar: "iso8601").firstWeekday == day, "\(name)")
        }
    }

    /// ccaltst.c: the region of the identifier, or of rg when it is a valid region of 2 letters.
    @Test func TestFWwithRGSD() throws {
        let cases: [(String, Int, Int)] = [("en", 0, 1), ("en-US", 0, 1), ("en-DE", 1, 4), ("en-DE-u-rg-uszzzz", 0, 1), ("en-DE-u-rg-aazzzz", 1, 4),
                                           ("en-DE-u-rg-001zzz", 1, 4), ("en-u-rg-aazzzz", 0, 1), ("en-u-rg-001zzz", 0, 1)]
        for (locale, day, minimal) in cases {
            let rule = try week(locale)
            #expect(rule.firstWeekday == day && rule.minimalDays == minimal, "\(locale)")
        }
    }

    /// ccaltst.c TestCalendar, the table ucalGetTypeTests: the calendar of a locale (UCAL_DEFAULT); the rows with
    /// UCAL_GREGORIAN name the calendar, as the argument of a formatter does here.
    @Test func TestCalendarTypes() {
        let cases = [("ja_JP@calendar=japanese", "japanese"), ("th_TH", "buddhist"), ("th-TH-u-ca-gregory", "gregorian"), ("fr_CH", "gregorian"),
                     ("fr_SA", "gregorian"), ("fr_CH@rg=sazzzz", "gregorian"), ("fr_CH@rg=sa14", "gregorian"),
                     ("fr_CH@calendar=japanese;rg=sazzzz", "japanese"), ("fr_CH@rg=twcyi", "gregorian"), ("fr_CH@rg=ugw", "gregorian"),
                     ("fr_TH@rg=SA", "buddhist"), ("th@rg=SA", "buddhist")]
        for (locale, calendar) in cases {
            #expect(full.dateFormat.calendarIdentifier(ofLocaleIdentifier: LocaleForm.bcp47(locale)) == calendar, "\(locale)")
        }
    }
}

/// ccaltst.c TestGetKeywordValuesForLocale: the calendars that a locale prefers, in order (commonlyUsed). Every
/// one of them is a calendar of the library (the test's check against the list of all calendars).
@Suite struct CalendarPreferenceTests {
    @Test func TestGetKeywordValuesForLocale() throws {
        let cases: [(String, [String])] = [
            ("und", ["gregorian"]), ("en-US", ["gregorian"]), ("en-029", ["gregorian"]),
            ("th-TH", ["buddhist", "gregorian"]), ("und-TH", ["buddhist", "gregorian"]), ("en-TH", ["buddhist", "gregorian"]),
            ("he-IL", ["gregorian", "hebrew", "islamic", "islamic-civil", "islamic-tbla"]),
            ("ar-EG", ["gregorian", "coptic", "islamic", "islamic-civil", "islamic-tbla"]),
            ("ja", ["gregorian", "japanese"]), ("ps-Guru-IN", ["gregorian", "indian"]),
            ("th-u-ca-gregory", ["buddhist", "gregorian"]), ("en-u-ca-islamic", ["gregorian"]),
            ("zh-TW", ["gregorian", "roc", "chinese"]),
            ("ar-IR", ["persian", "gregorian", "islamic", "islamic-civil", "islamic-tbla"]),
            ("th-u-rg-sazzzz", ["gregorian", "islamic-umalqura", "islamic", "islamic-rgsa"]),
            // ICU-22364: the value of rg with a subdivision code that is not valid, or too short.
            ("zh_CN@rg=TW", ["gregorian", "chinese"]), ("zh_CN@rg=TWzzzz", ["gregorian", "roc", "chinese"]),
            ("zh_TW@rg=TWxxxx", ["gregorian", "roc", "chinese"]), ("zh_TW@rg=ARa", ["gregorian"]), ("zh_TW@rg=AT1", ["gregorian"]),
            ("zh_TW@rg=USca", ["gregorian"]), ("zh_TW@rg=IT53", ["gregorian"]), ("zh_TW@rg=AUnsw", ["gregorian"]), ("zh_TW@rg=EE130", ["gregorian"]),
        ]
        let all = Set(allCalendars.map { String(cString: $0.identifier) })
        for (locale, expected) in cases {
            let found = full.dateFormat.preferredCalendarIdentifiers(ofLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(found == expected, "\(locale)")
            #expect(found.allSatisfy { all.contains($0) }, "\(locale)")
        }
    }
}

/// caltest.cpp, incaltst.cpp and dtfmttst.cpp: tests found by the audit of 2026-11-19 that read fields or format.
@Suite struct CalendarAuditTests {
    /// caltest.cpp Test3785: the Islamic calendar in en, in Paris, with a pattern; the month changes 1 second later.
    @Test func Test3785() throws {
        let paris = try #require(full.timeZones.zone(identifier: "Europe/Paris"))
        let formatter = try TestSetup.formatter("EEE d MMMM y G, HH:mm:ss", "en", calendar: "islamic")
        #expect(formatter.format(secondsSince1970: 1_337_557_623, in: paris) == "Mon 30 Jumada II 1433 AH, 01:47:03")
        #expect(formatter.format(secondsSince1970: 1_337_557_624, in: paris) == "Mon 1 Rajab 1433 AH, 01:47:04")
    }

    /// caltest.cpp TestWeekData: pairs of locales with the same week data. The first day and the minimal days of the
    /// first week; not the weekend days (getDayOfWeekType), which the data does not have.
    @Test func TestWeekData() throws {
        let pairs = [("en", "en_US"), ("de", "de_DE"), ("de_DE", "en_DE"), ("en_GB", "und_GB"), ("ar_EG", "en_EG"), ("ar_SA", "fr_SA")]
        for (a, b) in pairs {
            let weekA = try TestSetup.formatter("e", a).week, weekB = try TestSetup.formatter("e", b).week
            #expect(weekA.firstWeekday == weekB.firstWeekday && weekA.minimalDays == weekB.minimalDays, "\(a) \(b)")
        }
    }

    /// caltest.cpp TestChineseCalendarMapping: 7,305 Gregorian dates and their Chinese dates (the year of the cycle,
    /// the month, leap or not, the day), from caltestdata.h (Tests/Golden/caltest-chinese-mapping.tsv). ICU4C sets
    /// 08:00 of the Gregorian date in China; the date in the Chinese calendar depends only on the day, so the fields are
    /// read at 08:00 of the day as wall time. Not the other direction (setting Chinese fields: calendar arithmetic).
    @Test func TestChineseCalendarMapping() throws {
        let chinese = try #require(allCalendars.first { String(cString: $0.identifier) == "chinese" })
        var count = 0
        for line in golden("caltest-chinese-mapping.tsv") {
            let v = line.split(separator: "\t").map { Int($0)! }
            let seconds = Double(GregorianCalendar.daysFromCivil(v[0], v[1], v[2]) * 86_400 + 8 * 3600)
            let f = try #require(chinese.fields(secondsSince1970: seconds, offset: 0))
            #expect(f.year == v[3] && f.month == v[4] && (f.isLeapMonth ? 1 : 0) == v[5] && f.day == v[6],
                    "\(v[0])-\(v[1])-\(v[2]): \(f.year)-\(f.month)(\(f.isLeapMonth))-\(f.day), ICU4C \(v[3])-\(v[4])(\(v[5]))-\(v[6])")
            count += 1
        }
        #expect(count == 7305)
    }

    /// incaltst.cpp TestTypes: the calendar of a locale. The variant TRADITIONAL of th_TH (an old form that
    /// asks for the Buddhist calendar) is not read by the library: those 2 cases are left out.
    @Test func TestTypes() {
        let cases = [("en_US_VALLEYGIRL", "gregorian"), ("en_US_VALLEYGIRL@collation=phonebook;calendar=japanese", "japanese"),
                     ("en_US_VALLEYGIRL@collation=phonebook;calendar=gregorian", "gregorian"), ("ja_JP@calendar=japanese", "japanese"),
                     ("th_TH@calendar=buddhist", "buddhist"), ("en_US", "gregorian"), ("th_TH", "buddhist"), ("th", "buddhist"),
                     ("en_TH", "buddhist"), ("en-TH-u-ca-gregory", "gregorian")]
        for (locale, calendar) in cases {
            #expect(full.dateFormat.calendarIdentifier(ofLocaleIdentifier: LocaleForm.bcp47(locale)) == calendar, "\(locale)")
        }
    }

    /// dtfmttst.cpp Test22023_UTCWithMinusZero: -1e-9 ms with "h a" in UTC formats (ICU4C checks only that).
    @Test func Test22023_UTCWithMinusZero() throws {
        let utc = try #require(full.timeZones.zone(identifier: "UTC"))
        #expect(!(try TestSetup.formatter("h a", "en").format(secondsSince1970: -1e-12, in: utc)).isEmpty)
    }
}

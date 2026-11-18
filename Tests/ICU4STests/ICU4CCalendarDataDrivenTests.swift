// ICU4C's data-driven calendar test (intltest/dadrcal.cpp with testdata/calendar.txt), the conversion cases
// (Tests/Golden/calendar-txt-convert.tsv, taken out by Verification/calendar_txt_cases.py). ICU4C sets the fields
// of one calendar, takes the point in time, and reads the fields of the other. The library reads fields from a
// point in time, so both directions are one check here: the point in time of the Gregorian fields has the fields
// of the other calendar. The operation cases (add, roll) are not here: the library has no calendar arithmetic.

import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct ICU4CCalendarDataDrivenTests {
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
@Suite struct ICU4CInternationalCalendarTests {
    static let cases = golden("incaltst-cases.tsv").map { $0.split(separator: "\t").map(String.init) }

    func fields(_ calendar: String, day: Int) throws -> ICUDateFields {
        let identifier = try #require(allCalendars.first { String(cString: $0.identifier) == calendar }, "\(calendar)")
        return try #require(identifier.fields(secondsSince1970: Double(day * 86_400 + 43_200), offset: 0))
    }

    /// quasiGregorianTest, for TestGregorian, TestBuddhist, TestTaiwan and TestJapanese: the era and year of a
    /// Gregorian date (Julian before 15 October 1582, as in ICU4C).
    @Test func quasiGregorianTest() throws {
        let rows = Self.cases.filter { $0[0] == "quasi" }
        for row in rows {
            let n = row[2...].map { Int($0)! }
            let got = try fields(row[1], day: ICU4CSetup.day(n[2], n[3] + 1, n[4]))
            #expect(got.era == n[0] && got.year == n[1] && got.month == n[3] + 1 && got.day == n[4], "\(row)")
        }
        #expect(rows.count == 23)
    }

    /// TestPersian: Gregorian dates and their Persian dates.
    @Test func TestPersian() throws {
        let rows = Self.cases.filter { $0[0] == "persian" }
        for row in rows {
            let n = row[1...].map { Int($0)! }
            let got = try fields("persian", day: ICU4CSetup.day(n[0], n[1], n[2]))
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
            let got = try fields("persian", day: ICU4CSetup.day(n[2], n[3], n[4]))
            #expect(got.year == n[0] && got.month == 1 && got.day == 1, "\(row)")
            if got.daysInYear != 0 { #expect(got.daysInYear == (n[1] == 1 ? 366 : 365), "\(row) leap") }
        }
        #expect(rows.count == 293)
    }

    func format(_ pattern: String, _ locale: String, _ calendar: String, _ milliseconds: Double) throws -> String {
        try ICU4CSetup.formatter(pattern, locale, calendar: calendar).format(secondsSince1970: milliseconds / 1000, in: ICU4CSetup.zone)
    }

    /// simpleTest: the full date style.
    func fullDate(_ locale: String, _ calendar: String, _ milliseconds: Double) throws -> String {
        try #require(ICU4STests.full.dateFormat.formatter(date: .full, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
            .format(secondsSince1970: milliseconds / 1000, in: ICU4CSetup.zone)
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
        let day = ICU4CSetup.date(2007, 1, 18) * 1000
        #expect(try format("MMMM d, yyyy G", "en-US", "persian", day) == "Dey 28, 1385 AP")
        #expect(try format("yy-MM-dd", "en-US", "persian", day) == "85-10-28")
    }
}


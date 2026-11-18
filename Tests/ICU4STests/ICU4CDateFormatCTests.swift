// ICU4C's C tests of the date format (icu4c/source/test/cintltst): cdtdptst.c, cdattst.c and cdtrgtst.c, the tests
// and parts of tests that format. What is not here is in Verification/icu4c-tests.md.

import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct ICU4CDateFormatCTests {
    func zone(_ identifier: String) throws -> ICUTimeZone { try #require(full.timeZones.zone(identifier: identifier), "\(identifier)") }

    func styles(_ date: ICUDateStyle?, _ time: ICUDateStyle?, _ locale: String, calendar: String = "gregorian") throws -> ICUDateFormatter {
        try #require(full.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
    }

    // MARK: cdtdptst.c

    @Test func TestQuotePattern161() throws {
        let text = try ICU4CSetup.formatter("MM/dd/yyyy 'at' hh:mm:ss a zzz", "en-US")
            .format(secondsSince1970: ICU4CSetup.date(1999, 4, 13, 10, 42, 28), in: ICU4CSetup.zone)
        #expect(text.hasPrefix("04/13/1999 at 10:42:28 AM "), "\(text)")
    }

    /// The full style of cs gives June and July different names (ICU4C's test then parses them).
    @Test func TestCzechMonths459() throws {
        let formatter = try styles(.full, .full, "cs"), gmt = try zone("GMT")
        let june = formatter.format(secondsSince1970: Double(GregorianCalendar.daysFromCivil(1997, 6, 15) * 86_400), in: gmt)
        let july = formatter.format(secondsSince1970: Double(GregorianCalendar.daysFromCivil(1997, 7, 15) * 86_400), in: gmt)
        #expect(!june.isEmpty && june != july)
        #expect(june.contains("června") && july.contains("července"), "\(june) | \(july)")
    }

    // MARK: cdattst.c

    @Test func TestNarrowQuarters() throws {
        let cases = [("en-US", "QQQQ y", "1st quarter 1970"), ("en-US", "QQQ y", "Q1 1970"), ("en-US", "QQQQQ y", "1 1970"),
                     ("es-MX", "QQQQ y", "1.º trimestre 1970"), ("es-MX", "QQQ y", "T1 1970"), ("es-MX", "QQQQQ y", "1 1970"),
                     ("en-US", "qqqq", "1st quarter"), ("en-US", "qqq", "Q1"), ("en-US", "qqqqq", "1"),
                     ("es-MX", "qqqq", "1.º trimestre"), ("es-MX", "qqq", "T1"), ("es-MX", "qqqqq", "1")]
        let utc = try zone("UTC")
        for (locale, pattern, expected) in cases {
            #expect(try ICU4CSetup.formatter(pattern, locale).format(secondsSince1970: 0, in: utc) == expected, "\(locale) \(pattern)")
        }
    }

    /// The full date with the medium time, in the hour cycle of the locale's region. The cases with the keywords
    /// rg and hours wait for locale keywords.
    @Test func TestHourCycle() throws {
        let cases = [("en-US", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-CA", "Tuesday, March 16, 1943 at 3:45:32\u{202F}p.m."),
                     ("en-GB", "Tuesday, 16 March 1943 at 15:45:32"), ("en-AU", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
                     ("en-CO", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-MX", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM")]
        let losAngeles = try zone("America/Los_Angeles")
        for (locale, expected) in cases {
            let text = try styles(.full, .medium, locale).format(secondsSince1970: -845_601_267.742, in: losAngeles)
            // ICU4C's test writes the space before the day period as an ordinary space in some cases; compare without it.
            func plain(_ s: String) -> String { String(s.map { $0 == "\u{202F}" ? " " : $0 }) }
            #expect(plain(text) == plain(expected), "\(locale): \(text)")
        }
    }

    /// The ISO 8601 calendar has the eras and the month names of the Gregorian calendar.
    @Test func TestBadErasMakesBadMonthNamesBug() throws {
        let cases = [("EEEE MMMM d, y G 'at' h:mm:ss a z", "Monday June 10, 1996 AD at 4:05:00 PM GMT"),
                     ("EEEE MMMM d, y GGGG 'at' h:mm:ss a z", "Monday June 10, 1996 Anno Domini at 4:05:00 PM GMT"),
                     ("EEEE MMMM d, y GGGGG 'at' h:mm:ss a z", "Monday June 10, 1996 A at 4:05:00 PM GMT"),
                     ("EEEE MMMM d, y 'at' h:mm:ss a z", "Monday June 10, 1996 at 4:05:00 PM GMT")]
        let gmt = try zone("GMT")
        for (pattern, expected) in cases {
            #expect(try ICU4CSetup.formatter(pattern, "en-US", calendar: "iso8601").format(secondsSince1970: 834_422_700, in: gmt) == expected, "\(pattern)")
        }
    }

    /// The best pattern for yMMMd in the Japanese calendar of ja writes the first year of Heisei as 元.
    @Test func TestForceGannenNumbering() throws {
        let formatter = try #require(full.dateFormat.formatter(skeleton: "yMMMd", calendarIdentifier: "japanese", among: allCalendars, inLocaleIdentifier: "ja-JP"))
        let text = Array(formatter.format(secondsSince1970: 600_336_000, in: ICU4CSetup.zone))
        #expect(text.count > 2 && text[2] == "\u{5143}", "\(String(text))")
    }

    // MARK: cdtrgtst.c

    @Test func Test714() throws {
        #expect(try styles(nil, .medium, "en-US-CA").format(secondsSince1970: 978_103_543, in: ICU4CSetup.zone) == "7:25:43\u{202F}AM")
    }

    /// The letters G, E, e, c, w, Y, H, s, S on 2 July 2008, 05:00:01.979 in PST (daylight time).
    @Test func Test_GEec() throws {
        let cases = [("dd MMM yyyy GGG", "02 Jul 2008 AD"), ("dd MMM yyyy GGGGG", "02 Jul 2008 A"), ("e dd MMM yyyy", "4 02 Jul 2008"),
                     ("ee dd MMM yyyy", "04 02 Jul 2008"), ("c dd MMM yyyy", "4 02 Jul 2008"), ("cc dd MMM yyyy", "4 02 Jul 2008"),
                     ("eee dd MMM yyyy", "Wed 02 Jul 2008"), ("EEE dd MMM yyyy", "Wed 02 Jul 2008"), ("EE dd MMM yyyy", "Wed 02 Jul 2008"),
                     ("eeee dd MMM yyyy", "Wednesday 02 Jul 2008"), ("eeeee dd MMM yyyy", "W 02 Jul 2008"), ("e ww YYYY", "4 27 2008"),
                     ("c ww YYYY", "4 27 2008"), ("HH:mm:ss", "05:00:01"), ("ss.S", "01.9"), ("ss.SS", "01.97")]
        let pst = try zone("PST")
        for (pattern, expected) in cases {
            #expect(try ICU4CSetup.formatter(pattern, "en").format(secondsSince1970: 1_215_000_001.979, in: pst) == expected, "\(pattern)")
        }
    }
}

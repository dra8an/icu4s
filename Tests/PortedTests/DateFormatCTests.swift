// ICU4C's C tests of the date format (icu4c/source/test/cintltst): cdtdptst.c, cdattst.c and cdtrgtst.c, the tests
// and parts of tests that format. What is not here is in Verification/icu4c-tests.md.

import Foundation
import Testing
import DataKit
@testable import Core
@testable import DatePatterns
import RelativeDateStyles
import TestSupport

@Suite struct DateFormatCTests {
    func zone(_ identifier: String) throws -> TimeZoneRules { try #require(full.timeZones.zone(identifier: identifier), "\(identifier)") }

    func styles(_ date: DateStyle?, _ time: DateStyle?, _ locale: String, calendar: String = "gregorian") throws -> DatePatternFormatter {
        try #require(full.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
    }

    // MARK: cdtdptst.c

    @Test func TestQuotePattern161() throws {
        let text = try TestSetup.formatter("MM/dd/yyyy 'at' hh:mm:ss a zzz", "en-US")
            .format(secondsSince1970: TestSetup.date(1999, 4, 13, 10, 42, 28), in: TestSetup.zone)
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
            #expect(try TestSetup.formatter(pattern, locale).format(secondsSince1970: 0, in: utc) == expected, "\(locale) \(pattern)")
        }
    }

    /// The full date with the medium time, in the hour cycle of the locale's region. The cases with the keywords
    /// rg and hours wait for locale keywords.
    @Test func TestHourCycle() throws {
        let cases = [("en-US", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-CA", "Tuesday, March 16, 1943 at 3:45:32\u{202F}p.m."),
                     ("en-GB", "Tuesday, 16 March 1943 at 15:45:32"), ("en-AU", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
                     ("en-CO", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en-MX", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"),
                     // The keywords rg (B11d) and hc (B11b).
                     ("en_US@rg=GBzzzz", "Tuesday, March 16, 1943 at 15:45:32"), ("en_US@rg=CAzzzz", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"),
                     ("en_CA@rg=USzzzz", "Tuesday, March 16, 1943 at 3:45:32\u{202F}p.m."), ("en_GB@rg=USzzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
                     ("en_GB@rg=CAzzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"), ("en_GB@rg=AUzzzz", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
                     ("en_US@hours=h23", "Tuesday, March 16, 1943 at 15:45:32"), ("en_GB@hours=h12", "Tuesday, 16 March 1943 at 3:45:32\u{202F}pm"),
                     ("en_US@rg=GBzzzz;hours=h12", "Tuesday, March 16, 1943 at 3:45:32\u{202F}PM"), ("en_GB@rg=USzzzz;hours=h23", "Tuesday, 16 March 1943 at 15:45:32")]
        let losAngeles = try zone("America/Los_Angeles")
        for (locale, expected) in cases {
            let text = try styles(.full, .medium, locale).format(secondsSince1970: -845_601_267.742, in: losAngeles)
            // ICU4C's test writes the space before the day period as an ordinary space in some cases; compare without it.
            func plain(_ s: String) -> String { String(s.map { $0 == "\u{202F}" ? " " : $0 }) }
            #expect(plain(text) == plain(expected), "\(locale): \(text)")
        }
    }

    /// TestContext: the best pattern of "yMMMM" (fr "MMMM y", cs "LLLL y") with each capitalization, and the relative
    /// long date ("today", "yesterday") with each one. The middle of a sentence is no capitalization.
    @Test func TestContext() throws {
        let gmt = try zone("GMT")
        let cases: [(String, DateCapitalization, String)] = [
            ("fr", .none, "juillet 2008"), ("fr", .beginningOfSentence, "Juillet 2008"), ("fr", .uiListOrMenu, "juillet 2008"), ("fr", .standalone, "Juillet 2008"),
            ("cs", .none, "\u{10D}ervenec 2008"), ("cs", .beginningOfSentence, "\u{10C}ervenec 2008"), ("cs", .uiListOrMenu, "\u{10C}ervenec 2008"),
            ("cs", .standalone, "\u{10D}ervenec 2008"),
        ]
        for (locale, context, expected) in cases {
            var formatter = try #require(full.dateFormat.formatter(skeleton: "yMMMM", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            formatter.capitalization = context
            #expect(formatter.format(secondsSince1970: 1_215_000_000, in: gmt) == expected, "\(locale) \(context)")
        }
        let tables = RelativeDateStyleFormat(names: full.dateFormat.names, patterns: full.dateFormat.patterns, numbers: full.dateFormat.numbers,
                                                relative: full.relativeDateFormat.relative, regions: full.dateFormat.regions, locales: full.dateFormat.locales)
        let relative: [(String, DateCapitalization, String, String)] = [
            ("en", .none, "today", "yesterday"), ("en", .beginningOfSentence, "Today", "Yesterday"), ("en", .uiListOrMenu, "Today", "Yesterday"),
            ("en", .standalone, "Today", "Yesterday"),
            ("nb", .none, "i dag", "i går"), ("nb", .beginningOfSentence, "I dag", "I går"), ("nb", .uiListOrMenu, "i dag", "i går"), ("nb", .standalone, "I dag", "I går"),
        ]
        let now = 1_763_000_000.0
        for (locale, context, today, yesterday) in relative {
            let formatter = try #require(tables.formatter(date: .long, capitalization: context, among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(formatter.format(secondsSince1970: now, in: gmt, now: now) == today, "\(locale) \(context)")
            #expect(formatter.format(secondsSince1970: now - 86_400, in: gmt, now: now) == yesterday, "\(locale) \(context)")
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
            #expect(try TestSetup.formatter(pattern, "en-US", calendar: "iso8601").format(secondsSince1970: 834_422_700, in: gmt) == expected, "\(pattern)")
        }
    }

    /// The best pattern for yMMMd in the Japanese calendar of ja writes the first year of Heisei as 元.
    @Test func TestForceGannenNumbering() throws {
        let formatter = try #require(full.dateFormat.formatter(skeleton: "yMMMd", calendarIdentifier: "japanese", among: allCalendars, inLocaleIdentifier: "ja-JP"))
        let text = Array(formatter.format(secondsSince1970: 600_336_000, in: TestSetup.zone))
        #expect(text.count > 2 && text[2] == "\u{5143}", "\(String(text))")
    }

    // MARK: cdtrgtst.c

    @Test func Test714() throws {
        #expect(try styles(nil, .medium, "en-US-CA").format(secondsSince1970: 978_103_543, in: TestSetup.zone) == "7:25:43\u{202F}AM")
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
            #expect(try TestSetup.formatter(pattern, "en").format(secondsSince1970: 1_215_000_001.979, in: pst) == expected, "\(pattern)")
        }
    }

    /// The day of the month as an ordinal ("1st", "1er") through the skeleton yMMMddd, in GMT.
    @Test func TestDayNames() throws {
        let cases: [(String, String, Int, Int, Int, String)] = [
            ("en", "yMMMddd", 2026, 1, 1, "Jan 1st, 2026"), ("en", "yMMMddd", 2026, 1, 2, "Jan 2nd, 2026"), ("en", "yMMMddd", 2026, 1, 3, "Jan 3rd, 2026"),
            ("en", "yMMMddd", 2026, 1, 4, "Jan 4th, 2026"), ("en", "yMMMddd", 2026, 1, 5, "Jan 5th, 2026"), ("en", "yMMMddd", 2026, 1, 7, "Jan 7th, 2026"),
            ("en", "yMMMddd", 2026, 1, 9, "Jan 9th, 2026"), ("en", "yMMMddd", 2026, 1, 11, "Jan 11th, 2026"), ("en", "yMMMddd", 2026, 1, 12, "Jan 12th, 2026"),
            ("en", "yMMMddd", 2026, 1, 13, "Jan 13th, 2026"), ("en", "yMMMddd", 2026, 1, 21, "Jan 21st, 2026"), ("en", "yMMMddd", 2026, 1, 22, "Jan 22nd, 2026"),
            ("en", "yMMMddd", 2026, 1, 23, "Jan 23rd, 2026"), ("en", "yMMMddd", 2026, 1, 30, "Jan 30th, 2026"), ("en", "yMMMddd", 2026, 1, 31, "Jan 31st, 2026"),
            ("fr", "yMMMddd", 2026, 4, 1, "1er avr. 2026"), ("fr", "yMMMddd", 2026, 4, 2, "2 avr. 2026"), ("fr", "yMMMddd", 2026, 4, 3, "3 avr. 2026"),
            ("fr", "yMMMddd", 2026, 4, 5, "5 avr. 2026"), ("fr", "yMMMddd", 2026, 4, 10, "10 avr. 2026"), ("fr", "yMMMddd", 2026, 4, 11, "11 avr. 2026"),
            ("fr", "yMMMddd", 2026, 4, 21, "21 avr. 2026"),
        ]
        let gmt = try zone("GMT")
        for (locale, skeleton, year, month, day, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(formatter.format(secondsSince1970: Double(GregorianCalendar.daysFromCivil(year, month, day) * 86_400), in: gmt) == expected, "\(locale) \(day)")
        }
    }

    /// Times from 1,000 to 1e30 milliseconds, by logarithmic halves to a depth of 8, in the long date and time of
    /// en_US: each gives a text of 4 characters or more. ICU4C pins a time beyond its range (about 5.8 million years)
    /// to the end of it, and so does the library.
    @Test func TestExtremeDates() throws {
        let formatter = try styles(.long, .long, "en-US")
        var count = 0
        func check(_ small: Double, _ large: Double, _ depth: Int) {
            guard depth < 8 else { return }
            let middle = exp((log(small) + log(large)) / 2)
            #expect(formatter.format(secondsSince1970: middle / 1000, in: TestSetup.zone).count >= 4, "\(middle)")
            count += 1
            check(small, middle, depth + 1)
            check(middle, large, depth + 1)
        }
        check(1000, 1e30, 0)
        #expect(count == 255)
        let gmt = try zone("GMT")
        let end = try TestSetup.formatter("G y MMM d HH:mm:ss.SSS E", "en")
        #expect(end.format(secondsSince1970: 1e27, in: gmt) == "AD 5828963 Dec 20 00:00:00.000 Tue")
        #expect(end.format(secondsSince1970: -1e27, in: gmt) == "BC 5838270 Sep 20 00:00:00.000 Sun")
    }

    /// A formatter opens for every identifier and every pair of date and time styles.
    @Test func TestAllLocales() {
        var missing: [String] = []
        for identifier in LoadedData.full.data.locales.locales {
            for date in DateStyle.allCases {
                for time in DateStyle.allCases where full.dateFormat.formatter(date: date, time: time, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(identifier)) == nil {
                    missing.append("\(identifier) \(date) \(time)")
                }
            }
        }
        #expect(missing.isEmpty && LoadedData.full.data.locales.locales.count > 900, "\(missing.prefix(5))")
    }
}


/// cdattst.c TestDateFormat, the formats (udat_open takes the time style first): en-US short and short, fr-FR
/// medium date and full time, it-IT medium and medium, in America/Los_Angeles. Not here: parsing, the setters.
@Suite struct DateFormatOpenCTests {
    @Test func TestDateFormat() throws {
        let date = 837_039_928.046
        let cases: [(String, DateStyle, DateStyle, String)] = [
            ("en-US", .short, .short, "7/10/96, 4:05\u{202F}PM"),
            ("fr-FR", .medium, .full, "10 juil. 1996, 16:05:28 heure d’été du Pacifique nord-américain"),
            ("it-IT", .medium, .medium, "10 lug 1996, 16:05:28"),
        ]
        for (locale, dateStyle, timeStyle, expected) in cases {
            let formatter = try #require(full.dateFormat.formatter(date: dateStyle, time: timeStyle, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(formatter.format(secondsSince1970: date, in: TestSetup.zone) == expected, "\(locale)")
        }
    }
}

/// cdattst.c TestSymbols, the counts and the names that it reads (udat_countSymbols, udat_getSymbols). ICU4C's list of
/// days has an empty item 0; here Sunday is 0. The cyclic years of the Chinese calendar are read through the pattern
/// letter U. Not here: the names that the test sets, the zodiac names (the data keeps only the cyclic years that U
/// uses), and the localized pattern letters.
@Suite struct DateSymbolsCTests {
    func names(_ locale: String, _ calendar: String = "gregorian") throws -> CalendarNames {
        try #require(full.dateNames.names(forCalendarIdentifier: calendar, inLocaleIdentifier: LocaleForm.bcp47(locale)))
    }

    @Test func TestSymbols() throws {
        let en = try names("en-US"), fr = try names("fr-FR"), esMX = try names("es-MX"), th = try names("th")
        #expect(en.eras().count == 2 && en.months().count == 12 && en.months(.abbreviated).count == 12)
        #expect(en.weekdays().count == 7 && en.weekdays(.abbreviated).count == 7 && en.weekdays(.short).count == 7)
        #expect(en.dayPeriods().count == 2 && en.quarters().count == 4 && en.quarters(.abbreviated).count == 4)
        #expect(fr.weekdays()[0] == "dimanche" && en.weekdays()[0] == "Sunday")
        #expect(fr.weekdays(.abbreviated)[6] == "sam." && fr.weekdays(.short)[6] == "sa" && en.weekdays(.abbreviated)[6] == "Sat")
        #expect(en.months()[11] == "December" && en.months()[0] == "January")
        #expect(fr.eras().first { $0.era == 0 }?.name == "av. J.-C.")
        #expect(en.dayPeriods() == ["AM", "PM"] && en.dayPeriods(.narrow) == ["a", "p"])
        #expect(fr.months(.abbreviated)[0] == "janv." && en.months(.abbreviated)[11] == "Dec")
        #expect(fr.quarters()[0] == "1er trimestre" && en.quarters()[3] == "4th quarter")
        #expect(fr.quarters(.abbreviated)[1] == "T2" && en.quarters(.abbreviated)[2] == "Q3")
        #expect(esMX.quarters(.narrow, context: .standalone)[1] == "2" && en.quarters(.narrow)[2] == "3")
        #expect(th.dayPeriods(.wide) == ["ก่อนเที่ยง", "หลังเที่ยง"])
        // The cyclic years: 1984 is the first of the 60 (甲子), 1983 the last (癸亥); the narrow form is the same.
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        for (pattern, year, expected) in [("U", 1984, "甲子"), ("UUUUU", 1983, "癸亥")] {
            let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "chinese", among: allCalendars, inLocaleIdentifier: "zh"))
            #expect(formatter.format(secondsSince1970: TestSetup.date(year, 6, 1), in: gmt) == expected, "\(pattern)")
        }
    }
}

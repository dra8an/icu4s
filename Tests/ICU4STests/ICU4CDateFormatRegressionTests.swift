// ICU4C's regression tests of the date format (icu4c/source/test/intltest/dtfmrgts.cpp), the ones that format.
// Each test has the name of the test of ICU4C, with its cases and its expected values. ICU4C's tests run in the
// locale en_US and the zone of the United States at the Pacific (ICU4CSetup.zone). The tests that parse, and the
// parts of tests about field positions, copies of format objects and TimeZoneFormat objects, are not here; the
// row of dtfmrgts.cpp in Verification/icu4c-tests.md lists them.

import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct ICU4CDateFormatRegressionTests {
    func styles(_ date: ICUDateStyle?, _ time: ICUDateStyle?, _ locale: String) -> ICUDateFormatter {
        full.dateFormat.formatter(date: date, time: time, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale)!
    }

    /// The short date and time of en_US.
    @Test func Test4052408() {
        let text = styles(.short, .short, "en-US").format(secondsSince1970: ICU4CSetup.date(1997, 5, 3, 8, 55), in: ICU4CSetup.zone)
        #expect(text == "5/3/97, 8:55\u{202F}AM")
    }

    /// "z" gives a zone name that is not empty.
    @Test func Test4101483() throws {
        let text = try ICU4CSetup.formatter("z", "en-US").format(secondsSince1970: 9_234_567.890, in: ICU4CSetup.zone)
        #expect(!text.isEmpty)
    }

    /// "MMMM" of April 1997 begins as the month in the default form of a date ("Tue Apr 01 ...").
    @Test func Test4103340() throws {
        let text = try ICU4CSetup.formatter("MMMM", "en-US").format(secondsSince1970: ICU4CSetup.date(1997, 4, 1, 1, 1, 1), in: ICU4CSetup.zone)
        #expect(text.hasPrefix("Ap"))
    }

    /// Quotes in a pattern.
    @Test func Test4151631() throws {
        let formatter = try ICU4CSetup.formatter("'TO_DATE('''dd'-'MM'-'yyyy HH:mm:ss''' , ''DD-MM-YYYY HH:MI:SS'')'", "en-US")
        #expect(formatter.format(secondsSince1970: ICU4CSetup.date(1998, 6, 30, 13, 30), in: ICU4CSetup.zone)
                == "TO_DATE('30-06-1998 13:30:00' , 'DD-MM-YYYY HH:MI:SS')")
    }

    /// The offset of Newfoundland on 14 February 2007.
    @Test func Test5554() throws {
        let zone = try #require(full.timeZones.zone(identifier: "Canada/Newfoundland"))
        let text = try ICU4CSetup.formatter("Z", "en-US").format(secondsSince1970: ICU4CSetup.date(2007, 2, 14, 12, in: zone), in: zone)
        #expect(text == "-0330")
    }

    /// The medium time of en_US.
    @Test func Test714() {
        #expect(styles(nil, .medium, "en-US").format(secondsSince1970: 978_103_543, in: ICU4CSetup.zone) == "7:25:43\u{202F}AM")
    }

    /// "VVVV" in de_DE: a formatter and a copy of it give the same text.
    @Test func Test9237() throws {
        let formatter = try ICU4CSetup.formatter("VVVV", "de-DE"), copy = formatter
        let text = formatter.format(secondsSince1970: 0, in: ICU4CSetup.zone)
        #expect(!text.isEmpty && copy.format(secondsSince1970: 0, in: ICU4CSetup.zone) == text)
    }

    /// The skeleton "y" in Thai with the Gregorian calendar: "1970", not the Buddhist year.
    @Test func Test12902_yWithGregoCalInThaiLoc() throws {
        let gmt = try #require(full.timeZones.zone(identifier: "GMT"))
        for locale in ["th", "th-u-ca-gregory"] {
            let formatter = try #require(full.dateFormat.formatter(skeleton: "y", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(formatter.format(secondsSince1970: 43_200, in: gmt) == "1970", "\(locale)")
        }
    }

    /// The short date of en and of tg.
    @Test func TestT13380() {
        for locale in ["en", "tg"] { #expect(!styles(.short, nil, locale).format(secondsSince1970: 0, in: ICU4CSetup.zone).isEmpty, "\(locale)") }
    }

    /// The week of the month (WW) with weeks from Sunday and a first week of one day: en_US has this rule.
    @Test func Test1684() throws {
        let formatter = try ICU4CSetup.formatter("yyyy MM WW EEE", "en-US")
        let cases: [(Int, Int, Int, String)] = [
            (2001, 8, 6, "2001 08 02 Mon"), (2001, 8, 7, "2001 08 02 Tue"), (2001, 8, 5, "2001 08 02 Sun"), (2001, 8, 6, "2001 08 02 Mon"),
            (2001, 8, 7, "2001 08 02 Tue"), (2001, 8, 5, "2001 08 02 Sun"), (2001, 7, 30, "2001 07 05 Mon"), (2001, 7, 31, "2001 07 05 Tue"),
            (2001, 7, 29, "2001 07 05 Sun"), (2001, 12, 31, "2001 12 06 Mon"), (2002, 1, 1, "2002 01 01 Tue"), (2002, 1, 2, "2002 01 01 Wed"),
            (2002, 1, 3, "2002 01 01 Thu"), (2002, 1, 4, "2002 01 01 Fri"), (2002, 1, 5, "2002 01 01 Sat"), (2001, 12, 30, "2001 12 06 Sun"),
        ]
        for (year, month, day, expected) in cases {
            #expect(formatter.format(secondsSince1970: ICU4CSetup.date(year, month, day), in: ICU4CSetup.zone) == expected, "\(year)-\(month)-\(day)")
        }
    }

    /// de_DE in the zone EST: the short date, and the long date with the long time (ICU4C's test checks nothing more).
    @Test func Test4065240() throws {
        let est = try #require(full.timeZones.zone(identifier: "EST"))
        let day = ICU4CSetup.date(1998, 1, 1, in: est)
        #expect(!styles(.short, nil, "de-DE").format(secondsSince1970: day, in: est).isEmpty)
        #expect(!styles(.long, .long, "de-DE").format(secondsSince1970: day, in: est).isEmpty)
    }
}

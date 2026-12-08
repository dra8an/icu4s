// ICU4C's tests of strict date parsing (overnight T22, decision 229): SimpleDateFormat with setLenient(false), here
// with the 4 leniencies off (decision 219). As there, a parse passes when it reads the whole text.

import Testing
@testable import DatePatterns
@testable import DatePatternParsing
import TestSupport

private func parser(_ pattern: String, _ locale: String) throws -> (DatePatternFormatter, DatePatternParser) {
    let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
    return (formatter, DatePatternParser(formatter, twoDigitYearStart: nil))
}

@Suite struct DateFormatParseTests {
    /// dtfmrgts.cpp Test4210209: "MMM d, yyyy" in en-US reads 29 February 2000 strictly.
    @Test func Test4210209() throws {
        let (formatter, parse) = try parser("MMM d, yyyy", "en-US")
        let february29: Double = 951_782_400
        let text = formatter.format(secondsSince1970: february29, offsetFromUTC: 0)
        #expect(text == "Feb 29, 2000")
        #expect(parse.parse(text) == february29)
    }

    /// dtfmttst.cpp TestNumberAsStringParsing, its strict rows: a month written as a number where the pattern has a
    /// name fails; the others read, and the date written again is the text. Its row "yyyy. MMMMM d." in ko reads the
    /// narrow month through the other widths (MULTIPLE_PATTERNS_FOR_MATCH, which setLenient(false) leaves on): with the
    /// 4 leniencies off it fails, not applicable by design (decision 219).
    @Test func TestNumberAsStringParsing() throws {
        let cases: [(String, Bool, String, String)] = [
            ("und", true, "y MMMM d HH:mm:ss", "2009 7 14 08:43:57"),
            ("en", false, "MMM d, y", "Jul 14, 2009"),
            ("en", true, "MMM d, y", "7 14, 2009"),
            ("ja", false, "yyyy/MM/dd", "2009/07/14"),
            ("ja", false, "y\u{5E74}M\u{6708}d\u{65E5}", "2009\u{5E74}7\u{6708}14\u{65E5}"),
            ("ja", false, "y\u{5E74}MMMd\u{65E5}", "2009\u{5E74}7\u{6708}14\u{65E5}"),
            ("ko", false, "yyyy. M. d.", "2009. 7. 14."),
            ("ko", false, "y\u{B144} M\u{C6D4} d\u{C77C}", "2009\u{B144} 7\u{C6D4} 14\u{C77C}"),
            ("ko", false, "y\u{B144} MMM d\u{C77C}", "2009\u{B144} 7\u{C6D4} 14\u{C77C}"),
        ]
        for (locale, fails, pattern, text) in cases {
            let (formatter, parse) = try parser(pattern, locale)
            let seconds = parse.parse(text)
            if fails {
                #expect(seconds == nil, "\(locale) \(pattern) \(text)")
            } else {
                let read = try #require(seconds, "\(locale) \(pattern) \(text)")
                #expect(formatter.format(secondsSince1970: read, offsetFromUTC: 0) == text, "\(locale) \(pattern)")
            }
        }
        let (_, korean) = try parser("yyyy. MMMMM d.", "ko")
        #expect(korean.parse("2009. 7\u{C6D4} 14.") == nil)
    }

    /// incaltst.cpp TestJapanese3860 (overnight T27): a Japanese date without an era is in the current era. "1/5/9" of
    /// "y/M/d" in ja-JP is Reiwa 1, 5 May 9 (2019-05-09), as ICU4C reads it, strictly or not (checked with ICU4C 80).
    /// Its second part, "1" of "y" (ICU4C: the first day of the era, 2019-05-01), is not applicable by design: a pattern
    /// with no month and day gives no date (decision 219).
    @Test func TestJapanese3860() throws {
        let formatter = try #require(full.dateFormat.formatter(pattern: "y/M/d", calendarIdentifier: "japanese", among: allCalendars, inLocaleIdentifier: "ja-JP"))
        let parse = DatePatternParser(formatter, twoDigitYearStart: nil)
        #expect(parse.parse("1/5/9") == 1_557_360_000)
        #expect(formatter.format(secondsSince1970: 1_557_360_000, offsetFromUTC: 0) == "1/5/9")
        let yearOnly = try #require(full.dateFormat.formatter(pattern: "y", calendarIdentifier: "japanese", among: allCalendars, inLocaleIdentifier: "ja-JP"))
        #expect(DatePatternParser(yearOnly, twoDigitYearStart: nil).parse("1") == nil)
    }
}

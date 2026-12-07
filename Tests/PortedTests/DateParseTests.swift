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
}

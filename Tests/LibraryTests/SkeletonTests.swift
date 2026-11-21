// Skeletons: the best pattern of a locale for the fields that a skeleton names.

import Foundation
import Testing
@testable import Core
@testable import DatePatterns
import TestSupport

@Suite struct SkeletonTests {
    func pattern(_ skeleton: String, _ locale: String, calendar: String = "gregorian") throws -> String {
        try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)).pattern
    }

    @Test func somePatterns() throws {
        // The order of the fields in a skeleton does not matter. The locale gives the order and the marks.
        #expect(try pattern("yMMMd", "en") == "MMM d, y" && pattern("dMMMy", "en") == "MMM d, y")
        #expect(try pattern("yMMMd", "de") == "d. MMM y" && pattern("yMMMd", "ja") == "y年M月d日")
        #expect(try pattern("yMMMMEEEEd", "fr") == "EEEE d MMMM y")
        // A length that no pattern of the locale has: the nearest pattern, with the length of the skeleton.
        #expect(try pattern("yyyyMMdd", "en") == "MM/dd/yyyy" && pattern("yyMd", "en") == "M/d/yy")
        // "j" is the hour of the locale: 12 hours with am and pm in the United States, 24 hours in Germany.
        #expect(try pattern("jm", "en") == "h:mm\u{202F}a" && pattern("jm", "de") == "HH:mm" && pattern("jm", "en-GB") == "HH:mm")
        #expect(try pattern("Hm", "en") == "HH:mm" && pattern("hm", "de") == "h:mm\u{202F}a")
        // "J" is that hour with no am or pm (ICU4C gives 2 digits here). "C" is the first form that the region allows.
        #expect(try pattern("Jm", "en") == "hh:mm" && pattern("Cm", "zh-Hant") == "Bh:mm")
        // A date and a time: joined by the pattern of the locale.
        #expect(try pattern("yMMMdjm", "en") == "MMM d, y, h:mm\u{202F}a" && pattern("yMMMMdjm", "de") == "d. MMMM y 'um' HH:mm")
        // A fraction of a second, with the decimal mark of the locale.
        #expect(try pattern("jmsSSS", "en") == "h:mm:ss.SSS\u{202F}a" && pattern("jmsSSS", "de") == "HH:mm:ss,SSS")
        // A field that no pattern has is added with its name. CLDR has no pattern to add a day of the year:
        // ICU4C then has a pattern of its own, with marks that show the problem.
        #expect(try pattern("yD", "en") == "y \u{251C}'day of year': D\u{2524}")
        #expect(try pattern("yMMMdjmz", "en") == "MMM d, y, h:mm\u{202F}a z")
        // A skeleton that CLDR has only with plural forms ("week 5 of y"): ICU4C gives an empty pattern.
        #expect(try pattern("yw", "en") == "")
        #expect(try pattern("y", "en") == "y" && pattern("", "en") == "")
    }

    @Test func aFormatter() throws {
        let formatter = try #require(full.dateFormat.formatter(skeleton: "yMMMEdjm", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "de"))
        #expect(formatter.format(secondsSince1970: seconds(2024, 1, 5, 9, 7)) == "Fr., 5. Jan. 2024, 09:07")
        let hebrew = try #require(full.dateFormat.formatter(skeleton: "yMMMMd", calendarIdentifier: "hebrew", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(hebrew.format(secondsSince1970: seconds(2024, 1, 5)) == "24 Tevet 5784")
    }

    @Test func theParts() {
        #expect(PatternGenerator.simpleFormat("{0} ({2}: {1})", ["a", "b", "c"]) == "a (c: b)")
        #expect(PatternGenerator.simpleFormat("{1} '{'x'}' {0}", ["a", "b"]) == "b {x} a")
    }

    /// The best pattern of ICU4C 80 for 97 skeletons in the sample locales, the Gregorian calendar.
    @Test func againstICU4C() throws {
        var same = 0, different: [String: Int] = [:]
        for line in golden("skeletons-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            if try pattern(String(fields[2]), String(fields[0])) == fields[3] { same += 1 } else { different[String(fields[0]), default: 0] += 1 }
        }
        #expect(same == 2816)
        // fr-ML was a known difference until decision 96.
        #expect(different == [:])
    }
}

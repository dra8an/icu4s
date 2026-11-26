// Date intervals against ICU4C 80: Tests/Golden/date-intervals-icu4c.txt is the output of
// Verification/oracle/icu_date_intervals.cpp for en, de, ar and ja (the skeletons of Scripts/verify-icu4c.sh, the
// Gregorian calendar, Los Angeles, the pairs of TestSupport's intervalPairs). The comparison of all identifiers
// and of other calendars is in Scripts/verify-icu4c.sh dates.

import Testing
@testable import Core
@testable import DateIntervals
import TestSupport

@Suite struct DateIntervalTests {
    @Test func againstICU4C() throws {
        let data = LoadedData.full
        let zone = try #require(data.timeZones.zone(identifier: "America/Los_Angeles"))
        var formatters: [String: DateIntervalSkeletonFormatter] = [:]
        var wrong: [String] = [], count = 0
        for line in golden("date-intervals-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + " " + f[1]
            if formatters[key] == nil {
                let cap = f[1].hasPrefix("^")
                formatters[key] = try #require(data.dateIntervalFormat.formatter(skeleton: String(f[1].dropFirst(cap ? 1 : 0)),
                                                                                 capitalization: cap ? .beginningOfSentence : .none,
                                                                                 among: allCalendars, inLocaleIdentifier: f[0]))
            }
            let pair = intervalPairs[Int(f[2])!]
            let text = formatters[key]!.format(fromSecondsSince1970: pair.from / 1000, toSecondsSince1970: pair.to / 1000, in: zone)
            if text != f[3] { wrong.append("\(key) \(f[2]): \(text) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 2288)
    }

    /// Found by the interval monkey (2026-11-25), each as ICU4C 80 writes it: every best pattern of ICU4C's interval
    /// formatter is made from the skeleton as its matcher keeps it (DateFormat::getBestPattern's cache), so "jjjjaaaaa"
    /// has an abbreviated day period and "jjjjja" a narrow one; "OOO" writes nothing; "YY" of a year below 0 has its sign.
    @Test func fromTheMonkey() throws {
        let data = LoadedData.full
        let zone = try #require(data.timeZones.zone(identifier: "America/Los_Angeles"))
        func text(_ locale: String, _ skeleton: String, _ pair: Int) throws -> String {
            let formatter = try #require(data.dateIntervalFormat.formatter(skeleton: skeleton, capitalization: .none, among: allCalendars,
                                                                           inLocaleIdentifier: locale))
            return formatter.format(fromSecondsSince1970: intervalPairs[pair].from / 1000, toSecondsSince1970: intervalPairs[pair].to / 1000, in: zone)
        }
        let cases: [(String, String, Int, String)] = [
            ("en", "jjjjaaaaaeeeeA", 0, "Wednesday, 2\u{202F}AM (second: 7810123)"),
            ("en", "MMMMjjjjjwEEEEEEa", 0, "2 (month: January) at 2\u{202F}a"),
            ("ceb", "DDDeeeeejjbbbbb", 6, "10 M \u{251C}Day Of Year: 010\u{2524}, 2\u{202F}AM\u{2009}\u{2013}\u{2009}13 S \u{251C}Day Of Year: 013\u{2524}, 2\u{202F}AM"),
            ("en", "OOO", 0, ""),
            ("en", "OOOh", 0, "2\u{202F}AM "),
            // The hour letters apart ("kaCC": k, a, CC): the day period's start fell before the text, a trap (MONKEY_SEED=22).
            ("en", "kaCC", 0, "2\u{202F}AM"),
            ("en", "dkkaaaCCCC", 0, "10, 2\u{202F}AM"),
            ("en", "YY", 9, "\u{2019}-01\u{2009}\u{2013}\u{2009}\u{2019}07"),
        ]
        for (locale, skeleton, pair, expected) in cases {
            let result = try text(locale, skeleton, pair)
            #expect(result.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(locale) \(skeleton) \(pair): \(result)")
        }
        // The skeleton as the matcher keeps it (staticGetSkeleton): the last run of each field, in the order of the fields.
        #expect(DateIntervalSkeletonFormatter.matcherSkeleton("jjjjh") == "h")
        #expect(DateIntervalSkeletonFormatter.matcherSkeleton("MMMMjjjjjwEEEEEEa") == "MMMMwEEEEEEjjjjj")
        #expect(DateIntervalSkeletonFormatter.matcherSkeleton("hm") == "hm")
        #expect(DateIntervalSkeletonFormatter.matcherSkeleton("Hma") == "Hm")
        #expect(DateIntervalSkeletonFormatter.matcherSkeleton("aaaahm") == "aaaahm")
    }

    /// The steps of ICU4C that work on patterns, with values worked out from dtitvfmt.cpp.
    @Test func patternSteps() {
        func units(_ text: String) -> [UInt16] { Array(text.utf16) }
        // The first part ends where a letter comes again; quoted text is not a letter.
        #expect(DateIntervalSkeletonFormatter.splitPoint(units("MMM d – d, y")) == 8)
        #expect(DateIntervalSkeletonFormatter.splitPoint(units("h:mm – h:mm a")) == 7)
        // A letter in quotes does not end the first part; the repeated "d" at the end is the second part alone.
        #expect(DateIntervalSkeletonFormatter.splitPoint(units("'d' d – 'd' d")) == 12)
        #expect(DateIntervalSkeletonFormatter.splitPoint(units("y")) == 1)
        // The widths of the input skeleton: "MMMMd" with the pattern of "MMMd".
        #expect(String(decoding: DateIntervalSkeletonFormatter.adjustFieldWidth(units("MMMMd"), units("MMMd"), units("MMM d – d"), 1, suppressDayPeriod: false),
                       as: UTF16.self) == "MMMM d – d")
        // A field is ignored when every field of the pattern is greater.
        #expect(DateIntervalSkeletonFormatter.isFieldUnitIgnored(units("y MMM"), DateIntervalSkeletonFormatter.date))
        #expect(!DateIntervalSkeletonFormatter.isFieldUnitIgnored(units("y MMM d"), DateIntervalSkeletonFormatter.date))
        #expect(DateIntervalSkeletonFormatter.isFieldUnitIgnored(units("'h' y"), DateIntervalSkeletonFormatter.hour))
        // The date and the time letters, and their normalized forms.
        let split = DateIntervalSkeletonFormatter.dateTimeSkeletons(units("yMMMEEEEdhmmv"))
        #expect(String(decoding: split.normalizedDate, as: UTF16.self) == "yMMMEEEEd")
        #expect(String(decoding: split.normalizedTime, as: UTF16.self) == "hmv")
    }
}

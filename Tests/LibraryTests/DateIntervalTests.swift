// Date intervals against ICU4C 80: Tests/Golden/date-intervals-icu4c.txt is the output of
// Verification/oracle/icu_date_intervals.cpp for en, de, ar and ja (the skeletons of Scripts/verify-icu4c.sh, the
// Gregorian calendar, Los Angeles, the pairs of TestSupport's intervalPairs). The comparison of all identifiers
// and of other calendars is in Scripts/verify-icu4c.sh dates.

import Testing
@testable import ICU4S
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

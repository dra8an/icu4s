// The data-driven date format test of ICU4C: icu4c/source/test/intltest/dadrfmt.cpp with testdata/format.txt.
//
// Tests/Golden/format-txt-icu4c.tsv has the cases of format.txt that format a date. The expected text of a
// case is the one of format.txt. ICU4C turned the date of each case into a point in time (Scripts/verify-icu4c.sh),
// because the library has no way from the fields of a calendar to a point in time.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
@testable import Core
@testable import DatePatterns
import RelativeDateStyles
import TestSupport

@Suite struct DataDrivenFormatTests {
    struct Case {
        let test: String, number: Int, locale: String, calendar: String, zone: String, spec: String, millis: Double?, expected: String
        /// A date from the current time: "RELATIVE_ADD:DATE=-1,HOUR_OF_DAY=17,MINUTE=0,SECOND=0", "RELATIVE_MILLIS=0".
        let relative: String?

        init(_ line: Substring) {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            test = fields[0]
            number = Int(fields[1])!
            // "en_US@calendar=gregorian"
            let parts = fields[2].split(separator: "@")
            locale = parts[0].replacingOccurrences(of: "_", with: "-")
            calendar = parts.count > 1 ? String(parts[1].dropFirst("calendar=".count)) : "gregorian"
            // The default zone of ICU4C's tests.
            zone = fields[3].isEmpty ? "America/Los_Angeles" : fields[3]
            spec = fields[4]
            millis = Double(fields[5])
            relative = fields[5].hasPrefix("RELATIVE_") ? fields[5] : nil
            expected = fields[6]
        }

        /// The text that the library gives. nil: the case needs something that the library does not have.
        func text() throws -> String? {
            let zone = try #require(full.timeZones.zone(identifier: zone))
            let now = Date().timeIntervalSince1970
            var seconds: Double
            if let millis {
                seconds = millis / 1000
            } else if let relative, relative.hasPrefix("RELATIVE_MILLIS=") {
                seconds = now + Double(relative.dropFirst("RELATIVE_MILLIS=".count))! / 1000
            } else if let relative, relative.hasPrefix("RELATIVE_ADD:") {
                // The time of now in the zone, with days added and the fields that the case sets.
                var values: [String: Int] = [:]
                for pair in relative.dropFirst("RELATIVE_ADD:".count).split(separator: ",") {
                    let parts = pair.split(separator: "=")
                    values[String(parts[0])] = Int(parts[1])!
                }
                let local = Int(now) + zone.totalOffset(atSecondsSince1970: now)
                var day = Int((Double(local) / 86_400).rounded(.down)), time = local - day * 86_400
                day += values["DATE"] ?? 0
                if let hour = values["HOUR_OF_DAY"] { time = hour * 3600 + (values["MINUTE"] ?? 0) * 60 + (values["SECOND"] ?? 0) }
                let wall = day * 86_400 + time, offset = zone.offset(atLocalSeconds: wall)
                seconds = Double(wall - offset.standard - offset.daylight)
            } else {
                return nil
            }
            // A relative date style: "DATE=RELATIVE_FULL", with or without a time style.
            if spec.contains("RELATIVE_") {
                var date: DateStyle?, time: DateStyle?
                for pair in spec.split(separator: ",") {
                    let parts = pair.split(separator: "=")
                    let style = ["FULL": DateStyle.full, "LONG": .long, "MEDIUM": .medium, "SHORT": .short][String(parts[1]).replacingOccurrences(of: "RELATIVE_", with: "")]
                    if parts[0] == "DATE" { date = style } else { time = style }
                }
                let tables = RelativeDateStyleFormat(names: full.dateFormat.names, patterns: full.dateFormat.patterns, numbers: full.dateFormat.numbers,
                                                        relative: full.relativeDateFormat.relative, regions: full.dateFormat.regions, locales: full.dateFormat.locales)
                let formatter = try #require(tables.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
                return formatter.format(secondsSince1970: seconds, in: zone, now: now)
            }
            let formatter: DatePatternFormatter
            if spec.hasPrefix("PATTERN=") {
                formatter = try #require(full.dateFormat.formatter(pattern: String(spec.dropFirst(8)), calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
            } else {
                // "DATE=SHORT,TIME=LONG"
                var styles: [String: DateStyle] = [:]
                for pair in spec.split(separator: ",") {
                    let parts = pair.split(separator: "=")
                    guard let style = ["FULL": DateStyle.full, "LONG": .long, "MEDIUM": .medium, "SHORT": .short][String(parts[1])] else { return nil }   // relative styles
                    styles[String(parts[0])] = style
                }
                formatter = try #require(full.dateFormat.formatter(date: styles["DATE"], time: styles["TIME"], calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale))
            }
            return formatter.format(secondsSince1970: seconds, in: zone)
        }
    }

    func run(_ test: String, expectedCount: Int, skipped: Int = 0, file: String = "format-txt-icu4c.tsv") throws {
        var done = 0, notDone = 0
        for one in golden(file).map(Case.init) where one.test == test {
            guard let text = try one.text() else { notDone += 1; continue }
            #expect(text == one.expected, "\(test), case \(one.number): \(one.locale) \(one.spec)")
            done += 1
        }
        #expect(done == expectedCount && notDone == skipped)
    }

    @Test func testDateFormatBasic() throws { try run("TestDateFormatBasic", expectedCount: 3) }
    @Test func testYearLengths() throws { try run("TestYearLengths", expectedCount: 25) }
    @Test func testConsistentPivot() throws { try run("TestConsistentPivot", expectedCount: 5) }
    @Test func testHebrew() throws { try run("TestHebrew", expectedCount: 1) }

    /// TestNonGregoFmtParse of dtfmttst.cpp: dates of the Hebrew, Chinese, Japanese and Islamic calendars, given
    /// as fields of the calendar. ICU4C turned them into points in time (Tests/Golden/dtfmttst-fields.tsv).
    @Test func testNonGregoFmtParse() throws { try run("TestNonGregoFmtParse", expectedCount: 16, file: "dtfmttst-fields.tsv") }

    /// The relative styles ("tomorrow", "yesterday, 5:00 PM"), with dates from the current time.
    @Test func testFormatRelative() throws { try run("TestFormatRelative", expectedCount: 19) }
}

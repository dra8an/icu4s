// The date format test of ICU4C: icu4c/source/test/intltest/dtfmttst.cpp.
// Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.
//
// The tests with a data table (the helpers `expect` and `expectFormat` of ICU4C) read their cases from
// Tests/Golden/dtfmttst-tables.tsv, which Verification/dtfmttst_tables.py takes from the C++ file.
// Only the half of a case that formats a date is there: the library does not parse.

import Foundation
import Testing
@testable import ICU4S
import ICU4STestSupport

/// What the tests of ICU4C set up before they run: the zone of the United States at the Pacific.
enum ICU4CSetup {
    static let zone = full.timeZones.zone(identifier: "America/Los_Angeles")!

    /// 1 January 1970 is the day 0. Before 15 October 1582 the date is in the Julian calendar, as in ICU4C.
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Int {
        if (year, month, day) >= (1582, 10, 15) { return GregorianCalendar.daysFromCivil(year, month, day) }
        let a = (14 - month) / 12, y = year + 4800 - a, m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + GregorianCalendar.floorDivide(y, 4).quotient - 32083 - 2_440_588
    }

    /// A time of the clock in a zone, as seconds from 1970 (`date(y, m, d, ...)` of ICU4C's tests; the month is from 1 here).
    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0, in zone: ICUTimeZone = zone) -> Double {
        let wall = self.day(year, month, day) * 86_400 + hour * 3600 + minute * 60 + second
        let offset = zone.offset(atLocalSeconds: wall)
        return Double(wall - offset.standard - offset.daylight)
    }

    /// A date in one of the patterns of the data tables: "yyyy MM dd", "yyyy MM dd HH:mm:ss.SSS", "yyyy MM dd HH:mm zzz".
    static func date(reference text: String) -> Double {
        var parts = text.split(whereSeparator: { " :.".contains($0) }).map(String.init)
        var offset: Int?
        if let last = parts.last, let known = ["PST": -8 * 3600, "PDT": -7 * 3600][last] {
            offset = known
            parts.removeLast()
        }
        let numbers = parts.map { Int($0)! } + [0, 0, 0, 0]
        let wall = day(numbers[0], numbers[1], numbers[2]) * 86_400 + numbers[3] * 3600 + numbers[4] * 60 + numbers[5]
        let millis = parts.count > 6 ? Double(numbers[6]) / 1000 : 0
        if let offset { return Double(wall - offset) + millis }
        let found = zone.offset(atLocalSeconds: wall)
        return Double(wall - found.standard - found.daylight) + millis
    }

    static func formatter(_ pattern: String, _ locale: String, calendar: String = "gregorian") throws -> ICUDateFormatter {
        // "es_MX", "zh@calendar=chinese"
        let parts = locale.split(separator: "@")
        let calendar = parts.count > 1 ? String(parts[1].dropFirst("calendar=".count)) : calendar
        return try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars,
                                                      inLocaleIdentifier: parts[0].replacingOccurrences(of: "_", with: "-")))
    }
}

@Suite struct ICU4CDateFormatTableTests {
    /// The cases of one test of ICU4C: each formats a date with a pattern, in the zone of ICU4C's tests.
    func run(_ test: String, count: Int) throws {
        var done = 0
        for line in golden("dtfmttst-tables.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields[0] == test else { continue }
            let formatter = try ICU4CSetup.formatter(fields[3], fields[1])
            let text = formatter.format(secondsSince1970: ICU4CSetup.date(reference: fields[4]), in: ICU4CSetup.zone)
            #expect(text == fields[5], "\(test), \(fields[1]): \"\(fields[3])\" of \(fields[4])")
            done += 1
        }
        #expect(done == count)
    }

    @Test func testGeneral() throws { try run("TestGeneral", count: 4) }
    @Test func testStandAloneMonths() throws { try run("TestStandAloneMonths", count: 59) }
    @Test func testStandAloneDays() throws { try run("TestStandAloneDays", count: 28) }
    @Test func testShortDays() throws { try run("TestShortDays", count: 10) }
    @Test func testNarrowNames() throws { try run("TestNarrowNames", count: 92) }
    @Test func testEras() throws { try run("TestEras", count: 8) }
    @Test func testQuarters() throws { try run("TestQuarters", count: 18) }
    @Test func testGenericTime() throws { try run("TestGenericTime", count: 20) }
    @Test func testGenericTimeZoneOrder() throws { try run("TestGenericTimeZoneOrder", count: 12) }
}

// ICU4C's data-driven calendar test (intltest/dadrcal.cpp with testdata/calendar.txt), the conversion cases
// (Tests/Golden/calendar-txt-convert.tsv, taken out by Verification/calendar_txt_cases.py). ICU4C sets the fields
// of one calendar, takes the point in time, and reads the fields of the other. The library reads fields from a
// point in time, so both directions are one check here: the point in time of the Gregorian fields has the fields
// of the other calendar. The operation cases (add, roll) are not here: the library has no calendar arithmetic.

import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct ICU4CCalendarDataDrivenTests {
    static let months = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]

    /// "NAME=value,..." as numbers; a month by its name is its number from 0. An empty value is the other set's.
    static func fields(_ text: String, inheriting other: [String: Int] = [:]) -> [String: Int] {
        var out: [String: Int] = [:]
        for item in text.split(separator: ",") {
            let parts = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let value = parts[1]
            out[parts[0]] = value.isEmpty ? other[parts[0]] : months.firstIndex(of: value) ?? Int(value)!
        }
        return out
    }

    @Test func TestCalendarConversion() throws {
        var done = 0
        for line in golden("calendar-txt-convert.tsv") {
            let parts = line.split(separator: "\t").map(String.init)
            let calendar = try #require(allCalendars.first { String(cString: $0.identifier) == parts[0] }, "\(parts[0])")
            let expected = Self.fields(parts[1])
            let gregorian = Self.fields(parts[2], inheriting: expected)
            let year = gregorian["ERA"] == 0 ? 1 - gregorian["YEAR"]! : gregorian["YEAR"]!
            let noon = Double(GregorianCalendar.daysFromCivil(year, gregorian["MONTH"]! + 1, gregorian["DATE"]!) * 86_400 + 43_200)
            let got = try #require(calendar.fields(secondsSince1970: noon, offset: 0))
            var have: [String: Int] = ["ERA": got.era, "YEAR": got.year, "EXTENDED_YEAR": got.relatedYear, "MONTH": got.month - 1, "DATE": got.day,
                                       "IS_LEAP_MONTH": got.isLeapMonth ? 1 : 0]
            have = have.filter { expected[$0.key] != nil }
            #expect(have == expected, "\(line)")
            done += 1
        }
        #expect(done == 27)
    }
}

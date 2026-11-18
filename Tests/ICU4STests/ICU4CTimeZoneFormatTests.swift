// ICU4C's test of time zones in a format (icu4c/source/test/intltest/tzfmttst.cpp), the parts that format.
// ICU4C's TimeZoneFormat styles are pattern letters here: GENERIC_LOCATION VVVV, GENERIC_LONG vvvv, SPECIFIC_LONG
// zzzz, ZONE_ID VV, ZONE_ID_SHORT V, EXEMPLAR_LOCATION VVV. What is not here is in Verification/icu4c-tests.md.

import Testing
@testable import ICU4S
import ICU4STestSupport

@Suite struct ICU4CTimeZoneFormatTests {
    /// The ISO 8601 offsets (X, x, Z) of fixed offsets in milliseconds; ICU4C drops the milliseconds. An offset of
    /// 30 hours gives no text.
    @Test func TestISOFormat() throws {
        let offsets = [0, 999, -59999, 60000, -77777, 1_800_000, -3_600_000, 36_000_000, -37_800_000, -37_845_000, 108_000_000]
        let expected: [[String]?] = [
            ["Z", "Z", "Z", "Z", "Z", "+00", "+0000", "+00:00", "+0000", "+00:00", "+0000"],
            ["Z", "Z", "Z", "Z", "Z", "+00", "+0000", "+00:00", "+0000", "+00:00", "+0000"],
            ["Z", "Z", "Z", "-000059", "-00:00:59", "+00", "+0000", "+00:00", "-000059", "-00:00:59", "-000059"],
            ["+0001", "+0001", "+00:01", "+0001", "+00:01", "+0001", "+0001", "+00:01", "+0001", "+00:01", "+0001"],
            ["-0001", "-0001", "-00:01", "-000117", "-00:01:17", "-0001", "-0001", "-00:01", "-000117", "-00:01:17", "-000117"],
            ["+0030", "+0030", "+00:30", "+0030", "+00:30", "+0030", "+0030", "+00:30", "+0030", "+00:30", "+0030"],
            ["-01", "-0100", "-01:00", "-0100", "-01:00", "-01", "-0100", "-01:00", "-0100", "-01:00", "-0100"],
            ["+10", "+1000", "+10:00", "+1000", "+10:00", "+10", "+1000", "+10:00", "+1000", "+10:00", "+1000"],
            ["-1030", "-1030", "-10:30", "-1030", "-10:30", "-1030", "-1030", "-10:30", "-1030", "-10:30", "-1030"],
            ["-1030", "-1030", "-10:30", "-103045", "-10:30:45", "-1030", "-1030", "-10:30", "-103045", "-10:30:45", "-103045"],
            nil,
        ]
        let patterns = ["X", "XX", "XXX", "XXXX", "XXXXX", "x", "xx", "xxx", "xxxx", "xxxxx", "Z"]
        for (i, offset) in offsets.enumerated() {
            for (j, pattern) in patterns.enumerated() {
                let text = try ICU4CSetup.formatter(pattern, "en-US").format(secondsSince1970: 1_700_000_000, offsetFromUTC: offset / 1000)
                #expect(text == (expected[i]?[j] ?? ""), "\(pattern), \(offset) ms")
            }
        }
    }

    @Test func TestFormat() throws {
        let january = 1_358_208_000.0, july = 1_373_846_400.0   // 15 January and 15 July 2013, 00:00 UTC
        let cases: [(String, String, Double, String, String)] = [
            ("en", "America/Los_Angeles", january, "VVVV", "Los Angeles Time"),
            ("en", "America/Los_Angeles", january, "vvvv", "Pacific Time"),
            ("en", "America/Los_Angeles", january, "zzzz", "Pacific Standard Time"),
            ("en", "America/Los_Angeles", july, "zzzz", "Pacific Daylight Time"),
            ("ja", "America/Los_Angeles", january, "VV", "America/Los_Angeles"),
            ("fr", "America/Los_Angeles", july, "V", "uslax"),
            ("en", "America/Los_Angeles", january, "VVV", "Los Angeles"),
            ("en", "PST8PDT", january, "VVV", "Unknown Location"),
            ("ja", "Asia/Tokyo", january, "vvvv", "\u{65E5}\u{672C}\u{6A19}\u{6E96}\u{6642}"),
        ]
        for (locale, identifier, seconds, pattern, expected) in cases {
            let zone = try #require(full.timeZones.zone(identifier: identifier), "\(identifier)")
            #expect(try ICU4CSetup.formatter(pattern, locale).format(secondsSince1970: seconds, in: zone) == expected, "\(locale) \(identifier) \(pattern)")
        }
    }

    /// A zone that ICU4C does not know, with a fixed offset: its long specific name is the localized GMT format.
    @Test func TestFormatCustomZone() throws {
        let formatter = try ICU4CSetup.formatter("zzzz", "en")
        for (offset, expected) in [(3600, "GMT+01:00"), (-3600, "GMT-01:00"), (5400, "GMT+01:30")] {
            #expect(formatter.format(secondsSince1970: 1_700_000_000, offsetFromUTC: offset) == expected, "\(offset)")
        }
    }

    /// An identifier with letters that are not ASCII is no zone.
    @Test func Test22615NonASCIIID() {
        #expect(full.timeZones.zone(identifier: String(repeating: "\u{00C0}", count: 8)) == nil)
        #expect(full.timeZones.zone(identifier: "\u{00C1}\u{00DF}\u{00C7}") == nil)
    }

    /// A locale that is not one: a formatter still formats (with the data of root).
    @Test func TestBogusLocale() throws {
        let zone = try #require(full.timeZones.zone(identifier: "Europe/Berlin"))
        #expect(!(try ICU4CSetup.formatter("zzzz", "not a lang").format(secondsSince1970: 0, in: zone)).isEmpty)
    }
}

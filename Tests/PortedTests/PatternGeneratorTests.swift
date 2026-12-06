// The tests of ICU4C for the best pattern of a skeleton: icu4c/source/test/intltest/dtptngts.cpp.
// Each test has the name of the test of ICU4C, with its cases and its expected values.
// What is not here, and why, is in Verification/icu4c-tests.md.

import Foundation
import Testing
import DataKit
@testable import Core
@testable import DatePatterns
import TestSupport

@Suite struct PatternGeneratorTests {
    /// The best pattern. `locale` is as in ICU4C: "en_GB@calendar=coptic".
    func best(_ locale: String, _ skeleton: String, _ options: SkeletonOptions = []) throws -> String {
        let parts = locale.split(separator: "@")
        let calendar = parts.count > 1 ? String(parts[1].dropFirst("calendar=".count)) : "gregorian"
        let identifier = parts[0] == "root" ? "und" : parts[0].replacingOccurrences(of: "_", with: "-")
        return try #require(full.dateFormat.formatter(skeleton: skeleton, options: options, calendarIdentifier: calendar, among: allCalendars,
                                                      inLocaleIdentifier: LocaleForm.bcp47(identifier))).pattern
    }

    @Test func testOptions() throws {
        let cases: [(String, String, String, SkeletonOptions)] = [
            ("en", "Hmm", "HH:mm", []), ("en", "HHmm", "HH:mm", []), ("en", "hhmm", "h:mm\u{202F}a", []),
            ("en", "Hmm", "HH:mm", .hourLength), ("en", "HHmm", "HH:mm", .hourLength), ("en", "hhmm", "hh:mm\u{202F}a", .hourLength),
            ("da", "Hmm", "HH.mm", []), ("da", "HHmm", "HH.mm", []), ("da", "hhmm", "h.mm\u{202F}a", []),
            ("da", "Hmm", "H.mm", .hourLength), ("da", "HHmm", "HH.mm", .hourLength), ("da", "hhmm", "hh.mm\u{202F}a", .hourLength),
            ("en", "yyyy", "yyyy", []), ("en", "YYYY", "YYYY", []), ("en", "U", "y", []),
            ("en@calendar=japanese", "yyyy", "y G", []), ("en@calendar=japanese", "YYYY", "Y G", []), ("en@calendar=japanese", "U", "y G", []),
            // The 16 cases of the Chinese calendar are not here: the calendar is open.
        ]
        for (locale, skeleton, expected, options) in cases {
            #expect(try best(locale, skeleton, options) == expected, "\(locale) \(skeleton)")
        }
    }

    @Test func testAllFieldPatterns() throws {
        // The Chinese calendar is not here: the calendar is open.
        let locales = ["root", "root@calendar=japanese", "en", "en@calendar=japanese"]
        let cases: [(Character, [Int], String)] = [
            ("G", [1, 2, 3, 4, 5], "G"),
            ("y", [1, 2, 3, 4], "yU"), ("Y", [1, 2, 3, 4], "Y"), ("u", [1, 2, 3, 4, 5], "yuU"), ("U", [1, 2, 3, 4, 5], "yU"),
            ("Q", [1, 2, 3, 4], "Qq"), ("q", [1, 2, 3, 4], "Qq"),
            ("M", [1, 2, 3, 4, 5], "ML"), ("L", [1, 2, 3, 4, 5], "ML"),
            ("w", [1, 2], "w"), ("W", [1], "W"),
            ("d", [1, 2], "d"), ("D", [1, 2, 3], "D"), ("F", [1], "F"), ("g", [7], "g"),
            ("E", [1, 2, 3, 4, 5, 6], "Eec"), ("e", [1, 2, 3, 4, 5, 6], "Eec"), ("c", [1, 2, 3, 4, 5, 6], "Eec"),
            ("a", [1, 2, 3, 4, 5], "a"), ("b", [1, 2, 3, 4, 5], "b"), ("B", [1, 2, 3, 4, 5], "B"),
            ("h", [1, 2], "hK"), ("H", [1, 2], "Hk"), ("K", [1, 2], "hK"), ("k", [1, 2], "Hk"),
            ("j", [1, 2], "hHKk"), ("J", [1, 2], "hHKk"), ("C", [1, 2], "hHKk"),
            ("m", [1, 2], "m"), ("s", [1, 2], "s"), ("S", [1, 2, 3, 4], "S"), ("A", [8], "A"),
            ("z", [1, 2, 3, 4], "z"), ("Z", [1, 2, 3, 4, 5], "Z"), ("O", [1, 4], "O"), ("v", [1, 4], "v"), ("V", [1, 2, 3, 4], "V"),
            ("X", [1, 2, 3, 4, 5], "X"), ("x", [1, 2, 3, 4, 5], "x"),
        ]
        for locale in locales {
            for (letter, lengths, oneOf) in cases {
                for length in lengths {
                    let skeleton = String(repeating: letter, count: length)
                    let pattern = try best(locale, skeleton)
                    #expect(!pattern.isEmpty, "\(locale) \(skeleton)")
                    // The pattern has one of the letters, outside of quotes.
                    var quoted = false, found = false
                    for character in pattern {
                        if character == "'" { quoted.toggle() } else if !quoted, oneOf.contains(character) { found = true }
                    }
                    #expect(found, "\(locale) \(skeleton): \(pattern)")
                }
            }
        }
    }

    @Test func testC() throws {
        let cases = [
            ("zh-Hant-TW", "Cm", "Bh:mm"), ("zh-Hant-TW", "CCm", "Bhh:mm"), ("zh-Hant-TW", "CCCm", "BBBBh:mm"), ("zh-Hant-TW", "CCCCm", "BBBBhh:mm"),
            ("zh-Hant-TW", "CCCCCm", "BBBBBh:mm"), ("zh-Hant-TW", "CCCCCCm", "BBBBBhh:mm"),
            ("de", "Cm", "HH:mm"), ("de", "CCm", "HH:mm"), ("de", "CCCm", "HH:mm"), ("de", "CCCCm", "HH:mm"),
            ("en", "Cm", "h:mm\u{202F}a"), ("en", "CCm", "hh:mm\u{202F}a"), ("en", "CCCm", "h:mm\u{202F}aaaa"), ("en", "CCCCm", "hh:mm\u{202F}aaaa"),
            ("en", "CCCCCm", "h:mm\u{202F}aaaaa"), ("en", "CCCCCCm", "hh:mm\u{202F}aaaaa"),
            ("gu-IN", "Cm", "h:mm B"), ("fi", "Cm", "H.mm"),
            // Not here: "en-BN" and "und-IN". The data has no such locales, and the hour cycle of a region
            // is stored with the locales of the data (Verification/icu4c-tests.md).
        ]
        for (locale, skeleton, expected) in cases {
            #expect(try best(locale, skeleton, .hourLength) == expected, "\(locale) \(skeleton)")
        }
    }

    @Test func testSkeletonsWithDayPeriods() {
        var generator = PatternGenerator()
        for pattern in ["a", "H", "m", "s", "h a", "B h"] { generator.addPattern(pattern, override: true) }
        let cases = [
            ("H", "H"), ("HH", "HH"), ("aH", "H"), ("aHH", "HH"), ("BH", "H"), ("BHH", "HH"), ("BBBBH", "H"),
            ("h", "h a"), ("hh", "hh a"), ("ah", "h a"), ("ahh", "hh a"), ("aaaah", "h aaaa"), ("aaaahh", "hh aaaa"),
            ("bh", "h b"), ("bhh", "hh b"), ("bbbbh", "h bbbb"),
            ("Bh", "B h"), ("Bhh", "B hh"), ("BBBBh", "BBBB h"), ("BBBBhh", "BBBB hh"),
            ("a", "a"), ("aaaaa", "aaaaa"), ("b", "b"), ("bbbb", "bbbb"), ("B", "B"), ("BBBB", "BBBB"),
        ]
        for (skeleton, expected) in cases {
            #expect(generator.bestPattern(skeleton, options: .hourLength) == expected, "\(skeleton)")
        }
    }

    @Test func testBestPattern() throws {
        let cases = [
            ("en_US", "E", "ccc"), ("en_US", "c", "c"), ("en_US", "e", "c"), ("en_US", "EE", "ccc"), ("en_US", "cc", "cc"), ("en_US", "ee", "cc"),
            ("en_US", "EEE", "ccc"), ("en_US", "ccc", "ccc"), ("en_US", "eee", "ccc"),
            ("en_US", "yMEd", "EEE, M/d/y"), ("en_US", "yMcd", "e, M/d/y"), ("en_US", "yMed", "e, M/d/y"),
            ("en_US", "yMMEEdd", "EEE, MM/dd/y"), ("en_US", "yMMccdd", "ee, MM/dd/y"), ("en_US", "yMMeedd", "ee, MM/dd/y"),
            ("en_US", "yMMMEd", "EEE, MMM d, y"), ("en_US", "yMMMcccd", "EEE, MMM d, y"), ("en_US", "yMMMeeed", "EEE, MMM d, y"),
            ("en_US", "yMMMMEEEEd", "EEEE, MMMM d, y"), ("en_US", "yMMMMccccd", "EEEE, MMMM d, y"), ("en_US", "yMMMMeeeed", "EEEE, MMMM d, y"),
            ("en_GB", "yMd", "dd/MM/y"), ("en_GB@calendar=coptic", "yMd", "dd/MM/y GGGGG"), ("en_GB@calendar=japanese", "yMd", "d/M/y GGGGG"),
            ("en_GB@calendar=buddhist", "yMd", "dd/MM/y GGGGG"), ("sv_SE", "yMd", "y-MM-dd"),
            ("ckb_IR", "mmSSS", "mm:ss\u{066B}SSS"), ("ckb_IR", "BSSS", "SSS \u{251C}'Dayperiod': B\u{2524}"),
            ("en", "yMMMd", "MMM d, y"), ("en", "yMMMddd", "MMM ddd, y"), ("en", "yMMMEd", "EEE, MMM d, y"), ("en", "yMMMEddd", "EEE, MMM ddd, y"),
            ("en", "MMMd", "MMM d"), ("en", "MMMddd", "MMM ddd"), ("en", "MMMMddd", "MMMM ddd"), ("en", "MMMMEddd", "EEE, MMMM ddd"),
            ("fr", "yMMMd", "d MMM y"), ("fr", "yMMMddd", "ddd MMM y"), ("fr", "MMMd", "d MMM"), ("fr", "MMMddd", "ddd MMM"),
            ("de", "MMMd", "d. MMM"), ("de", "MMMdd", "dd. MMM"),
        ]
        for (locale, skeleton, expected) in cases {
            #expect(try best(locale, skeleton) == expected, "\(locale) \(skeleton)")
        }
    }

    @Test func testISO8601() throws {
        for locale in ["de-AT", "de-CH"] {
            let formatter = try #require(full.dateFormat.formatter(skeleton: "jms", calendarIdentifier: "iso8601", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(!formatter.pattern.contains("\u{251C}") && !formatter.pattern.contains("Minute"))
            let medium = try #require(full.dateFormat.formatter(date: nil, time: .medium, calendarIdentifier: "iso8601", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            let text = medium.format(secondsSince1970: 1_700_000_000)
            #expect(!text.contains("\u{251C}") && !text.contains("Minute"))
        }
    }

    @Test func testAlphabeticSubstitution23114() {
        var generator = PatternGenerator()
        for (pattern, skeleton) in [("y G", "Gy"), ("M/d/y G", "GyMd"), ("MMM y G", "GyMMM"), ("MMM d, y G", "GyMMMd"), ("EEE, MMM d, y G", "GyMMMEd")] {
            generator.addPattern(pattern, skeleton: skeleton, override: true)
        }
        // An alphabetic month does not become a numeric one.
        #expect(generator.bestPattern("GyMEd") == "EEE, MMM d, y G")
    }

    @Test func testTwoDigitYear() throws {
        let cases = [
            ("en", "yMMMd", "MMM d, y"), ("en", "yyMMMd", "MMM d, \u{2019}yy"), ("en", "yyyyMMMd", "MMM d, yyyy"),
            ("de", "yMMMd", "d. MMM y"), ("de", "yyMMMd", "d. MMM yy"), ("de", "yyyyMMMd", "d. MMM yyyy"),
        ]
        for (locale, skeleton, expected) in cases {
            #expect(try best(locale, skeleton) == expected, "\(locale) \(skeleton)")
        }
    }
}

/// The tests of dtptngts.cpp with locale keywords and regions. ICU4C's default hour cycle is the hour letter of "j"
/// here (h is 12, H is 23).
@Suite struct PatternGeneratorRegionTests {
    func best(_ locale: String, _ skeleton: String) throws -> String {
        try #require(full.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale))).pattern
    }

    @Test func testRegionOverride() throws {
        let cases = [("en_US", "h:mm\u{202F}a"), ("en_GB", "HH:mm"), ("en_US@rg=GBZZZZ", "HH:mm"), ("en_US@hours=h23", "HH:mm")]
        for (locale, pattern) in cases { #expect(try best(locale, "jmm") == pattern, "\(locale)") }
    }

    /// ars (an alias of ar-SA), en_NH (a deprecated region: the region of en), cn_ZH (no data: root), ja_TRADITIONAL.
    @Test func test20640_HourCyclArsEnNH() throws {
        let cases = [("ars", "h\u{202F}a", "h:mm a"), ("en_NH", "h\u{202F}a", "h:mm\u{202F}a"), ("cn_ZH", "HH", "HH:mm"), ("ja_TRADITIONAL", "H時", "H:mm")]
        for (locale, j, time) in cases {
            #expect(try best(locale, "j") == j, "\(locale)")
            let formatter = try #require(full.dateFormat.formatter(time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(formatter.pattern == time, "\(locale) time")
        }
    }
}

extension PatternGeneratorRegionTests {
    /// The short time style, the formatter for the skeleton "jm" and the best pattern agree, also for identifiers
    /// that the data does not have (another region, an unknown region, an unknown language) and for alias locales.
    @Test func test_jConsistencyOddLocales() throws {
        for locale in ["en", "ro", "en-RO", "ro-US", "en-XZ", "ro-XZ", "xz-RO", "xz-US", "xz", "xz-ZX", "ars", "wuu"] {
            let time = try #require(full.dateFormat.formatter(time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale)))
            #expect(time.pattern == (try best(locale, "jm")), "\(locale)")
        }
    }

    /// The hour letter of "j" (h, H, K or k, whichever comes first in "HhKk") is in the short time style: de-US, and
    /// every locale of the data (ICU4C skips ku-Latn-IQ, a known issue of CLDR).
    @Test func testJjMapping() throws {
        #expect(try best("de-US", "j").contains("h"))
        var wrong: [String] = []
        for locale in full.data.locales.locales where locale != "ku-Latn-IQ" {
            let j = try best(locale, "j")
            let time = try #require(full.dateFormat.formatter(time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: LocaleForm.bcp47(locale))).pattern
            func letters(_ pattern: String) -> String {
                var out = "", quoted = false
                for character in pattern {
                    if character == "'" { quoted.toggle() } else if !quoted { out.append(character) }
                }
                return out
            }
            if let hour = "HhKk".first(where: { letters(j).contains($0) }), !letters(time).contains(hour) { wrong.append("\(locale): j \(j), time \(time)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }
}

/// udatpg_test.c, the C API of the pattern generator: the tests that ask for best patterns. A locale is as in ICU4C
/// ("zh_TW@hours=h23", "en_GB@calendar=iso8601;rg=uszzzz"): its calendar is the one it names, the other keywords are
/// read by the formatter. The default hour cycle is the hour letter of "j" (h is 12, H is 23).
@Suite struct PatternGeneratorCTests {
    func best(_ locale: String, _ skeleton: String, _ options: SkeletonOptions = []) throws -> String {
        let calendar = full.dateFormat.calendarIdentifier(ofLocaleIdentifier: LocaleForm.bcp47(locale))
        return try #require(full.dateFormat.formatter(skeleton: skeleton, options: options, calendarIdentifier: calendar, among: allCalendars,
                                                      inLocaleIdentifier: LocaleForm.bcp47(locale)), "\(locale) \(skeleton)").pattern
    }

    /// The best pattern of TestUsage (the rest is the API of the generator: getSkeleton, addPattern, setters).
    @Test func TestUsage() throws {
        #expect(try best("fi", "HHmm") == "H.mm")
    }

    @Test func TestOptions() throws {
        let cases: [(String, String, SkeletonOptions, String)] = [
            ("en", "Hmm", [], "HH:mm"), ("en", "HHmm", [], "HH:mm"), ("en", "hhmm", [], "h:mm\u{202F}a"),
            ("en", "Hmm", .hourLength, "HH:mm"), ("en", "HHmm", .hourLength, "HH:mm"), ("en", "hhmm", .hourLength, "hh:mm\u{202F}a"),
            ("da", "Hmm", [], "HH.mm"), ("da", "HHmm", [], "HH.mm"), ("da", "hhmm", [], "h.mm\u{202F}a"),
            ("da", "Hmm", .hourLength, "H.mm"), ("da", "HHmm", .hourLength, "HH.mm"), ("da", "hhmm", .hourLength, "hh.mm\u{202F}a"),
            ("zh_TW", "jjm", [], "ah:mm"), ("zh_TW", "jjm", .allLengths, "ahh:mm"), ("zh_TW", "jjms", [], "ah:mm:ss"),
            ("zh_TW", "jjms", .allLengths, "ahh:mm:ss"), ("zh_TW@hours=h23", "jjm", [], "HH:mm"), ("zh_TW@hours=h23", "jjm", .allLengths, "HH:mm"),
            ("zh_TW@hours=h23", "jjms", [], "HH:mm:ss"), ("zh_TW@hours=h23", "jjms", .allLengths, "HH:mm:ss"),
        ]
        for (locale, skeleton, options, expected) in cases {
            #expect(try best(locale, skeleton, options) == expected, "\(locale) \(skeleton) \(options.rawValue)")
        }
    }

    @Test func TestGetDefaultHourCycle() throws {
        let cases = [("ar_EG", "h"), ("de_DE", "H"), ("en_AU", "h"), ("en_CA", "h"), ("en_US", "h"), ("es_ES", "H"), ("fi", "H"), ("fr", "H"),
                     ("ja_JP", "H"), ("zh_CN", "H"), ("zh_HK", "h"), ("zh_TW", "h"), ("ko_KR", "h")]
        for (locale, letter) in cases {
            // The hour letter outside quoted text ("HH 'Uhr'").
            let pattern = try best(locale, "j").split(separator: "'", omittingEmptySubsequences: false).enumerated().filter { $0.offset % 2 == 0 }.map(\.element).joined()
            #expect(pattern.contains(letter) && !pattern.contains(letter == "h" ? "H" : "h"), "\(locale): \(pattern)")
        }
    }

    /// In the Japanese and Buddhist calendars, "y" has an era.
    @Test func TestEras() throws {
        for calendar in ["japanese", "buddhist"] {
            for locale in ["en_US", "en_GB", "en_150", "en_001", "en"] {
                #expect(try best("\(locale)@calendar=\(calendar)", "y").contains("G"), "\(locale) \(calendar)")
            }
        }
    }

    @Test func TestRegionOverride() throws {
        for (locale, pattern) in [("en_US", "h:mm\u{202F}a"), ("en_GB", "HH:mm"), ("en_US@rg=GBZZZZ", "HH:mm"), ("en_US@hours=h23", "HH:mm")] {
            #expect(try best(locale, "jmm") == pattern, "\(locale)")
        }
    }

    /// The calendar iso8601 joins a date and a time with the "at" patterns of the Gregorian calendar (decision 96).
    @Test func TestISO8601() throws {
        let cases = [
            ("en_GB@calendar=iso8601;rg=uszzzz", "EEEEyMMMMdjmm", "y MMMM d, EEEE 'at' h:mm\u{202F}a"), ("en_GB@calendar=iso8601;rg=uszzzz", "EEEEyMMMMdHmm", "y MMMM d, EEEE 'at' HH:mm"),
            ("en_GB@calendar=iso8601;rg=uszzzz", "Edjmm", "d, EEE, h:mm\u{202F}a"), ("en_GB@calendar=iso8601;rg=uszzzz", "EdHmm", "d, EEE, HH:mm"),
            ("en_US@calendar=iso8601", "EEEEyMMMMdjmm", "y MMMM d, EEEE 'at' h:mm\u{202F}a"), ("en_US@calendar=iso8601", "EEEEyMMMMdHmm", "y MMMM d, EEEE 'at' HH:mm"),
            ("en_US@calendar=iso8601", "Edjmm", "d, EEE, h:mm\u{202F}a"), ("en_US@calendar=iso8601", "EdHmm", "d, EEE, HH:mm"),
            ("en_US", "EEEEyMMMMdjmm", "EEEE, MMMM d, y 'at' h:mm\u{202F}a"), ("en_US", "EEEEyMMMMdHmm", "EEEE, MMMM d, y 'at' HH:mm"),
            ("en_US", "Edjmm", "d EEE, h:mm\u{202F}a"), ("en_US", "EdHmm", "d EEE, HH:mm"),
        ]
        for (locale, skeleton, expected) in cases { #expect(try best(locale, skeleton) == expected, "\(locale) \(skeleton)") }
    }
}

// Relative dates against ICU4C 80: Tests/Golden/relative-icu4c.txt is the output of Verification/oracle/icu_relative.cpp
// for en, ar and pl (all four functions, 3 styles and the capital at the start of a sentence). The comparison of all
// identifiers is in Scripts/verify-icu4c.sh dates.

import Testing
@testable import Core
@testable import DatePatterns
import RelativeDateStyles
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
@testable import RelativeDates
import TestSupport

@Suite struct RelativeDateTests {
    @Test func againstICU4C() throws {
        let styles: [String: (RelativeDateStyle, RelativeCapitalization)] = ["long": (.long, .none), "short": (.short, .none),
                                                                                    "narrow": (.narrow, .none), "cap": (.long, .beginningOfSentence)]
        var formatters: [String: RelativeDateFormatter] = [:]
        var wrong: [String] = [], count = 0
        for line in golden("relative-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + " " + f[1]
            if formatters[key] == nil {
                let (style, capitalization) = styles[f[1]]!
                formatters[key] = LoadedData.full.relativeDateFormat.formatter(style: style, capitalization: capitalization, inLocaleIdentifier: f[0])
            }
            let formatter = formatters[key]!
            let what = f[2].split(separator: " ").map(String.init)
            let text: String
            switch what[0] {
            case "q": text = formatter.format(Double(what[1])!, RelativeDirection(rawValue: Int(what[2])!)!, RelativeUnit(rawValue: Int(what[3])!)!) ?? "!"
            case "a": text = formatter.format(RelativeDirection(rawValue: Int(what[1])!)!, AbsoluteUnit(rawValue: Int(what[2])!)!) ?? "!"
            case "n": text = formatter.formatNumeric(Double(what[1])!, RelativeDateTimeUnit(rawValue: Int(what[2])!)!)
            case "c": text = formatter.combineDateAndTime(formatter.format(.last, .day) ?? "", "3:50")
            default: text = formatter.format(offset: Double(what[1])!, RelativeDateTimeUnit(rawValue: Int(what[2])!)!)
            }
            if text != f[3] { wrong.append("\(key) \(f[2]): \(text) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 5148)
    }

    @Test func someTexts() {
        let english = LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: "en")
        #expect(english.format(3, .next, .days) == "in 3 days")
        #expect(english.format(.last, .monday) == "last Monday")
        #expect(english.format(offset: -1, .day) == "yesterday")
        #expect(english.formatNumeric(-1, .day) == "1 day ago")
        #expect(english.format(.plain, .now) == "now")
        let german = LoadedData.full.relativeDateFormat.formatter(style: .short, inLocaleIdentifier: "de")
        #expect(german.format(offset: 2, .day) == "übermorgen")
    }

    /// ICU4C's reldatefmttest.cpp: the tables of its tests (Tests/Golden/reldatefmttest-cases.tsv, taken out by
    /// Verification/reldatefmttest_cases.py).
    @Test func reldatefmttestTables() {
        var wrong: [String] = [], counts: [String: Int] = [:]
        for line in golden("reldatefmttest-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            var options: NumberOptions?
            if f[2] == "decimal" {
                options = NumberOptions()
                options!.precision = .fraction(min: 1, max: 1)
            }
            let style: RelativeDateStyle = f[2] == "short" ? .short : f[2] == "narrow" ? .narrow : .long
            let formatter = LoadedData.full.relativeDateFormat.formatter(style: style, capitalization: f[2] == "cap" ? .beginningOfSentence : .none,
                                                                          numberOptions: options, inLocaleIdentifier: f[1])
            let a = f[4].split(separator: " ").map(String.init)
            let text: String
            switch f[3] {
            case "q": text = formatter.format(Double(a[0])!, RelativeDirection(rawValue: Int(a[1])!)!, RelativeUnit(rawValue: Int(a[2])!)!) ?? "!"
            case "a": text = formatter.format(RelativeDirection(rawValue: Int(a[0])!)!, AbsoluteUnit(rawValue: Int(a[1])!)!) ?? "!"
            case "n": text = formatter.formatNumeric(Double(a[0])!, RelativeDateTimeUnit(rawValue: Int(a[1])!)!)
            default: text = formatter.format(offset: Double(a[0])!, RelativeDateTimeUnit(rawValue: Int(a[1])!)!)
            }
            if text != f[5] { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[3]) \(f[4]): \(text) | ICU4C \(f[5])") }
            counts[f[0], default: 0] += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(8))")
        #expect(counts.values.reduce(0, +) == 698)
    }

    /// TestFormatWithQuantityIllegalArgument and TestFormatWithoutQuantityIllegalArgument: ICU4C's errors are nil here.
    @Test func illegalArguments() {
        let english = LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: "en")
        #expect(english.format(1, .plain, .days) == nil && english.format(1, .this, .days) == nil)
        #expect(english.format(.last, .now) == nil && english.format(.next, .now) == nil && english.format(.this, .now) == nil)
    }

    /// TestSidewaysDataLoading: en-GB in the narrow and the short style, which fall back to wider styles.
    @Test func TestSidewaysDataLoading() {
        let narrow = LoadedData.full.relativeDateFormat.formatter(style: .narrow, inLocaleIdentifier: "en-GB")
        #expect(narrow.format(3, .next, .months) == "in 3 mo")
        #expect(narrow.format(3, .last, .days) == "3 days ago")
        #expect(narrow.format(-3, .last, .days) == "-3 days ago")
        #expect(narrow.format(.next, .year) == "next yr")
    }

    /// TestCombineDateAndTime.
    @Test func TestCombineDateAndTime() {
        #expect(LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: "en").combineDateAndTime("yesterday", "3:50") == "yesterday, 3:50")
    }

    /// TestLocales: a formatter for every identifier, and a text from it.
    @Test func TestLocales() {
        let empty = LoadedData.full.data.locales.locales.filter {
            LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: $0).format(3, .next, .days)?.isEmpty != false
        }
        #expect(empty.isEmpty, "\(empty.prefix(5))")
    }

    /// The relative date styles of the date format against ICU4C (Tests/Golden/relative-styles-icu4c.txt: yesterday,
    /// today and tomorrow at 10:30 UTC, all date styles with no, the medium and the short time, with each capitalization
    /// (none, the start of a sentence, a list or menu, alone), in en, de, ar, ja).
    @Test func relativeStyles() throws {
        let data = LoadedData.full
        let tables = RelativeDateStyleFormat(names: data.dateFormat.names, patterns: data.dateFormat.patterns, numbers: data.dateFormat.numbers,
                                                relative: data.relativeDateFormat.relative, regions: data.dateFormat.regions, locales: data.dateFormat.locales)
        let utc = try #require(data.timeZones.zone(identifier: "UTC"))
        let now = 1_763_000_000.0, today = (now / 86_400).rounded(.down) * 86_400
        var wrong: [String] = [], count = 0
        for line in golden("relative-styles-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let styles = f[1].split(separator: " ")
            let code = Array(styles[0].utf8)
            let date = DateStyle(rawValue: Int(code[1]) - 48)!
            let time = code.count > 2 ? DateStyle(rawValue: Int(code[3]) - 48) : nil
            let contexts: [Substring: DateCapitalization] = ["cap": .beginningOfSentence, "list": .uiListOrMenu, "alone": .standalone]
            let formatter = try #require(tables.formatter(date: date, time: time, capitalization: styles.count > 1 ? contexts[styles[1]]! : .none,
                                                          among: allCalendars, inLocaleIdentifier: f[0]))
            let text = formatter.format(secondsSince1970: today + Double(Int(f[2])!) * 86_400 + 37_800, in: utc, now: now)
            if text != f[3] { wrong.append("\(f[0]) \(f[1]) \(f[2]): \(text) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 576)
    }

    /// ICU4C's crelativedateformattest.c, TestRelDateFmt (Tests/Golden/crelativedateformattest-cases.tsv, taken out by
    /// Verification/crelativedateformattest_cases.py): format and formatNumeric for 11 offsets, with the default number
    /// format or exactly N fraction digits rounded down. The contexts of the middle of a sentence and stand-alone
    /// change nothing in ICU4C's formatter; only the start of a sentence does.
    @Test func TestRelDateFmt() {
        var wrong: [String] = [], count = 0
        for line in golden("crelativedateformattest-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            var options: NumberOptions?
            if let places = Int(f[1]), places >= 0 {
                options = NumberOptions()
                options!.precision = .fraction(min: places, max: places)
                options!.roundingMode = .down
            }
            let style: RelativeDateStyle = f[2] == "short" ? .short : f[2] == "narrow" ? .narrow : .long
            let formatter = LoadedData.full.relativeDateFormat.formatter(style: style,
                                                                          capitalization: f[3].hasSuffix("BEGINNING_OF_SENTENCE") ? .beginningOfSentence : .none,
                                                                          numberOptions: options, inLocaleIdentifier: f[0])
            let unit = RelativeDateTimeUnit(rawValue: Int(f[4])!)!, offset = Double(f[5])!
            let text = formatter.format(offset: offset, unit), numeric = formatter.formatNumeric(offset, unit)
            if text != f[6] || numeric != f[7] { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[4]) \(f[5]): \(text) / \(numeric) | ICU4C \(f[6]) / \(f[7])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(6))")
        #expect(count == 110)
    }

    /// crelativedateformattest.c, TestCombineDateTime.
    @Test func TestCombineDateTime() {
        #expect(LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: "en").combineDateAndTime("yesterday", "3:45 PM") == "yesterday, 3:45 PM")
    }

    /// cdattst.c, TestRelativeDateFormat: in en_US and US/Pacific, today at 18:49 and the days around it, the relative
    /// date style with the short time has the text of the relative date alone and of the time alone. (ICU4C's test also
    /// reads and changes the patterns, and parses: not in the library.)
    @Test func TestRelativeDateFormat() throws {
        let data = LoadedData.full
        let tables = RelativeDateStyleFormat(names: data.dateFormat.names, patterns: data.dateFormat.patterns, numbers: data.dateFormat.numbers,
                                                relative: data.relativeDateFormat.relative, regions: data.dateFormat.regions, locales: data.dateFormat.locales)
        let pacific = try #require(data.timeZones.zone(identifier: "US/Pacific"))
        let now = 1_763_000_000.0
        let local = Int(now) + pacific.totalOffset(atSecondsSince1970: now), day = Int((Double(local) / 86_400).rounded(.down))
        let time = try #require(data.dateFormat.formatter(time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en-US"))
        for style in DateStyle.allCases {
            let both = try #require(tables.formatter(date: style, time: .short, among: allCalendars, inLocaleIdentifier: "en-US"))
            let date = try #require(tables.formatter(date: style, among: allCalendars, inLocaleIdentifier: "en-US"))
            for offset in -2...2 {
                let wall = (day + offset) * 86_400 + 18 * 3600 + 49 * 60, zoneOffset = pacific.offset(atLocalSeconds: wall)
                let seconds = Double(wall - zoneOffset.standard - zoneOffset.daylight)
                let text = both.format(secondsSince1970: seconds, in: pacific, now: now)
                let dateText = date.format(secondsSince1970: seconds, in: pacific, now: now), timeText = time.format(secondsSince1970: seconds, in: pacific)
                #expect(text.contains(dateText) && text.contains(timeText) && text.contains("49"), "\(style) \(offset): \(text)")
            }
        }
    }
}


/// RelativeTimeFormatter (decision 109) against ICU4C (Tests/Golden/relative-time-icu4c.txt, the output of
/// Verification/oracle/icu_relative_time.cpp in en, de, ar, pl): 3 widths, 8 units, numeric always and auto, numbers
/// written as they are.
@Suite struct RelativeTimeGoldenTests {
    @Test func againstICU4C() throws {
        let widths: [String: RelativeDateStyle] = ["long": .long, "short": .short, "narrow": .narrow]
        let units = Dictionary(uniqueKeysWithValues: RelativeTimeFormatter.Unit.allCases.map { ("\($0)", $0) })
        var wrong: [String] = [], count = 0
        for line in golden("relative-time-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let formatter = full.relativeDateFormat.relativeTimeFormatter(unit: units[f[2]]!, width: widths[f[1]]!, numeric: f[3] == "auto" ? .auto : .always,
                                                                          inLocaleIdentifier: f[0])
            let text = formatter.format(try #require(DecimalNumber(f[4])))
            if text != f[5] { wrong.append("\(line) → \(text)") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 3072)
    }
}

/// The split of a pattern at its first "{0}" (S2, 2026-11-24): by code points, so "{0}" before a combining mark matches.
@Suite struct PlaceholderSplitTests {
    @Test func splitAtFirstPlaceholder() {
        let cases: [(String, (String, String)?)] = [
            ("in {0} days", ("in ", " days")), ("через {0} дня", ("через ", " дня")), ("{0}\u{301} x", ("", "\u{301} x")),
            ("{0}", ("", "")), ("a {0} b {0}", ("a ", " b {0}")), ("é{0}", ("é", "")), ("no number", nil), ("{0", nil), ("{1}", nil), ("", nil),
        ]
        for (pattern, expected) in cases {
            let split = pattern.splitAtFirstPlaceholder()
            #expect(split?.before.unicodeScalars.elementsEqual(expected?.0.unicodeScalars ?? "".unicodeScalars) ?? (expected == nil), "\(pattern)")
            #expect(split?.after.unicodeScalars.elementsEqual(expected?.1.unicodeScalars ?? "".unicodeScalars) ?? (expected == nil), "\(pattern)")
        }
        #expect("{0}\u{301} x".replacingFirstPlaceholder(with: "3").unicodeScalars.elementsEqual("3\u{301} x".unicodeScalars))
    }
}

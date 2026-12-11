// Prints what the library gives with the full data, in the form of the ICU4C programs of Verification/oracle.
//
//     icu4s-verify dates <calendar>...     standard input: one locale on each line
//     icu4s-verify regions                 standard input: line 1 the region codes, then one locale on each line
//     icu4s-verify format <calendar> <seconds>...   standard input: one locale on each line

import Foundation
import Core
import Lists
import Normalization
import Durations
import Segmentation
import SentenceAbbreviations
import CaseMapping
import Collation
import CollationSearch
import Bidi
import IDNA
import Spoof
import SpoofBidi
import AlphabeticIndexes
import CharsetDetection
import Genders
import StringPrep
import Transliteration
import MessageFormats
import UnicodeProperties
import UnicodeNames
import UnicodeSetsRegex
import RegexBuilder
import UnicodeSets
import DataKit
import Plurals
import DatePatterns
import Dates
import Numbers
import NumberParsing
import SpelledOutNumbers
import RuleNumbers
import DatePatternParsing
import CurrencyParsing
import CompactNumbers
import Currencies
import NumberSkeletons
import NumberRanges
import Units
import RelativeDates
import RelativeDateStyles
import DateIntervals
import DisplayNames
import LocaleNames
import AllConverters
import TestSupport
import NumberingSystems
import UnicodePropertySource

let arguments = Array(CommandLine.arguments.dropFirst())
let data = LoadedData.full

switch arguments.first {
case "dates":
    while let locale = readLine() {
        var out = ""
        for calendar in arguments.dropFirst() {
            guard let names = data.dateNames.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale) else {
                fatalError("the data has no calendar \(calendar)")
            }
            for set in DateNameSets.all { out += dateNamesLine(names, locale: locale, set: set) + "\n" }
        }
        print(out, terminator: "")
    }
case "regions":
    let codes = (readLine() ?? "").split(separator: " ").map(String.init)
    while let locale = readLine() {
        let names = data.regions.regionNames(DisplayNameOptions(), inLocaleIdentifier: locale)
        var out = ""
        for code in codes { out += "\(locale)\t\(code)\t\(names[code] ?? code)\n" }
        print(out, terminator: "")
    }
case "format":
    // icu4s-verify format [--context=begin|list|alone] <calendar> <seconds>...     standard input: one locale on each line
    var rest = Array(arguments.dropFirst())
    var context = DateCapitalization.none
    if let first = rest.first, first.hasPrefix("--context=") {
        context = ["begin": .beginningOfSentence, "list": .uiListOrMenu, "alone": .standalone][String(first.dropFirst(10))]!
        rest.removeFirst()
    }
    let calendar = rest[0]
    let instants = rest.dropFirst().map { Double($0)! }
    let dates: [DateStyle?] = [nil, .full, .long, .medium, .short]
    let times: [DateStyle?] = [nil, .medium, .short]
    while let locale = readLine() {
        var out = ""
        for date in dates {
            for time in times where date != nil || time != nil {
                guard var formatter = data.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale) else {
                    fatalError("no formatter for the calendar \(calendar)")
                }
                formatter.capitalization = context
                let styles = (date.map { "d\($0.rawValue)" } ?? "") + (time.map { "t\($0.rawValue)" } ?? "")
                for seconds in instants {
                    out += "\(locale)\t\(calendar)\t\(styles)\t\(Int(seconds))\t\(formatter.format(secondsSince1970: seconds))\n"
                }
            }
        }
        print(out, terminator: "")
    }
case "pattern":
    // icu4s-verify pattern [--context=begin|list|alone] <calendar> <pattern> <seconds>...     standard input: one locale on each line
    var rest = Array(arguments.dropFirst())
    var context = DateCapitalization.none
    if let first = rest.first, first.hasPrefix("--context=") {
        context = ["begin": .beginningOfSentence, "list": .uiListOrMenu, "alone": .standalone][String(first.dropFirst(10))]!
        rest.removeFirst()
    }
    let calendar = rest[0], pattern = rest[1]
    let instants = rest.dropFirst(2).map { Double($0)! }
    while let locale = readLine() {
        guard var formatter = data.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale) else {
            fatalError("no formatter for the calendar \(calendar)")
        }
        formatter.capitalization = context
        var out = ""
        for seconds in instants {
            // A time beyond Int (the library pins it, as ICU4C does) is written as a Double.
            let key = seconds.magnitude < 9e18 ? String(Int(seconds)) : String(seconds)
            out += "\(locale)\t\(calendar)\t\(pattern)\t\(key)\t\(formatter.format(secondsSince1970: seconds))\n"
        }
        print(out, terminator: "")
    }
case "zones":
    // icu4s-verify zones <pattern> <zones file> <seconds>...     standard input: one locale on each line
    // Each line of the output: locale, zone, the pattern, seconds, the text. The calendar is Gregorian.
    let pattern = arguments[1]
    let zones = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map { data.timeZones.zone(identifier: String($0))! }
    let instants = arguments.dropFirst(3).map { Double($0)! }
    while let locale = readLine() {
        let formatter = data.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale)!
        var out = ""
        for zone in zones {
            for seconds in instants {
                out += "\(locale)\t\(zone.identifier)\t\(pattern)\t\(Int(seconds))\t\(formatter.format(secondsSince1970: seconds, in: zone))\n"
            }
        }
        print(out, terminator: "")
    }
case "decimal":
    // icu4s-verify decimal     standard input: "<number>\t<operations>" (the operations of ICU4X's decimal tests, "|"
    // between them: Verification/icu4x_decimal_random.py); each line with a tab and the number's text after them, or
    // "error" for a number that DecimalNumber does not read (overnight T28: the comparison with ICU4X's Decimal).
    var out = ""
    while let line = readLine() {
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard var number = DecimalNumber(String(fields[0])) else { out += line + "\terror\n"; continue }
        if fields.count > 1 { for operation in fields[1].split(separator: "|") { DecimalCases.apply(operation, to: &number) } }
        out += line + "\t" + number.description + "\n"
    }
    print(out, terminator: "")
case "calendar-arithmetic":
    // icu4s-verify calendar-arithmetic     standard input: the cases of Verification/calendar_arithmetic_cases.py
    // PlainDate's arithmetic (Temporal's rules, decision 102) on the cases of ICU4C's Calendar::add and fieldDifference
    // (overnight T27): "A <calendar> <julian day> <years> <months> <weeks> <days>" adds the duration (constrain), "U
    // <calendar> <julian day> <other>" is `until` with the years as the largest unit. The output as the oracle's.
    func arithmetic<C: CalendarProtocol>(_ calendar: C, _ fields: [Substring]) -> String {
        let day = PlainDate.fromRataDie(RataDie(Int64(fields[2])! - 1_721_425), calendar: calendar)
        // "F <calendar> <julian day>": the day's year, month code and day (for the report of the differences).
        if fields[0] == "F" { return "\(day.extendedYear)-\(day.month.code)-\(day.day)" }
        if fields[0] == "A" {
            let amounts = fields[3...6].map { Int64($0)! }
            let negative = amounts.contains { $0 < 0 }
            let duration = DateDuration(isNegative: negative, years: UInt32(abs(amounts[0])), months: UInt32(abs(amounts[1])),
                                        weeks: UInt32(abs(amounts[2])), days: UInt64(abs(amounts[3])))
            guard let result = try? day.added(duration, overflow: .constrain) else { return "error" }
            return String(result.rataDie.dayNumber + 1_721_425)
        }
        let other = PlainDate.fromRataDie(RataDie(Int64(fields[3])! - 1_721_425), calendar: calendar)
        let difference = day.until(other, largestUnit: .years)
        let sign: Int64 = difference.isNegative ? -1 : 1
        return "\(sign * Int64(difference.years)) \(sign * Int64(difference.months)) \(sign * (Int64(difference.days) + 7 * Int64(difference.weeks)))"
    }
    var out = ""
    while let line = readLine() {
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
        let result: String
        switch fields[1] {
        case "gregorian": result = arithmetic(Gregorian(), fields)
        case "buddhist": result = arithmetic(Buddhist(), fields)
        case "japanese": result = arithmetic(Japanese(), fields)
        case "roc": result = arithmetic(Roc(), fields)
        case "iso8601": result = arithmetic(Iso(), fields)
        case "persian": result = arithmetic(Persian(), fields)
        case "islamic-civil": result = arithmetic(IslamicCivil(), fields)
        case "islamic-tbla": result = arithmetic(IslamicTabular(), fields)
        case "islamic-umalqura": result = arithmetic(IslamicUmmAlQura(), fields)
        case "hebrew": result = arithmetic(Hebrew(), fields)
        case "chinese": result = arithmetic(Chinese(), fields)
        case "dangi": result = arithmetic(Dangi(), fields)
        case "coptic": result = arithmetic(Coptic(), fields)
        case "ethiopic": result = arithmetic(Ethiopian(), fields)
        case "ethiopic-amete-alem": result = arithmetic(EthiopianAmeteAlem(), fields)
        case "indian": result = arithmetic(Indian(), fields)
        default: result = "error"
        }
        out += line + "\t" + result + "\n"
    }
    print(out, terminator: "")
case "calendar-of":
    // icu4s-verify calendar-of     standard input: one identifier on each line; the output as
    // Verification/oracle/icu_calendar_type.cpp: the identifier and the calendar that it asks for.
    while let locale = readLine() {
        print("\(locale)\t\(data.dateFormat.calendarIdentifier(ofLocaleIdentifier: locale))")
    }
case "intervals":
    // icu4s-verify intervals <calendar> <zone> <skeleton>...     standard input: one locale on each line; the output as
    // Verification/oracle/icu_date_intervals.cpp ("^" before a skeleton: the capital at the start of a sentence).
    let zone = data.timeZones.zone(identifier: arguments[2])!
    let tables = data.dateIntervalFormat
    while let locale = readLine() {
        var out = ""
        for given in arguments.dropFirst(3) {
            let cap = given.hasPrefix("^")
            let formatter = tables.formatter(skeleton: String(given.dropFirst(cap ? 1 : 0)), capitalization: cap ? .beginningOfSentence : .none,
                                             calendarIdentifier: arguments[1], among: allCalendars, inLocaleIdentifier: locale)!
            for (index, pair) in intervalPairs.enumerated() {
                out += "\(locale)\t\(given)\t\(index)\t\(formatter.format(fromSecondsSince1970: pair.0 / 1000, toSecondsSince1970: pair.1 / 1000, in: zone))\n"
            }
        }
        print(out, terminator: "")
    }
case "relative-styles":
    // icu4s-verify relative-styles <now>     standard input: one locale on each line; the output as
    // Verification/oracle/icu_relative_styles.cpp.
    let now = Double(arguments[1])!
    let today = (now / 86_400).rounded(.down) * 86_400
    let utc = data.timeZones.zone(identifier: "UTC")!
    let tables = RelativeDateStyleFormat(names: data.dateFormat.names, patterns: data.dateFormat.patterns, numbers: data.dateFormat.numbers,
                                            relative: data.relativeDateFormat.relative, regions: data.dateFormat.regions, locales: data.dateFormat.locales)
    while let locale = readLine() {
        var out = ""
        for date in DateStyle.allCases {
            for time in [nil, DateStyle.medium, .short] {
                for (context, name) in [(DateCapitalization.none, ""), (.beginningOfSentence, " cap"), (.uiListOrMenu, " list"), (.standalone, " alone")] {
                    let formatter = tables.formatter(date: date, time: time, capitalization: context,
                                                     among: allCalendars, inLocaleIdentifier: locale)!
                    let styles = "d\(date.rawValue)" + (time.map { "t\($0.rawValue)" } ?? "") + name
                    for day in -3...3 {
                        out += "\(locale)\t\(styles)\t\(day)\t\(formatter.format(secondsSince1970: today + Double(day) * 86_400 + 37_800, in: utc, now: now))\n"
                    }
                }
            }
        }
        print(out, terminator: "")
    }

case "relative":
    // icu4s-verify relative     standard input: one locale on each line; the output as Verification/oracle/icu_relative.cpp.
    let quantities: [Double] = [0, 1, 2, 3.5, 5, 21, 1234.5], offsets: [Double] = [-2, -1, 0, 1, 2, 5, -3.5, 1234.5]
    // %g of C.
    func g(_ value: Double) -> String { value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value) }
    let styles: [(RelativeDateStyle, RelativeCapitalization, String)] = [(.long, .none, "long"), (.short, .none, "short"),
                                                                                (.narrow, .none, "narrow"), (.long, .beginningOfSentence, "cap")]
    while let locale = readLine() {
        var out = ""
        for (style, capitalization, name) in styles {
            let formatter = data.relativeDateFormat.formatter(style: style, capitalization: capitalization, inLocaleIdentifier: locale)
            for q in quantities {
                for d in [RelativeDirection.last, .next] {
                    for u in RelativeUnit.allCases {
                        out += "\(locale)\t\(name)\tq \(g(q)) \(d.rawValue) \(u.rawValue)\t\(formatter.format(q, d, u) ?? "!")\n"
                    }
                }
            }
            for d in RelativeDirection.allCases {
                for u in AbsoluteUnit.allCases {
                    out += "\(locale)\t\(name)\ta \(d.rawValue) \(u.rawValue)\t\(formatter.format(d, u) ?? "!")\n"
                }
            }
            out += "\(locale)\t\(name)\tc\t\(formatter.combineDateAndTime(formatter.format(.last, .day) ?? "", "3:50"))\n"
            for o in offsets {
                for u in RelativeDateTimeUnit.allCases {
                    out += "\(locale)\t\(name)\tn \(g(o)) \(u.rawValue)\t\(formatter.formatNumeric(o, u))\n"
                    out += "\(locale)\t\(name)\to \(g(o)) \(u.rawValue)\t\(formatter.format(offset: o, u))\n"
                }
            }
        }
        print(out, terminator: "")
    }

case "durations":
    // icu4s-verify durations <durations file>     standard input: one locale on each line; the output as
    // Verification/oracle/icu_durations.cpp: DurationFormatter (overnight T10) in its 4 styles.
    let durations = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n")
        .filter { !$0.hasPrefix("#") }.map { $0.split(separator: " ").map { Double($0)! } }
    let names = ["year", "month", "week", "day", "hour", "minute", "second", "millisecond", "microsecond", "nanosecond"]
    let styles: [(DurationFormatter.Style, String)] = [(.long, "long"), (.short, "short"), (.narrow, "narrow"), (.digital, "digital")]
    while let locale = readLine() {
        var out = ""
        for (style, name) in styles {
            let formatter = DurationFormatter(units: data.unitFormat, units: names, inLocaleIdentifier: locale, style: style)
            for (number, f) in durations.enumerated() {
                let duration = Duration(years: f[0], months: f[1], weeks: f[2], days: f[3], hours: f[4], minutes: f[5], seconds: f[6],
                                        milliseconds: f[7], microseconds: f[8], nanoseconds: f[9])
                out += "\(locale)\t\(name)\t\(number + 1)\t\(formatter.format(duration))\n"
            }
        }
        print(out, terminator: "")
    }

case "measures":
    // icu4s-verify measures     standard input: one locale on each line; the output as Verification/oracle/icu_measures.cpp.
    let lists: [[(Double, String)]] = [[(2, "mile"), (1, "foot"), (2.3, "inch")], [(4.7, "hour"), (23, "minute"), (16, "second")],
                                       [(-4.7, "hour"), (23, "minute"), (16.25, "second")], [(5, "hour"), (10, "minute")],
                                       [(1, "foot"), (1, "inch")], [(3, "kilogram"), (250.5, "gram")],
                                       [(1, "year"), (2, "month"), (3, "week"), (4, "day")], [(1234.5, "meter")],
                                       [(3, "hour"), (5, "minute"), (47.5, "second")], [(2, "minute"), (5.25, "second")],
                                       [(12345, "hour"), (2, "minute")], [(1, "hour"), (30, "second")], [(4.7, "hour"), (23.4, "minute")],
                                       [(0, "hour"), (0, "minute"), (7, "second")]]
    let widths: [(NumberOptions.CurrencyWidth, String)] = [(.fullName, "wide"), (.short, "short"), (.narrow, "narrow"), (.narrow, "numeric")]
    while let locale = readLine() {
        var out = ""
        for (width, name) in widths {
            var options = NumberOptions()
            options.currencyWidth = width
            for list in lists {
                // %g of C: no fraction digits for a whole number.
                let key = list.map { ($0.0 == $0.0.rounded() ? String(Int($0.0)) : String($0.0)) + " " + $0.1 }.joined(separator: ", ")
                let measures = list.map { (value: $0.0, unitIdentifier: $0.1) }
                let text = (name == "numeric" ? data.unitFormat.formatNumeric(measures: measures, options, inLocaleIdentifier: locale)
                            : data.unitFormat.format(measures: measures, options, inLocaleIdentifier: locale)) ?? "-"
                out += "\(locale)\t\(name)\t\(key)\t\(text)\n"
            }
        }
        print(out, terminator: "")
    }

case "format-zones":
    // icu4s-verify format-zones <calendar> <zones file> <seconds>...     standard input: one locale on each line
    // The full and long time styles, alone and with each date style, in each zone; the output as
    // Verification/oracle/icu_format_zones.cpp.
    let calendar = arguments[1]
    let zones = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map { data.timeZones.zone(identifier: String($0))! }
    let instants = arguments.dropFirst(3).map { Double($0)! }
    let dates: [DateStyle?] = [nil, .full, .long, .medium, .short]
    while let locale = readLine() {
        var out = ""
        for zone in zones {
            for date in dates {
                for time in [DateStyle.full, .long] {
                    let formatter = data.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)!
                    let styles = (date.map { "d\($0.rawValue)" } ?? "") + "t\(time.rawValue)"
                    for seconds in instants {
                        out += "\(locale)\t\(zone.identifier)\t\(styles)\t\(Int(seconds))\t\(formatter.format(secondsSince1970: seconds, in: zone))\n"
                    }
                }
            }
        }
        print(out, terminator: "")
    }
case "skeletons":
    // icu4s-verify skeletons <calendar> <skeletons file>     standard input: one locale on each line
    // Each line of the output: locale, calendar, skeleton, the best pattern.
    let calendar = arguments[1]
    let skeletons = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for skeleton in skeletons {
            let formatter = data.dateFormat.formatter(skeleton: skeleton, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)!
            out += "\(locale)\t\(calendar)\t\(skeleton)\t\(formatter.pattern)\n"
        }
        print(out, terminator: "")
    }
case "ranges":
    // icu4s-verify ranges <skeletons file> <pairs file>     standard input: one locale on each line; the output as
    // Verification/oracle/icu_ranges.cpp (the pairs as doubles).
    let skeletons = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let pairs = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let collapses: [(RangeCollapse, String)] = [(.auto, "auto"), (.none, "none"), (.unit, "unit"), (.all, "all")]
    let fallbacks: [(RangeIdentityFallback, String)] = [(.singleValue, "single"), (.approximatelyOrSingleValue, "approxOrSingle"),
                                                           (.approximately, "approx"), (.range, "range")]
    while let locale = readLine() {
        var out = ""
        for skeleton in skeletons {
            let formatter = numberFormatter(skeleton: skeleton, locale: locale)
            for (collapse, collapseName) in collapses {
                for (fallback, fallbackName) in fallbacks {
                    for pair in pairs {
                        let ends = pair.split(separator: " ").map(String.init)
                        var text = "ERROR"
                        // A formatter that misses something gives ERROR; a number that is not a unit of measure is written all the same,
                        // unless it has a usage: a usage with no unit of measure is an error, as in ICU4C.
                        if let formatter, formatter.missing.isEmpty || (!formatter.options.isUnitOfMeasure && formatter.options.usage == nil) {
                            text = formatter.formatRange(Double(ends[0])!, Double(ends[1])!, collapse: collapse, identityFallback: fallback)
                            // An empty text is the library's error (rounding-mode-unnecessary, too many digits), as numbers prints it.
                            if text.isEmpty { text = "ERROR" }
                        }
                        out += "\(locale)\t\(skeleton)\t\(collapseName)\t\(fallbackName)\t\(pair)\t\(text)\n"
                    }
                }
            }
        }
        print(out, terminator: "")
    }
case "numbers":
    // icu4s-verify numbers <skeletons file> <numbers file>     standard input: one locale on each line
    // A number with "d:" before it is formatted as a Double, else with every digit of its text.
    // Each line of the output: locale, skeleton, number, the text. "ERROR": the library does not take the skeleton.
    let skeletons = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let numbers = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for skeleton in skeletons {
            // A skeleton with compact notation: the formatter with the compact patterns.
            let formatter = NumberOptions(skeleton: skeleton).map { options -> NumberOptionsFormatter in
                var isCompact = false
                if case .compact = options.notation { isCompact = true }
                if case .currency = options.unit {
                    return isCompact ? data.compactCurrencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale) : data.currencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
                }
                // A unit of measure: converted for a usage and for a mixed unit ("foot-and-inch").
                var isMixed = false
                if case .measure(let name) = options.unit { isMixed = name.contains("-and-") }
                if options.usage != nil || isMixed { return data.convertedUnitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale) }
                if options.isUnitOfMeasure {
                    return isCompact ? data.compactUnitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale)
                        : data.unitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale)
                }
                return isCompact ? data.compactNumberFormat.formatter(options, inLocaleIdentifier: locale) : data.numberFormat.formatter(options, inLocaleIdentifier: locale)
            }
            for number in numbers {
                var text = "ERROR"
                // A formatter that misses something gives ERROR; a number that is not a unit of measure is written all the same,
                // unless it has a usage: a usage with no unit of measure is an error, as in ICU4C.
                if let formatter, formatter.missing.isEmpty || (!formatter.options.isUnitOfMeasure && formatter.options.usage == nil) {
                    if number.hasPrefix("d:") {
                        let value = number.dropFirst(2)
                        text = formatter.format(value == "NaN" ? Double.nan : value == "Infinity" ? .infinity : value == "-Infinity" ? -.infinity : Double(value)!)
                        // The Double function's error is an empty text (a number always has digits).
                        if text.isEmpty { text = "ERROR" }
                    } else {
                        text = formatter.format(decimal: number) ?? "ERROR"
                    }
                }
                out += "\(locale)\t\(skeleton)\t\(number)\t\(text)\n"
            }
        }
        print(out, terminator: "")
    }
case "number-patterns":
    // icu4s-verify number-patterns <patterns> <numbers>     standard input: one locale on each line
    // Each line: locale, the number of the pattern (its line), the number, the text; "ERROR" for a pattern that does not
    // parse or a formatter that misses something (see Verification/oracle/icu_number_patterns.cpp).
    let patterns = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let numbers = try! String(contentsOfFile: CommandLine.arguments[3], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for (p, pattern) in patterns.enumerated() where p < patterns.count - 1 || !pattern.isEmpty {
            let formatter = data.numberFormat.formatter(pattern: pattern, inLocaleIdentifier: locale)
            for number in numbers {
                var text = "ERROR"
                if let formatter, formatter.missing.isEmpty { text = formatter.format(decimal: number) ?? "ERROR" }
                out += "\(locale)\t\(p + 1)\t\(number)\t\(text)\n"
            }
            if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
        }
        print(out, terminator: "")
    }

case "dateparse-texts":
    // icu4s-verify dateparse-texts <seed> <calendar>...     standard input: one locale on each line
    // The texts of the date parsers' comparison (overnight T22): what the date formatter writes of 6 points in time with
    // the date styles (with no time, the short and the medium time) and 4 patterns, and 3 seeded changes of each text;
    // only patterns that the parser reads (no zone names, no numbers by rules or by code). Each line: locale, calendar,
    // pattern, the first year of the window of 2-digit years (the calendar's year of 1950-01-01), the text.
    var seed = UInt64(arguments[1]) ?? 1
    func random(_ count: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Int((seed >> 33) % UInt64(count))
    }
    let calendars = Array(arguments.dropFirst(2))
    let moments: [Double] = [1_704_445_623, 1_720_958_400, 0, -2_194_711_200, 1_143_961_200, 2_174_149_845]
    let pool = [" ", "\u{A0}", "\u{202F}", ",", ".", "/", "-", ":", "0", "1", "9", "x", "A", "a", "\u{661}", "\u{200F}"]
    while let locale = readLine() {
        var out = ""
        for calendar in calendars {
            var made: [(String, DatePatternFormatter)] = []
            for (date, time) in [(DateStyle.full, nil), (.long, nil), (.medium, nil), (.short, nil), (.full, .short), (.long, .medium),
                                 (.medium, .medium), (.short, .short)] as [(DateStyle, DateStyle?)] {
                if let formatter = data.dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale) {
                    made.append((formatter.pattern, formatter))
                }
            }
            for pattern in ["y-MM-dd HH:mm:ss", "d MMMM y G", "EEEE d MMM y, h:mm a", "MMMMd y HHmmss"] {
                if let formatter = data.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale) {
                    made.append((pattern, formatter))
                }
            }
            for (pattern, formatter) in made {
                guard DateParseRules(formatter).isSupported, !pattern.contains("\t") else { continue }
                let start = formatter.replacingPattern("y").format(secondsSince1970: -631_152_000, offsetFromUTC: 0)
                let window = Int(start.unicodeScalars.filter { $0.properties.numericType == .decimal }.map { String($0.properties.numericValue.map { Int($0) } ?? 0) }.joined()) ?? 1950
                for moment in moments {
                    let text = formatter.format(secondsSince1970: moment, offsetFromUTC: 0)
                    out += "\(locale)\t\(calendar)\t\(pattern)\t\(window)\t\(text)\n"
                    for change in 0..<3 {
                        var scalars = Array(text.unicodeScalars)
                        let at = random(scalars.count + 1)
                        switch (change + random(5)) % 5 {
                        case 0: if at < scalars.count { scalars.remove(at: at) }
                        case 1: scalars.insert(contentsOf: pool[random(pool.count)].unicodeScalars, at: at)
                        case 2: if at < scalars.count { scalars.replaceSubrange(at...at, with: pool[random(pool.count)].unicodeScalars) }
                        case 3: scalars = Array(String(String.UnicodeScalarView(scalars)).uppercased().unicodeScalars)
                        default: scalars += pool[random(pool.count)].unicodeScalars
                        }
                        let made = String(String.UnicodeScalarView(scalars))
                        if !made.isEmpty && !made.contains("\n") && !made.contains("\t") { out += "\(locale)\t\(calendar)\t\(pattern)\t\(window)\t\(made)\n" }
                    }
                }
            }
        }
        print(out, terminator: "")
    }
case "dateparse":
    // icu4s-verify dateparse     standard input: lines of dateparse-texts
    // Each line of the output: the line, then "ok <end> <milliseconds since 1970>" or "fail <error index>" (a date that
    // the calendar does not have fails at 0, as ICU4C's non-lenient Calendar).
    var made: [String: DateParseRules] = [:]
    var out = ""
    while let line = readLine() {
        let f = line.split(separator: "\t", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
        guard f.count == 5 else { continue }
        let key = f[0] + "\t" + f[1] + "\t" + f[2]
        let rules = made[key] ?? {
            let formatter = data.dateFormat.formatter(pattern: f[2], calendarIdentifier: f[1], among: allCalendars, inLocaleIdentifier: f[0])!
            let rules = DateParseRules(formatter, twoDigitYearStart: Int(f[3]))
            made[key] = rules
            return rules
        }()
        let result = rules.parse(f[4])
        if !result.success {
            out += line + "\tfail \(result.end)\n"
        } else if let day = result.day, let time = result.time {
            let millis = day * 86_400_000 + time - (result.offset ?? 0) * 1000
            out += line + "\tok \(result.end) \(millis)\n"
        } else {
            out += line + "\tfail 0\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")
case "spellout-time":
    // icu4s-verify spellout-time <locale> <rounds>: the numbering style on 0..<10000 for profiling (overnight T23).
    let formatter = data.spelledOutNumberData.formatter(.numbering, gender: nil, grammaticalCase: nil, capitalization: .none,
                                                         inLocaleIdentifier: arguments[1])!
    var total = 0
    for _ in 0..<Int(arguments[2])! { for n in 0..<10_000 { total &+= formatter.format(n * 7919 % 1_000_000).utf8.count } }
    print(total)
case "rules-probe":
    // icu4s-verify rules-probe     standard input: rule texts, one on each line; each is read and formats a few numbers
    // (the reader's and the engine's guard against malformed rules, overnight T23).
    while let text = readLine() {
        guard let rules = RuleNumbers.spellout(text) else { print("not read"); continue }
        for set in rules.setNames.indices {
            for number in [0, 1, -1, 13, 100, 12345] { print(rules.text(Int64(number), set: set)) }
            for number in [0.5, -2.25, Double.infinity, Double.nan, 1e30] { print(rules.text(number, set: set)) }
        }
    }
case "spellout":
    // icu4s-verify spellout <numbers file>     standard input: one locale on each line
    // Every public rule set of the locale's spell-out and ordinal rules (overnight T23) on the numbers of the file (an
    // integer by the rules of whole numbers, else as a Double). Each line: locale, rule set, number, the text.
    let numbers = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    var out = ""
    while let locale = readLine() {
        for ordinal in [false, true] {
            guard let rules = data.spelledOutNumberData.rules(ordinalDigits: ordinal, locale: locale) else { continue }
            for (index, name) in rules.setNames.enumerated() where !name.hasPrefix("%%") {
                for number in numbers {
                    let text = Int64(number).map { rules.text($0, set: index) } ?? rules.text(Double(number)!, set: index)
                    out += "\(locale)\t\(name)\t\(number)\t\(text)\n"
                }
            }
        }
        print(out, terminator: "")
        out = ""
    }
case "numberparse-texts":
    // icu4s-verify numberparse-texts <seed>     standard input: one locale on each line
    // The texts of the number parsers' comparison (overnight T21): for each locale, what the decimal and the percent
    // formatters write of a list of numbers, seeded changes of those texts (most must fail), and fixed texts.
    // Each line: locale, kind (decimal, percent), the text.
    var seed = UInt64(arguments[1]) ?? 1
    func random(_ count: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Int((seed >> 33) % UInt64(count))
    }
    let values = ["0", "1", "-1", "7", "12", "123", "1234", "-1234", "12345", "123456", "1234567", "-1234567.891", "0.5",
                  "0.001", "-0.25", "3.14159", "1000000", "100", "9999.99", "0.000123", "12345678901234567890"]
    let pool = [",", ".", " ", "\u{A0}", "\u{202F}", "'", "\u{2019}", "-", "\u{2212}", "+", "%", "\u{2030}", "E", "e", "0", "1", "5",
                "9", "\u{661}", "x", "\u{200E}", "\u{61C}", "\u{60C}", "\u{66B}", "\u{66C}", "\u{3001}", "\u{FF0C}", "\u{FF0E}", "\u{221E}"]
    let fixed = ["NaN", "nan", "NAN", "\u{221E}", "-\u{221E}", "1E5", "1e-5", "1.5E+3", "2E", "2E-", " 1", "1 ", "+1", "0x1", "１２３",
                 "1,2,3", "12,345,6", "1.234.567", "1 234 567", "1'234", "1\u{2019}234", "١٢٣", "۱۲۳", "-", "%", "1%", "50 %", "1E2%"]
    while let locale = readLine() {
        var out = ""
        for kind in ["decimal", "percent"] {
            let formatter = smallNumberFormatterValue(kind + " auto", locale: locale)
            for value in values {
                let text = formatter.format(DecimalNumber(value)!)
                out += "\(locale)\t\(kind)\t\(text)\n"
                var scalars = Array(text.unicodeScalars)
                for change in 0..<4 {
                    var changed = scalars
                    let at = random(changed.count + 1)
                    switch (change + random(7)) % 7 {
                    case 0: if at < changed.count { changed.remove(at: at) }
                    case 1: changed.insert(contentsOf: pool[random(pool.count)].unicodeScalars, at: at)
                    case 2: if at < changed.count { changed.replaceSubrange(at...at, with: pool[random(pool.count)].unicodeScalars) }
                    case 3: changed = changed.map { $0 == "." ? "," : $0 == "," ? "." : $0 }
                    case 4: changed += pool[random(pool.count)].unicodeScalars
                    case 5: changed.insert(contentsOf: pool[random(pool.count)].unicodeScalars, at: 0)
                    default: changed = Array(String(String.UnicodeScalarView(changed)).uppercased().unicodeScalars)
                    }
                    let made = String(String.UnicodeScalarView(changed))
                    if !made.isEmpty && !made.contains("\n") && !made.contains("\t") { out += "\(locale)\t\(kind)\t\(made)\n" }
                }
                scalars = []
            }
            for text in fixed { out += "\(locale)\t\(kind)\t\(text)\n" }
        }
        // Currencies: what the currency formatter writes (with 3 changes each), and texts with other currencies.
        for code in ["EUR", "USD", "JPY"] {
            let kind = "currency " + code
            let formatter = smallNumberFormatterValue("currency \(code) short", locale: locale)
            for value in ["0", "1", "-1", "1234.5", "-1234567.891", "0.5", "1000000", "12345678901234567890"] {
                let text = formatter.format(DecimalNumber(value)!)
                out += "\(locale)\t\(kind)\t\(text)\n"
                for change in 0..<3 {
                    var changed = Array(text.unicodeScalars)
                    let at = random(changed.count + 1)
                    switch (change + random(5)) % 5 {
                    case 0: if at < changed.count { changed.remove(at: at) }
                    case 1: changed.insert(contentsOf: pool[random(pool.count)].unicodeScalars, at: at)
                    case 2: changed = Array(String(String.UnicodeScalarView(changed)).uppercased().unicodeScalars)
                    case 3: changed = Array(String(String.UnicodeScalarView(changed)).lowercased().unicodeScalars)
                    default: if at < changed.count { changed.replaceSubrange(at...at, with: pool[random(pool.count)].unicodeScalars) }
                    }
                    let made = String(String.UnicodeScalarView(changed))
                    if !made.isEmpty { out += "\(locale)\t\(kind)\t\(made)\n" }
                }
            }
            for text in ["EUR 5", "5 EUR", "eur 5", "US$5", "$5", "$ 5", "5 $", "5 US dollars", "5 euros", "\u{20AC}5", "5\u{A0}\u{20AC}",
                         "\u{A5}5", "\u{FFE5}5", "JP\u{A5}5", "CHF 5", "5 CHF", "Rs 5", "\u{20B9}5", "\u{FF04}5", "5", "\u{20AC}", "XYZ 5",
                         "GBP5", "\u{A3}5", "5.00 USD", "USD5.00", "-\u{20AC}5", "\u{20AC}-5", "(\u{20AC}5)"] {
                out += "\(locale)\t\(kind)\t\(text)\n"
            }
        }
        print(out, terminator: "")
    }
case "numberparse":
    // icu4s-verify numberparse     standard input: lines of numberparse-texts
    // Each line of the output: the line, then "ok <end> <value>" or "fail <end>" (end: ICU4C's parse position, or its
    // error index), the value as a decimal, NaN, Infinity or -Infinity.
    var rules: [String: NumberParseRules] = [:]
    var out = ""
    while let line = readLine() {
        let fields = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard fields.count == 3 else { continue }
        let key = fields[0] + "\t" + fields[1]
        let parser = rules[key] ?? {
            if fields[1].hasPrefix("currency ") {
                let code = String(fields[1].dropFirst(9))
                let formatter = LoadedData.full.currencyFormat.currencyFormatter(currencyCode: code, inLocaleIdentifier: fields[0])
                let made = CurrencyParser(formatter, code: code, tables: LoadedData.full.currencyFormat, locale: fields[0]).rules
                rules[key] = made
                return made
            }
            let made = fields[1] == "percent"
                ? NumberParseRules(writer: LoadedData.full.numberFormat.percentFormatter(inLocaleIdentifier: fields[0]).writer)
                : NumberParseRules(writer: LoadedData.full.numberFormat.decimalFormatter(inLocaleIdentifier: fields[0]).writer)
            rules[key] = made
            return made
        }()
        let result = parser.parse(fields[2])
        let value = result.special ?? result.value?.description ?? "?"
        let currency = result.currency.map { " " + $0 } ?? ""
        out += line + "\t" + (result.success ? "ok \(result.end) \(value)\(currency)" : "fail \(result.end)") + "\n"
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")
case "formatters":
    // icu4s-verify formatters <cases file>     standard input: one locale on each line
    // A case: the formatter ("decimal off", "percent approximate", "currency EUR long", "units meter short"), the
    // skeleton of ICU4C (not read here), the number as DecimalNumber reads it (Verification/formatter_cases.py).
    // Each line of the output: locale, formatter, number, the text.
    // The skeleton may be empty (a Double that is not a number, with no digits to give ICU4C): keep empty columns.
    let cases = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n")
        .map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
    while let locale = readLine() {
        var out = "", made: [String: any SmallNumberFormatter] = [:]
        for fields in cases {
            let text: String?
            if fields[0].hasPrefix("range ") {
                text = smallNumberFormatterCase(fields[0], fields[2], locale: locale)
            } else {
                let formatter = made[fields[0]] ?? smallNumberFormatterValue(fields[0], locale: locale)
                made[fields[0]] = formatter
                // NaN and the infinities go to format(_: Double), the rest as DecimalNumber reads them.
                switch fields[2] {
                case "NaN": text = formatter.format(Double.nan)
                case "Infinity": text = formatter.format(Double.infinity)
                case "-Infinity": text = formatter.format(-Double.infinity)
                default: text = DecimalNumber(fields[2]).map { formatter.format($0) }
                }
            }
            out += "\(locale)\t\(fields[0])\t\(fields[2])\t\(text ?? "ERROR")\n"
        }
        print(out, terminator: "")
    }
case "fieldset-ranges":
    // icu4s-verify fieldset-ranges <field sets file> <pairs file> <calendar>     standard input: one locale on each line
    // DateRangeFormatter with the field sets of decision 108; a line of the pairs file is 2 instants ("a b"). The output
    // is as that of "fieldsets", with the pair as the instant.
    let sets = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let pairs = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let calendar = arguments[3]
    while let locale = readLine() {
        var out = ""
        for set in sets {
            let format = fieldSetRangeFormatter(set, calendar: calendar, locale: locale)
            for pair in pairs {
                let ends = pair.split(separator: " ").map { Double($0)! }
                out += "\(locale)\t\(calendar)\t\(set)\t\(pair)\t\(format?(ends[0], ends[1]) ?? "ERROR")\n"
            }
        }
        print(out, terminator: "")
    }
case "properties":
    // icu4s-verify properties
    // Every Unicode property of the module UnicodeProperties, code point by code point, as ranges (see
    // Verification/oracle/icu_properties.cpp): "<UProperty>\t<start-end:value,...>"; numeric values as the bits of the
    // double in hexadecimal; script extensions as the scripts.
    // Not the names of properties, nor the character names (decision 177: "icu4s-verify names").
    for (kind, code, type, property) in Registry.propertyKinds where type != "names" && type != "charnames" {
        let (table, list) = data.table(kind)
        var value: (UInt32) -> String
        switch type {
        case "binary":
            let set = CodePointSet(table, list, kind: code, name: kind, property: property)
            value = { set.contains($0) ? "1" : "" }
        case "int":
            let map = CodePointMap(table, list, kind: code, name: kind, property: property)
            value = { let v = map.value($0); return v == 0 ? "" : String(v) }
        case "numeric":
            let numbers = NumericValues(table, list, kind: code, name: kind)
            value = { numbers.value($0).map { String($0.bitPattern, radix: 16) } ?? "" }
        case "age":
            let ages = CharacterAges(table, list, kind: code, name: kind)
            value = { ages.age($0).map { "\($0.major).\($0.minor)" } ?? "" }
        default:
            let extensions = ScriptExtensions(table, list, kind: code, name: kind)
            value = { extensions.scriptCodes($0).map { $0.map(String.init).joined(separator: " ") } ?? "" }
        }
        var parts: [String] = [], start: UInt32 = 0, current = value(0)
        for c in UInt32(1)...0x110000 {
            let v = c <= 0x10FFFF ? value(c) : "end"
            if v != current {
                if !current.isEmpty { parts.append(String(start, radix: 16, uppercase: true) + "-" + String(c - 1, radix: 16, uppercase: true) + ":" + current) }
                start = c
                current = v
            }
        }
        print("\(property)\t\(parts.joined(separator: ","))")
    }

case "unicodeset":
    // icu4s-verify unicodeset      standard input: one pattern on each line
    // What the module UnicodeSets makes of each pattern (see Verification/oracle/icu_unicodeset.cpp).
    let source = PropertySource(Registry.propertyKinds.map { row in
        let (table, locales) = data.table(row.kind)
        return (row.property, row.code, row.kind, row.type, table, locales)
    })
    var number = 0
    var out = ""
    while let line = readLine(strippingNewline: true) {
        number += 1
        guard let set = try? UnicodeSet(pattern: line, properties: source) else { out += "\(number)\terror\n"; continue }
        let ranges = set.ranges.map { String($0.lowerBound, radix: 16, uppercase: true) + "-" + String($0.upperBound, radix: 16, uppercase: true) }.joined(separator: ",")
        let strings = set.multiCodePointStrings.map { s in s.isEmpty ? "{}" : s.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ") }.joined(separator: ",")
        out += "\(number)\t\(set.pattern)|\(ranges)|\(strings)\n"
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "idna":
    // icu4s-verify idna      standard input: one text on each line, as hexadecimal code points
    // What the module IDNA gives (see Verification/oracle/icu_idna.cpp).
    let sets: [UInt32] = [0x30, 0, 0x7E, 0x4E, 0x3C]
    let processors = sets.map { data.idnaData.converter(options: DomainNameConverter.Options(rawValue: $0)) }
    var number = 0
    var out = ""
    while let line = readLine() {
        number += 1
        var scalars = String.UnicodeScalarView()
        for hex in line.split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(hex, radix: 16)!)!) }
        let text = String(scalars)
        for (o, processor) in processors.enumerated() {
            for (name, result) in [("nameToASCII", processor.toASCII(text)), ("nameToUnicode", processor.toUnicode(text)),
                                   ("labelToASCII", processor.labelToASCII(text)), ("labelToUnicode", processor.labelToUnicode(text))] {
                let units = result.text.utf16.map { String($0, radix: 16, uppercase: true) }.joined(separator: ".")
                out += "\(number)\t\(String(sets[o], radix: 16, uppercase: true))\t\(name)\t\(units) \(String(result.errors.rawValue, radix: 16, uppercase: true)) \(result.isTransitionalDifferent ? 1 : 0)\n"
            }
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "spoof":
    // icu4s-verify spoof      standard input: identifiers and pairs id1/id2 (see Verification/oracle/icu_spoof.cpp)
    let checker = data.spoofData.spoofChecker()
    let bidi = data.spoofBidiData
    let directions: [(String, SpoofChecker.ParagraphDirection)] = [("L", .leftToRight), ("R", .rightToLeft)]
    func hex(_ text: String) -> String { text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ") }
    func text(_ hex: Substring) -> String {
        var scalars = String.UnicodeScalarView()
        for part in hex.split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(part, radix: 16)!)!) }
        return String(scalars)
    }
    var number = 0
    var out = ""
    while let line = readLine() {
        number += 1
        let parts = line.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2 {
            out += "\(number)\tconfusable\t\(String(checker.areConfusable(text(parts[0]), text(parts[1])).rawValue, radix: 16, uppercase: true))\n"
            for (name, direction) in directions {
                let result = bidi.areBidiConfusable(text(parts[0]), text(parts[1]), direction: direction, checker: checker)
                out += "\(number)\tbidiconfusable \(name)\t\(String(result.rawValue, radix: 16, uppercase: true))\n"
            }
            continue
        }
        let id = text(parts[0])
        let result = checker.check(id)
        let level = result.restrictionLevel.map { String($0.rawValue, radix: 16, uppercase: true) } ?? "0"
        out += "\(number)\tcheck\t\(String(result.checks.rawValue, radix: 16, uppercase: true)) \(level) \(result.digitSets.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: ","))\n"
        out += "\(number)\tskeleton\t\(hex(checker.skeleton(id)))\n"
        for (name, direction) in directions { out += "\(number)\tbidiskeleton \(name)\t\(hex(bidi.bidiSkeleton(id, direction: direction, checker: checker)))\n" }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "alphaindex":
    // icu4s-verify alphaindex <names file>      standard input: one locale on each line
    // The labels of the alphabetic index of each locale and the bucket of each name (see Verification/oracle/icu_alphaindex.cpp).
    let names = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    var out = ""
    while let locale = readLine() {
        let index = data.alphabeticIndexData.index(inLocaleIdentifier: locale)
        out += "\(locale)\tlabels\t\(zip(index.labels, index.labelTypes).map { "\($0)|\($1.rawValue)" }.joined(separator: " "))\n"
        for (n, name) in names.enumerated() { out += "\(locale)\t\(n + 1)\t\(index.bucketIndex(of: name))\n" }
        // With the labels of English, and the sections of the names (decision 155).
        let english = data.alphabeticIndexEnglishData.index(inLocaleIdentifier: locale)
        out += "\(locale)\tlabels-english\t\(zip(english.labels, english.labelTypes).map { "\($0)|\($1.rawValue)" }.joined(separator: " "))\n"
        for (n, name) in names.enumerated() { out += "\(locale)\te\(n + 1)\t\(english.bucketIndex(of: name))\n" }
        for (b, section) in index.sections(of: names.enumerated(), name: \.element).enumerated() {
            out += "\(locale)\tsection\t\(b)\t\(section.label)\t\(section.items.map { String($0.offset + 1) }.joined(separator: ","))\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "charsetdetection":
    // icu4s-verify charsetdetection      standard input: hexadecimal bytes on each line (see Verification/oracle/icu_charsetdetection.cpp)
    let detectors = [("default", data.charsetDetectionData.detector()), ("strip", data.charsetDetectionData.detector(stripTags: true))]
    var number = 0
    var out = ""
    while let line = readLine() {
        number += 1
        let bytes = line.split(separator: " ").map { UInt8($0, radix: 16)! }
        for (name, detector) in detectors {
            let matches = detector.detectAll(bytes)
            out += "\(number)\t\(name)\t\(matches.isEmpty ? "none" : matches.map { "\($0.name)|\($0.language?.code ?? "")|\($0.confidence)" }.joined(separator: " "))\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "regex-swift":
    // icu4s-verify regex-swift <regextst.txt>      ICU4C's data-driven regular expression tests (test/testdata/regextst.txt)
    // on Swift's own Regex (the standard library), with ICU4C's semantics where Swift has an option for them: code points
    // (unicodeScalar), simple word boundaries, the flags i x s m as inline options, Q as a verbatim pattern. Cases with
    // regions (<r>), bounds (a b), \\N{...} names or flags without a counterpart are skipped. Decision 143.
    let text = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8)
    var counts: [String: Int] = [:]
    var shown = 0
    func quoted(_ line: inout Substring) -> String? {
        line = line.drop { $0 == " " || $0 == "\t" }
        guard let q = line.first, q == "\"" || q == "'" || q == "/" else { return nil }
        let rest = line.dropFirst()
        guard let end = rest.firstIndex(of: q) else { return nil }
        let value = String(rest[..<end])
        line = rest[rest.index(after: end)...]
        return value
    }
    for (number, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
        var line = Substring(raw.hasSuffix("\r") ? raw.dropLast() : raw)
        guard let pattern = quoted(&line) else { continue }
        line = line.drop { $0 == " " || $0 == "\t" }
        let flags = String(line.prefix { !$0.isWhitespace && $0 != "\"" && $0 != "'" && $0 != "/" })
        line = line.dropFirst(flags.count)
        guard let tagged = quoted(&line) else { counts["unreadable", default: 0] += 1; continue }
        if tagged.contains("<r>") || flags.contains(where: { "abtdvyYzZDe".contains($0) }) || pattern.contains("\\N{") {
            counts["skipped", default: 0] += 1
            continue
        }
        // The input: ICU4C's unescape, then the tags <n> and </n> out, with their UTF-16 offsets.
        let input = unescapedText(tagged)
        var starts: [Int: Int] = [:], ends: [Int: Int] = [:]
        var plain = String.UnicodeScalarView()
        var utf16 = 0
        let scalars = Array(input.unicodeScalars)
        var i = 0
        while i < scalars.count {
            if scalars[i] == "<" {
                var j = i + 1
                let close = j < scalars.count && scalars[j] == "/"
                if close { j += 1 }
                var digits = ""
                while j < scalars.count, ("0"..."9").contains(scalars[j]) { digits.unicodeScalars.append(scalars[j]); j += 1 }
                if !digits.isEmpty, j < scalars.count, scalars[j] == ">", let n = Int(digits) {
                    if close { ends[n] = utf16 } else { starts[n] = utf16 }
                    i = j + 1
                    continue
                }
            }
            plain.append(scalars[i])
            utf16 += scalars[i].utf16.count
            i += 1
        }
        let subject = String(plain)
        var options = ""
        for (flag, inline) in [("i", "i"), ("x", "x"), ("s", "s"), ("m", "m")] where flags.contains(flag) { options += inline }
        let regex: Regex<AnyRegexOutput>
        do {
            if flags.contains("Q") {
                regex = Regex(verbatim: pattern).matchingSemantics(.unicodeScalar)
            } else {
                regex = try Regex((options.isEmpty ? "" : "(?\(options))") + pattern).matchingSemantics(.unicodeScalar).wordBoundaryKind(.simple)
            }
        } catch {
            counts[flags.contains("E") ? "same (both refuse the pattern)" : "Swift refuses a pattern that ICU4C takes", default: 0] += 1
            if !flags.contains("E") && CommandLine.arguments.count > 4 { print("refused, line \(number + 1): \(pattern)") }
            continue
        }
        if flags.contains("E") { counts["Swift takes a pattern that ICU4C refuses", default: 0] += 1; continue }
        var finds = 1
        for d in 2...9 where flags.contains(String(d)) { finds = d }
        var match: Regex<AnyRegexOutput>.Match? = nil
        if flags.contains("M") {
            match = try? regex.wholeMatch(in: subject)
        } else if flags.contains("L") {
            match = try? regex.prefixMatch(in: subject)
        } else {
            var found = 0
            for m in subject.matches(of: regex) {
                found += 1
                if found == finds { match = m; break }
            }
        }
        func offset(_ index: String.Index) -> Int { subject.utf16.distance(from: subject.startIndex, to: index) }
        var same = (match != nil) == (starts[0] != nil)
        if same, let match, !flags.contains("G") {
            for (n, start) in starts {
                guard n < match.output.count, let range = match.output[n].range, offset(range.lowerBound) == start, offset(range.upperBound) == ends[n] else {
                    same = false
                    break
                }
            }
            for n in 1..<max(match.output.count, 1) where starts[n] == nil && match.output[n].range != nil { same = false }
        }
        counts[same ? "same" : "different", default: 0] += 1
        if !same && shown < Int(CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "0")! {
            shown += 1
            print("line \(number + 1): \"\(pattern)\" \(flags) \"\(tagged)\"")
        }
    }
    for (name, count) in counts.sorted(by: { $0.value > $1.value }) { print("\(count)\t\(name)") }

case "translit-deps":
    // icu4s-verify translit-deps <identifiers>      for each identifier, forward and reverse: the names of the values of
    // the kind transliteration that making it reads (all scripts of its Any transliterators too). DataBuild reads it.
    let ids = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let translitData = data.transliterationData
    let properties = data.propertySource
    for id in ids {
        for direction in [TransliterationDirection.forward, .reverse] {
            startTransliterationTrace()
            if let t = try? Transliterator(id, direction: direction, data: translitData, properties: properties) { t.loadAllScripts() }
            let names = endTransliterationTrace()
            print("\(direction == .forward ? "F" : "R")\t\(id)\t\(names.sorted().joined(separator: "\t"))")
        }
    }

case "translit-sets":
    // icu4s-verify translit-sets <identifiers>      the property expressions of the rules of these identifiers, forward and
    // reverse ("[:Greek:]", "\\p{Lu}"), each with its set as a pattern without properties (decision 144). DataBuild reads it.
    let ids = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let translitData = data.transliterationData
    let properties = data.propertySource
    startTransliterationSetMisses()
    for id in ids {
        for direction in [TransliterationDirection.forward, .reverse] {
            if let t = try? Transliterator(id, direction: direction, data: translitData, properties: properties) { t.loadAllScripts() }
        }
    }
    for expression in endTransliterationSetMisses().sorted() {
        let set = try! UnicodeSet(pattern: expression, properties: properties)
        print("\(expression)\t\(set.pattern)")
    }

case "translit":
    // icu4s-verify translit <identifiers> <texts>      each identifier on each text (see work/translit/run.cpp)
    let ids = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let texts = try! String(contentsOfFile: CommandLine.arguments[3], encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        .map { unescapedText(String($0)) }
    let translitData = data.transliterationData
    let properties = data.propertySource
    var out = ""
    for id in ids {
        let t: Transliterator
        // A line "@<path>" is a file of rules (for work on the port).
        do {
            t = id.hasPrefix("@") ? try Transliterator(rules: String(contentsOfFile: String(id.dropFirst()), encoding: .utf8), data: translitData, properties: properties)
                : try Transliterator(id, direction: CommandLine.arguments.count > 4 ? .reverse : .forward, data: translitData, properties: properties)
        } catch {
            FileHandle.standardError.write("\(id): \(error)\n".data(using: .utf8)!)
            for i in texts.indices { print("\(id)\t\(i + 1)\tU_INVALID_ID") }
            continue
        }
        for (i, text) in texts.enumerated() {
            let result = t.transliterate(text).replacingOccurrences(of: "\t", with: "\\t").replacingOccurrences(of: "\n", with: "\\n")
            out += "\(id)\t\(i + 1)\t\(result)\n"
        }
        print(out, terminator: ""); out = ""
    }

case "translit-rules":
    // icu4s-verify translit-rules <rules> <texts>     each line of <rules> a rule set: for each text "<line>\t<n>\t<result>",
    // or "<line>\t0\tERROR" when the rules do not parse (see Verification/oracle/icu_translit.cpp, rules)
    let rules = try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let texts = try! String(contentsOfFile: CommandLine.arguments[3], encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        .map { unescapedText(String($0)) }
    let translitData = data.transliterationData
    let properties = data.propertySource
    var out = ""
    for (r, rule) in rules.enumerated() where r < rules.count - 1 || !rule.isEmpty {
        guard let t = try? Transliterator(rules: rule, data: translitData, properties: properties) else {
            out += "\(r + 1)\t0\tERROR\n"
            continue
        }
        for (i, text) in texts.enumerated() {
            let result = t.transliterate(text).replacingOccurrences(of: "\t", with: "\\t").replacingOccurrences(of: "\n", with: "\\n")
            out += "\(r + 1)\t\(i + 1)\t\(result)\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "stringprep":
    // icu4s-verify stringprep      standard input: one text on each line (see Verification/oracle/icu_stringprep.cpp)
    let files = ["rfc3491", "rfc3530cs", "rfc3530csci", "rfc3530mixp", "rfc3722", "rfc3920node", "rfc3920res", "rfc4011", "rfc4013", "rfc4505", "rfc4518", "rfc4518ci"]
    let profiles = files.map { data.stringPrepProfile($0) }
    var number = 0
    var out = ""
    while let line = readLine() {
        number += 1
        let both = line.hasPrefix("*")
        var scalars = String.UnicodeScalarView()
        for hex in line.split(separator: " ") where hex != "*" { scalars.append(Unicode.Scalar(UInt32(hex, radix: 16)!)!) }
        let text = String(scalars)
        for (f, profile) in profiles.enumerated() {
            for option in 0..<(both ? 2 : 1) {
                out += "\(number)\t\(files[f])\t\(option)\t"
                do {
                    let result = try profile.prepareReportingOffset(text, allowUnassigned: option == 1)
                    out += result.utf16.map { String($0, radix: 16, uppercase: true) }.joined(separator: ".") + "\n"
                } catch {
                    switch error.error {
                    case .unassigned: out += "U_STRINGPREP_UNASSIGNED_ERROR \(error.offset)\n"
                    case .prohibited: out += "U_STRINGPREP_PROHIBITED_ERROR \(error.offset)\n"
                    case .bidi: out += "U_STRINGPREP_CHECK_BIDI_ERROR \(error.offset)\n"
                    }
                }
            }
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "gender":
    // icu4s-verify gender      standard input: one locale on each line (see Verification/oracle/icu_gender.cpp)
    let lists = ["", "m", "f", "o", "mm", "ff", "oo", "mf", "fm", "mo", "fo", "om", "of", "mmf", "ffm", "fff", "mmm", "fmo"]
    var out = ""
    while let locale = readLine() {
        let info = data.genderData.listGender(inLocaleIdentifier: locale)
        for list in lists {
            let genders = list.map { $0 == "m" ? Gender.male : $0 == "f" ? .female : .other }
            out += "\(locale)\t\(list.isEmpty ? "-" : list)\t\(info.gender(of: genders).rawValue)\n"
        }
    }
    print(out, terminator: "")

case "messageformat":
    // icu4s-verify messageformat <cases file> [zone]      standard input: one locale on each line (see Verification/oracle/icu_messageformat.cpp)
    // With a zone (decision 157), dates are in that time zone, else in UTC.
    let zone = arguments.count > 2 ? data.timeZones.zone(identifier: arguments[2]) : nil
    let cases = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: true)
        .filter { !$0.hasPrefix("#") }.map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
    var out = ""
    while let locale = readLine() {
        for (n, fields) in cases.enumerated() {
            var positional: [MessageArgument] = [], named: [String: MessageArgument] = [:]
            for var token in fields.dropFirst() {
                var name: String? = nil
                if let eq = token.firstIndex(of: "="), let colon = token.firstIndex(of: ":"), eq < colon {
                    name = String(token[..<eq])
                    token = String(token[token.index(after: eq)...])
                }
                let value = String(token.dropFirst(2))
                let argument: MessageArgument
                switch token.first {
                case "s": argument = .string(value)
                case "d": argument = .double(Double(value)!)
                case "i": argument = .int(Int(value)!)
                default: argument = .date(secondsSince1970: Double(value)!)
                }
                if let name { named[name] = argument } else { positional.append(argument) }
            }
            let result: String
            do {
                let format = try data.messageFormatData.messageFormat(fields[0], inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0, timeZone: zone)
                result = named.isEmpty ? try format.format(positional) : try format.format(named: named)
            } catch {
                result = "ERROR"
            }
            out += "\(locale)\t\(n + 1)\t\(result)\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "bidi":
    // icu4s-verify bidi      standard input: one text on each line, as hexadecimal code points
    // What the module Bidi gives in 3 directions (see Verification/oracle/icu_bidi.cpp): the paragraphs, the levels of
    // each paragraph as a line ("x" for what X9 removes), the visual order of each paragraph without those.
    let resolver = data.bidiData.resolver()
    let properties = data.bidiData.properties
    var number = 0
    var out = ""
    while let line = readLine() {
        number += 1
        var scalars = String.UnicodeScalarView()
        for hex in line.split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(hex, radix: 16)!)!) }
        let removed = scalars.map { properties.bidiClass($0.value).isRemovedByX9 }
        for (name, direction) in [("ltr", BidiDirection.leftToRight), ("rtl", .rightToLeft), ("auto", .auto)] {
            let text = resolver.resolve(String(scalars), direction: direction)
            var levels: [String] = [], order: [String] = []
            // Through the public API (indices of the text), turned into offsets of Unicode scalars for the comparison.
            for paragraph in text.paragraphs {
                let range = text.offsets(paragraph.range)
                var lineLevels = [UInt8](repeating: 0, count: range.count)
                for run in text.runs(paragraph.range) { for i in text.offsets(run.range) { lineLevels[i - range.lowerBound] = run.level } }
                for (offset, level) in lineLevels.enumerated() { levels.append(removed[range.lowerBound + offset] ? "x" : String(level)) }
                order += text.visualOrder(paragraph.range).map(text.offset).filter { !removed[$0] }.map(String.init)
            }
            let paragraphs = text.paragraphs.map { text.offsets($0.range) }.enumerated()
                .map { "\($1.lowerBound)-\($1.upperBound):\(text.paragraphs[$0].level)" }.joined(separator: ",")
            out += "\(number)\t\(name)\t\(paragraphs)\t\(levels.joined(separator: " "))\t\(order.joined(separator: " "))\n"
        }
        if out.utf8.count > 1 << 16 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "search":
    // icu4s-verify search <cases file>      standard input: one locale on each line (see Verification/oracle/icu_search.cpp)
    // The collation search of the module CollationSearch (decision 169): the first, the last and every match of each
    // case in 4 sets of options, in UTF-16 code units.
    let cases = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        .map { $0.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false).map(String.init) }
    let sets: [(String, Collator.Options)] = [("primary", Collator.Options(strength: .primary)), ("secondary", Collator.Options(strength: .secondary)),
        ("tertiary", Collator.Options(strength: .tertiary)), ("shifted", Collator.Options(strength: .primary, ignoresPunctuation: true)), ("identical", Collator.Options(strength: .identical))]
    while let locale = readLine() {
        var out = ""
        for (name, options) in sets {
            let collator = LocaleKeywords(locale).values["co"] == nil ? data.collationTables.collator(options, inLocaleIdentifier: locale)
                : data.collationTypeTables.collator(options, inLocaleIdentifier: locale)
            for (number, fields) in cases.enumerated() {
                let pattern = fields[0], text = fields.count > 1 ? fields[1] : ""
                func span(_ range: Range<String.Index>?) -> String {
                    guard let range else { return "none" }
                    return "\(text.utf16.distance(from: text.startIndex, to: range.lowerBound))-\(text.utf16.distance(from: text.startIndex, to: range.upperBound))"
                }
                let all = collator.ranges(of: pattern, in: text).map { span($0) }
                out += "\(locale)\t\(name)\t\(number + 1)\t\(span(collator.firstRange(of: pattern, in: text)))\t\(span(collator.lastRange(of: pattern, in: text)))\t\(all.isEmpty ? "none" : all.joined(separator: ","))\n"
            }
        }
        print(out, terminator: "")
    }

case "collate":
    // icu4s-verify collate <strings file> [implicithan]     standard input: one locale on each line
    // With "implicithan": ICU4C's other root (decision 168; the oracle then runs with that root in ICU_DATA).
    // The sort keys of the collator of each locale with 8 sets of options (see Verification/oracle/icu_collation.cpp).
    // Each line of the output: locale, options, the number of the string, the key in hexadecimal, and compare of the
    // string before it (cyclic) with it and of it with the string 7 places on (-1, 0, 1).
    let strings = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let sets: [(String, Collator.Options)] = [("default", Collator.Options()), ("primary", Collator.Options(strength: .primary)),
        ("secondary", Collator.Options(strength: .secondary)), ("shifted", Collator.Options(ignoresPunctuation: true)),
        ("numeric", Collator.Options(numeric: true)), ("upperFirst", Collator.Options(caseFirst: .upperFirst)),
        ("caseLevel", Collator.Options(caseLevel: true)), ("identical", Collator.Options(strength: .identical))]
    while let locale = readLine() {
        var out = ""
        for (name, options) in sets {
            // An identifier with the keyword "co" takes its collation type (the kind collation/types).
            let implicithan = arguments.count > 2 && arguments[2] == "implicithan"
            let collator = LocaleKeywords(locale).values["co"] == nil
                ? (implicithan ? data.implicithanCollationTables : data.collationTables).collator(options, inLocaleIdentifier: locale)
                : (implicithan ? data.implicithanCollationTypeTables : data.collationTypeTables).collator(options, inLocaleIdentifier: locale)
            func order(_ a: String, _ b: String) -> Int {
                switch collator.compare(a, b) { case .ascending: return -1; case .same: return 0; case .descending: return 1 }
            }
            for (number, string) in strings.enumerated() {
                let previous = strings[(number + strings.count - 1) % strings.count], further = strings[(number + 7) % strings.count]
                out += "\(locale)\t\(name)\t\(number + 1)\t\(collator.sortKey(string).map { String(format: "%02X", $0) }.joined()) \(order(previous, string)) \(order(string, further))\n"
            }
        }
        print(out, terminator: "")
    }

case "casemap":
    // icu4s-verify casemap <texts file | all>     standard input: one locale on each line
    // Lower case, upper case, title case (with the boundaries of the locale's WordSegmenter, as ICU4C's u_strToTitle),
    // folding (default and Turkic) of each text, or of every code point alone ("all"); see
    // Verification/oracle/icu_casemap.cpp. Each line of the output: locale, form, the number of the text (or the code point),
    // the result as code points.
    let mapper = data.caseMapData.caseMapper(), titles = data.titleCaseMapData.titlecaseMapper()
    func hex(_ text: String) -> String { text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ") }
    let all = arguments[1] == "all"
    let texts = all ? [] : try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        let words = data.wordSegmentation.segmenter(inLocaleIdentifier: locale)
        func line(_ key: String, _ text: String) {
            out += "\(locale)\tlower\t\(key)\t\(hex(mapper.lowercase(text, locale: locale)))\n"
            out += "\(locale)\tupper\t\(key)\t\(hex(mapper.uppercase(text, locale: locale)))\n"
            out += "\(locale)\ttitle\t\(key)\t\(hex(titles.titlecase(text, boundaries: words.segment(text), locale: locale)))\n"
            out += "\(locale)\tfold\t\(key)\t\(hex(mapper.fold(text)))\n"
            out += "\(locale)\tfoldTurkic\t\(key)\t\(hex(mapper.fold(text, turkic: true)))\n"
        }
        if all {
            for value in UInt32(0)...0x10FFFF { if let scalar = Unicode.Scalar(value) { line(String(value, radix: 16, uppercase: true), String(scalar)) } }
        } else {
            for (number, text) in texts.enumerated() { line(String(number + 1), text) }
        }
        print(out, terminator: "")
    }

case "segment":
    // icu4s-verify segment <texts file>     standard input: one locale on each line
    // Grapheme clusters, words, sentences, lines (the locale's default style) of each text (one on each line, with \n for a line break), in each locale (see
    // Verification/oracle/icu_segment.cpp). Each line of the output: locale, kind, the number of the text, the boundaries
    // as offsets in UTF-16 units (with the rule status of each for words: offset/status).
    // The escapes are read by Unicode scalars, as the oracle reads them by bytes: replacingOccurrences compares characters,
    // and misses "\\n" when a combining character follows the "n" (2026-11-25, found by the monkey texts).
    // As the oracle reads them: a backslash before n, r or t is that control character; any other backslash is itself,
    // and the character after it is read on its own (2026-11-25: "\\\\r" was read as 2 backslashes and "r" here, as a
    // backslash and a carriage return by the oracle).
    let texts = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map { line -> String in
        var out = String.UnicodeScalarView()
        let scalars = Array(line.unicodeScalars)
        var i = 0
        while i < scalars.count {
            if scalars[i] == "\\", i + 1 < scalars.count, let control = ["n": "\n", "r": "\r", "t": "\t"][scalars[i + 1]] as Unicode.Scalar? {
                out.append(control)
                i += 2
            } else {
                out.append(scalars[i])
                i += 1
            }
        }
        return String(out)
    }
    func utf16Offsets(_ text: String, _ indexes: [String.Index]) -> [Int] { indexes.map { text.utf16.distance(from: text.startIndex, to: $0) } }
    let grapheme = data.graphemeSegmentation.segmenter()
    while let line = readLine() {
        var out = ""
        // "en-u-ss-standard": no sentence break after the abbreviations of en (overnight T7), as the oracle's locale keyword
        // (BCP 47, decision 214).
        let keywords = LocaleKeywords(line)
        let locale = line, base = keywords.base, abbreviations = keywords["ss"] == "standard"
        let word = data.wordSegmentation.segmenter(inLocaleIdentifier: base)
        let sentence = abbreviations
            ? data.sentenceAbbreviationSegmentation.segmenter(inLocaleIdentifier: base, breaksAfterAbbreviations: false)
            : data.sentenceSegmentation.segmenter(inLocaleIdentifier: base)
        let line = data.lineSegmentation.segmenter(inLocaleIdentifier: base)
        for (number, text) in texts.enumerated() {
            out += "\(locale)\tgrapheme\t\(number + 1)\t\(utf16Offsets(text, grapheme.segment(text)).map(String.init).joined(separator: " "))\n"
            let statuses = [0] + word.ruleStatuses(text)
            out += "\(locale)\tword\t\(number + 1)\t\(zip(utf16Offsets(text, word.segment(text)), statuses).map { "\($0)/\($1)" }.joined(separator: " "))\n"
            out += "\(locale)\tsentence\t\(number + 1)\t\(utf16Offsets(text, sentence.segment(text)).map(String.init).joined(separator: " "))\n"
            let lineStatuses = [0] + line.ruleStatuses(text)
            out += "\(locale)\tline\t\(number + 1)\t\(zip(utf16Offsets(text, line.segment(text)), lineStatuses).map { "\($0)/\($1)" }.joined(separator: " "))\n"
        }
        print(out, terminator: "")
    }

case "regex-sets":
    // icu4s-verify regex-sets <cases file>: a UnicodeSet in Swift's Regex (decision 178), as Verification/oracle/icu_regex_sets.cpp:
    // every match of Regex { OneOrMore(set) } (searched by Unicode scalars, as ICU4C), in UTF-16 code units.
    var number = 0
    for line in try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
        number += 1
        let fields = line.split(separator: "\t", maxSplits: 1).map(String.init)
        // The text's \uXXXX escapes.
        var text = ""
        var rest = Substring(fields[1])
        while let r = rest.range(of: "\\u") {
            text += rest[..<r.lowerBound]
            let hex = rest[r.upperBound...].prefix(4)
            text.unicodeScalars.append(Unicode.Scalar(UInt32(hex, radix: 16)!)!)
            rest = rest[rest.index(r.upperBound, offsetBy: 4)...]
        }
        text += rest
        guard let set = try? UnicodeSet(pattern: fields[0], properties: data.propertySource) else { print("\(number)\tERROR"); continue }
        let regex = Regex { OneOrMore(set) }.matchingSemantics(.unicodeScalar)
        let matches = text.matches(of: regex).map { "\(text.utf16.distance(from: text.startIndex, to: $0.range.lowerBound))-\(text.utf16.distance(from: text.startIndex, to: $0.range.upperBound))" }
        print("\(number)\t\(matches.isEmpty ? "none" : matches.joined(separator: ","))")
    }

case "names":
    // icu4s-verify names: the character names of every code point (decision 177), as Verification/oracle/icu_names.cpp.
    let names = data.characterNames
    func lookup(_ name: String) -> String {
        name.isEmpty ? "" : names.codePoint(named: name).map { String($0, radix: 16, uppercase: true) } ?? "-"
    }
    var out = ""
    for c in UInt32(0)...0x10FFFF {
        let name = names.name(of: c) ?? "", alias = Unicode.Scalar(c).flatMap { names.nameAlias(of: $0) } ?? ""
        let extended = names.extendedName(of: c)
        let loose = String(name.map { $0 == " " ? "_" : Character($0.lowercased()) })
        out += "\(String(c, radix: 16, uppercase: true))\t\(name)\t\(alias)\t\(extended)\t\(lookup(name))\t\(lookup(alias))\t\(lookup(extended))\t\(lookup(loose))\n"
        if out.utf8.count > 1 << 20 { print(out, terminator: ""); out = "" }
    }
    print(out, terminator: "")

case "bench":
    // icu4s-verify bench <strings file> <texts file>: the speed of the operations of Verification/oracle/icu_bench.cpp
    // (decision 176), on the same inputs; each line: the operation, nanoseconds for one (the best of 5 runs), a checksum.
    let strings = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let texts = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    func run(_ name: String, _ count: Int, _ body: () -> Int) {
        var best = Double.infinity, sum = 0
        for _ in 0..<5 {
            let start = ContinuousClock.now
            sum = body()
            let elapsed = ContinuousClock.now - start
            best = min(best, Double(elapsed.components.seconds) * 1e9 + Double(elapsed.components.attoseconds) / 1e9)
        }
        print("\(name)\t\(String(format: "%.1f", best / Double(count)))\t\(sum)")
    }
    for locale in ["en", "de", "ja", "zh"] {
        let c = data.collationTables.collator(inLocaleIdentifier: locale)
        run("compare-\(locale)", strings.count * strings.count * 10) {
            var s = 0
            for _ in 0..<10 { for a in strings { for b in strings { switch c.compare(a, b) { case .ascending: s -= 1; case .same: break; case .descending: s += 1 } } } }
            return s
        }
        run("sortkey-\(locale)", strings.count * 20) {
            var s = 0
            for _ in 0..<20 { for a in strings { s += c.sortKey(a).count } }
            return s
        }
    }
    let nfc = data.canonicalNormalization.composingNormalizer(), nfd = data.canonicalNormalization.decomposingNormalizer()
    let all = texts + texts.map { nfd.normalize($0) }
    run("nfc", all.count * 1000) { var s = 0; for _ in 0..<1000 { for t in all { s += nfc.normalize(t).utf16.count } }; return s }
    run("nfd", all.count * 1000) { var s = 0; for _ in 0..<1000 { for t in all { s += nfd.normalize(t).utf16.count } }; return s }
    run("nfc-isNormalized", all.count * 1000) { var s = 0; for _ in 0..<1000 { for t in all { s += nfc.isNormalized(t) ? 1 : 0 } }; return s }
    let grapheme = data.graphemeSegmentation.segmenter(), word = data.wordSegmentation.segmenter(inLocaleIdentifier: "en")
    let line = data.lineSegmentation.segmenter(inLocaleIdentifier: "en")
    run("grapheme", texts.count * 1000) { var s = 0; for _ in 0..<1000 { for t in texts { s += grapheme.segment(t).count } }; return s }
    run("word", texts.count * 1000) { var s = 0; for _ in 0..<1000 { for t in texts { s += word.segment(t).count } }; return s }
    run("line", texts.count * 1000) { var s = 0; for _ in 0..<1000 { for t in texts { s += line.segment(t).count } }; return s }
    let number = smallNumberFormatter("decimal off", locale: "de")
    let decimals = (0..<2000).map { DecimalNumber("\($0 * 7919 - 5000000).\(String(format: "%02d", $0 % 100))")! }
    run("number-de", 2000) { var s = 0; for d in decimals { s += number(d).utf16.count }; return s }
    let dates = data.dateFormat.formatter(date: .medium, time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "de")!
    run("date-de", 2000) { var s = 0; for i in 0..<2000 { s += dates.format(secondsSince1970: 1_700_000_000 + Double(i) * 86400 * 3.7).utf16.count }; return s }

case "time-properties":
    // icu4s-verify time-properties: nanoseconds of a value lookup over every code point (decision 173): sc and blk (lists
    // of ranges), gc and lb (tries).
    let properties = data.propertySource
    for (name, code) in [("sc", 0x100A), ("blk", 0x1001), ("gc", 0x1005), ("lb", 0x1008)] {
        let map = properties.map(code)!
        let start = ContinuousClock.now
        var sum = 0
        for c in UInt32(0)...0x10FFFF { sum &+= map.value(c) }
        let elapsed = ContinuousClock.now - start
        let nanoseconds = Double(elapsed.components.seconds) * 1e9 + Double(elapsed.components.attoseconds) / 1e9
        print(name, map.ranges(of: 0).count, String(format: "%.1f ns", nanoseconds / 0x110000), sum)
    }

case "time-normalized":
    // icu4s-verify time-normalized: nanoseconds of isNormalized (NFC: the quick check, and the old way by composing; NFD)
    // on two texts, 200,000 times each (decision 170; ICU4C's: the same texts with Normalizer2::isNormalized).
    let nfc = data.canonicalNormalization.composingNormalizer(), nfd = data.canonicalNormalization.decomposingNormalizer()
    for text in ["Grüße aus Köln, schöne Äpfel und Bären. The quick brown fox jumps over the lazy dog.",
                 "Tiếng Việt có dấu: Hà Nội, Đà Nẵng, Huế; ἀρχὴ καὶ τέλος; 한국어 텍스트"] {
        for (name, test) in [("NFC", { nfc.isNormalized(text) }), ("NFC by composing", { nfc.isNormalizedByComposing(text) }), ("NFD", { nfd.isNormalized(text) })] as [(String, () -> Bool)] {
            let start = ContinuousClock.now
            var count = 0
            for _ in 0..<200_000 { if test() { count += 1 } }
            let elapsed = ContinuousClock.now - start
            print(name, Int(Double(elapsed.components.attoseconds) / 1e9 / 200_000 + Double(elapsed.components.seconds) * 1e9 / 200_000), "ns", count)
        }
    }

case "normalize":
    // icu4s-verify normalize      standard input: one text on each line, as code points in hexadecimal separated by spaces
    // ("all": every code point alone, 0 to 10FFFF without the surrogates). Each line of the output: the text, then its
    // NFC, NFD, NFKC, NFKD, as code points (see Verification/oracle/icu_normalize.cpp).
    // And FCD and FCC (decision 171).
    let fcd = data.canonicalNormalization.fcdNormalizer(), fcc = data.canonicalNormalization.contiguousComposingNormalizer()
    let forms = [data.canonicalNormalization.composingNormalizer().normalize, data.canonicalNormalization.decomposingNormalizer().normalize,
                 data.compatibilityNormalization.composingNormalizer().normalize, data.compatibilityNormalization.decomposingNormalizer().normalize,
                 fcd.normalize, fcc.normalize]
    func hex(_ text: String) -> String { text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }.joined(separator: " ") }
    // Then the quick check of the text in each form (Y, N, M) and isNormalized (1, 0) in each (decision 170).
    let checks = [data.canonicalNormalization.composingNormalizer().quickCheck, data.canonicalNormalization.decomposingNormalizer().quickCheck,
                  data.compatibilityNormalization.composingNormalizer().quickCheck, data.compatibilityNormalization.decomposingNormalizer().quickCheck,
                  fcd.quickCheck, fcc.quickCheck]
    let normalized = [data.canonicalNormalization.composingNormalizer().isNormalized, data.canonicalNormalization.decomposingNormalizer().isNormalized,
                      data.compatibilityNormalization.composingNormalizer().isNormalized, data.compatibilityNormalization.decomposingNormalizer().isNormalized,
                      fcd.isNormalized, fcc.isNormalized]
    func check(_ result: QuickCheckResult) -> String { switch result { case .yes: "Y"; case .no: "N"; case .maybe: "M" } }
    func line(_ text: String) -> String {
        hex(text) + "\t" + forms.map { hex($0(text)) }.joined(separator: "\t") + "\t" + checks.map { check($0(text)) }.joined(separator: "\t")
            + "\t" + normalized.map { $0(text) ? "1" : "0" }.joined(separator: "\t") + "\n"
    }
    while let input = readLine() {
        var out = ""
        if input == "all" {
            for value in UInt32(0)...0x10FFFF { if let scalar = Unicode.Scalar(value) { out += line(String(scalar)) } }
        } else {
            var scalars = String.UnicodeScalarView()
            for part in input.split(separator: " ") { scalars.append(Unicode.Scalar(UInt32(part, radix: 16)!)!) }
            out += line(String(scalars))
        }
        print(out, terminator: "")
    }

case "lists":
    // icu4s-verify lists <cases file> [parts]     standard input: one locale on each line
    // With "parts" (decision 167): then a tab and the place of each item in UTF-16 code units ("start-limit", by ",").
    // The ListPatternFormatter of the module Lists in its 9 styles (see Verification/oracle/icu_lists.cpp). A case is a line of
    // items separated by "|"; "(none)" is no items. Each line of the output: locale, style, the number of the case, the text.
    let cases = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map { line in
        // By code points: a combining mark after "|" would make one character of both.
        line == "(none)" ? [] : line.unicodeScalars.split(separator: "|", omittingEmptySubsequences: false).map { String(String.UnicodeScalarView($0)) }
    }
    let styles: [(String, ListPatternFormatter.ListType, ListPatternFormatter.Width)] = [
        ("standard", .and, .wide), ("standard-short", .and, .short), ("standard-narrow", .and, .narrow),
        ("or", .or, .wide), ("or-short", .or, .short), ("or-narrow", .or, .narrow),
        ("unit", .unit, .wide), ("unit-short", .unit, .short), ("unit-narrow", .unit, .narrow)]
    while let locale = readLine() {
        var out = ""
        for (name, type, width) in styles {
            let formatter = data.listFormat.formatter(type, width: width, inLocaleIdentifier: locale)
            for (index, items) in cases.enumerated() {
                if arguments.count > 2 && arguments[2] == "parts" {
                    let (text, ranges) = formatter.formatToParts(items)
                    // ICU4C's FormattedList has no field for an empty item; formatToParts has an empty range for it.
                    let spans = ranges.filter { !$0.isEmpty }.map { "\(text.utf16.distance(from: text.startIndex, to: $0.lowerBound))-\(text.utf16.distance(from: text.startIndex, to: $0.upperBound))" }
                    out += "\(locale)\t\(name)\t\(index + 1)\t\(text)\t\(spans.joined(separator: ","))\n"
                } else {
                    out += "\(locale)\t\(name)\t\(index + 1)\t\(formatter.format(items))\n"
                }
            }
        }
        print(out, terminator: "")
    }

case "relative-time":
    // icu4s-verify relative-time <numbers file>     standard input: one locale on each line
    // The RelativeTimeFormatter of decision 109 (see Verification/oracle/icu_relative_time.cpp). Each line of the output:
    // locale, width, unit, numeric, number, the text.
    let numbers = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let widths: [(String, RelativeDateStyle)] = [("long", .long), ("short", .short), ("narrow", .narrow)]
    while let locale = readLine() {
        var out = ""
        for (widthName, width) in widths {
            for number in numbers {
                for unit in RelativeTimeFormatter.Unit.allCases {
                    for (numericName, numeric) in [("always", RelativeTimeFormatter.Numeric.always), ("auto", .auto)] {
                        let formatter = data.relativeDateFormat.relativeTimeFormatter(unit: unit, width: width, numeric: numeric, inLocaleIdentifier: locale)
                        out += "\(locale)\t\(widthName)\t\(unit)\t\(numericName)\t\(number)\t\(Double(number).flatMap { $0.isFinite ? nil : formatter.format($0) } ?? formatter.format(DecimalNumber(number)!))\n"
                    }
                }
            }
        }
        print(out, terminator: "")
    }
case "fieldsets":
    // icu4s-verify fieldsets <field sets file> <instants file> <calendar>     standard input: one locale on each line
    // The field sets of decision 108 (Verification/fieldset_cases.py). Each line of the output: locale, calendar, field
    // set, instant, the text.
    let sets = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let instants = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let calendar = arguments[3]
    while let locale = readLine() {
        var out = ""
        for set in sets {
            let format = fieldSetFormatter(set, calendar: calendar, locale: locale)
            for instant in instants {
                out += "\(locale)\t\(calendar)\t\(set)\t\(instant)\t\(format?(Double(instant)!) ?? "ERROR")\n"
            }
        }
        print(out, terminator: "")
    }
case "fieldset-patterns":
    // icu4s-verify fieldset-patterns <field sets file> <calendar>     standard input: one locale on each line
    // The pattern of each field set of decision 108 for 2025-01-05 14:07:09.25 UTC (overnight T28: the comparison with
    // ICU4X's DateTimeFormatter, which the oracle asks for the same instant; a field set without a zone as the local
    // time 14:07:09.25, one with a zone as the instant in its zone). Each line: locale, calendar, field set, the
    // pattern; for a field set with a zone also the text and the text of its zone alone (the zone's name is the
    // data's, not the pattern's).
    let sets = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let calendar = arguments[2]
    while let locale = readLine() {
        var out = ""
        for set in sets {
            let pattern = fieldSetPattern(set, calendar: calendar, locale: locale, at: 1_736_086_029.25) ?? "ERROR"
            func text(_ spec: String) -> String { fieldSetFormatter(spec, calendar: calendar, locale: locale)?(1_736_086_029.25) ?? "ERROR" }
            let zone = set.split(separator: " ").last!
            let texts = zone == "-" ? "" : "\t" + text(set) + "\t" + text("zone - auto auto - " + zone)
            out += "\(locale)\t\(calendar)\t\(set)\t\(pattern)\(texts)\n"
        }
        print(out, terminator: "")
    }
case "patterns":
    // icu4s-verify patterns <items file> <numbers file>     standard input: one locale on each line
    // An item: a number pattern, "style:decimal" (or percent, scientific), "style:currency:EUR" (or accounting),
    // "currency:EUR:<pattern>". The output is as that of "numbers".
    let items = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let numbers = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for item in items {
            let formatter: NumberOptionsFormatter?
            if item.hasPrefix("style:") {
                let parts = item.split(separator: ":").map(String.init)
                switch parts[1] {
                case "decimal": formatter = data.numberFormat.formatter(style: .decimal, inLocaleIdentifier: locale)
                case "percent": formatter = data.numberFormat.formatter(style: .percent, inLocaleIdentifier: locale)
                case "scientific": formatter = data.numberFormat.formatter(style: .scientific, inLocaleIdentifier: locale)
                case "currency": formatter = data.currencyFormat.formatter(style: .standard, currencyCode: parts[2], inLocaleIdentifier: locale)
                default: formatter = data.currencyFormat.formatter(style: .accounting, currencyCode: parts[2], inLocaleIdentifier: locale)
                }
            } else if item.hasPrefix("currency:") {
                let code = String(item.dropFirst(9).prefix(3))
                formatter = data.currencyFormat.formatter(pattern: String(item.dropFirst(13)), currencyCode: code, inLocaleIdentifier: locale)
            } else {
                formatter = data.numberFormat.formatter(pattern: item, inLocaleIdentifier: locale)
            }
            for number in numbers {
                var text = "ERROR"
                if let formatter {
                    if number.hasPrefix("d:") {
                        let value = number.dropFirst(2)
                        text = formatter.format(value == "NaN" ? Double.nan : value == "Infinity" ? .infinity : value == "-Infinity" ? -.infinity : Double(value)!)
                        // The Double function's error is an empty text (a number always has digits).
                        if text.isEmpty { text = "ERROR" }
                    } else {
                        text = formatter.format(decimal: number) ?? "ERROR"
                    }
                }
                out += "\(locale)\t\(item)\t\(number)\t\(text)\n"
            }
        }
        print(out, terminator: "")
    }
case "units":
    // icu4s-verify units <units file> <numbers file>     standard input: one locale on each line
    // Each line of the output: locale, unit and width ("meter|short"), number, the text; and with "name" in the
    // place of the number, the name of the unit. "ERROR": the data does not have the unit.
    let units = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let numbers = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let widths: [(String, NumberOptions.CurrencyWidth)] = [("long", .fullName), ("short", .short), ("narrow", .narrow)]
    while let locale = readLine() {
        var out = ""
        for unit in units {
            for (name, width) in widths {
                var options = NumberOptions()
                options.currencyWidth = width
                let formatter = data.unitFormat.formatter(unitIdentifier: unit, options, inLocaleIdentifier: locale)
                for number in numbers {
                    let text = formatter.missing.isEmpty ? formatter.format(decimal: number) ?? "ERROR" : "ERROR"
                    out += "\(locale)\t\(unit)|\(name)\t\(number)\t\(text)\n"
                }
                out += "\(locale)\t\(unit)|\(name)\tname\t\(data.unitFormat.displayName(ofUnitIdentifier: unit, width: width, inLocaleIdentifier: locale) ?? "ERROR")\n"
            }
        }
        print(out, terminator: "")
    }
case "full-roundtrip":
    // icu4s-verify full-roundtrip <converter>...   ICU4C's TestFullRoundtrip of nucnvtst.c (TestRoundTrippingAllUTF):
    // every code point alone, twice, three times, and between U+0061 and U+5555, to bytes and back, and getNextUChar
    // over the bytes; prints the number of texts and the ones that do not come back.
    let names = data.converterNames, tables = data.converterTables
    for name in arguments.dropFirst() {
        let converter = Converter(named: name, names: names, tables: tables)!
        var texts = 0, wrong: [String] = []
        func check(_ text: [UInt16]) {
            texts += 1
            guard let bytes = try? converter.encodeUnits(text), let back = try? converter.decodeUnits(bytes), Array(back.prefix(text.count)) == text else {
                if wrong.count < 10 { wrong.append(text.map { String($0, radix: 16) }.joined(separator: " ")) }
                return
            }
            var conversion = converter.toUnicode(), position = 0, got: [UInt32] = []
            while position < bytes.count {
                let (c, error) = conversion.nextCodePoint(bytes, &position)
                guard let c, error == nil else { break }
                got.append(c)
            }
            let points = String(decoding: text, as: UTF16.self).unicodeScalars.map(\.value)
            if !(got.count <= points.count && Array(points.prefix(got.count)) == got && got.count >= points.count - 1), wrong.count < 10 {
                wrong.append("getNextUChar " + text.map { String($0, radix: 16) }.joined(separator: " "))
            }
        }
        check([0])
        check([0, 0])
        check([0x61, 0, 0x5555])
        for c in UInt32(1)...0x10FFFF where !(0xD800...0xDFFF).contains(c) {
            let units: [UInt16] = c <= 0xFFFF ? [UInt16(c)] : [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))]
            check(units)
            check(units + units)
            check(units + units + units)
            check([0x61] + units + [0x5555])
        }
        print("\(name): \(texts) texts, \(wrong.isEmpty ? "all come back" : "these do not: " + wrong.joined(separator: "; "))")
    }

case "convert-between":
    // icu4s-verify convert-between   standard input: a target converter, a source converter, bytes in hex; the
    // output as Verification/oracle/icu_convert_between.cpp.
    let names = data.converterNames, tables = data.converterTables
    let errors: [ConversionError: String] = [.illegalCharacter: "U_ILLEGAL_CHAR_FOUND", .invalidCharacter: "U_INVALID_CHAR_FOUND",
                                                .truncatedCharacter: "U_TRUNCATED_CHAR_FOUND", .illegalEscapeSequence: "U_ILLEGAL_ESCAPE_SEQUENCE",
                                                .unsupportedEscapeSequence: "U_UNSUPPORTED_ESCAPE_SEQUENCE"]
    while let line = readLine() {
        let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard let to = Converter(named: String(parts[0]), names: names, tables: tables),
              let from = Converter(named: String(parts[1]), names: names, tables: tables) else {
            print(line + "\t\t-")
            continue
        }
        let hex = Array(parts[2].utf8)
        let bytes = stride(from: 0, to: hex.count, by: 2).map { UInt8(String(decoding: hex[$0..<$0 + 2], as: UTF8.self), radix: 16)! }
        do {
            let out = try to.convert(bytes, from: from)
            print(line + "\t" + out.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined() + "\t")
        } catch {
            print(line + "\t\t" + errors[error]!)
        }
    }

case "charset-converters":
    // icu4s-verify charset-converters: for each charset that the detector names (decision 172), whether the module
    // Converters opens it with the full data, and its canonical name (ICU4C's: Verification/oracle/icu_charset_converters.cpp).
    for charset in (0...UInt8.max).compactMap(DetectedCharset.init(rawValue:)) {
        let converter = Converter(named: charset.name, names: data.converterNames, tables: data.converterTables)
        print("\(charset.name)\t\(converter.map { $0.name } ?? "none")")
    }

case "converter-info":
    // icu4s-verify converter-info   standard input: one converter name on each line; the output as
    // Verification/oracle/icu_converter_info.cpp.
    let names = data.converterNames, tables = data.converterTables
    while let name = readLine() {
        guard let converter = Converter(named: name, names: names, tables: tables) else {
            print(name + "\t-")
            continue
        }
        func hex(_ bytes: [UInt8]) -> String { bytes.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined() }
        let starters = converter.starters.map { list in hex((0..<256).filter { list[$0] }.map(UInt8.init)) } ?? "-"
        print([name, converter.name, "\(converter.type.rawValue)", "\(converter.minCharSize)", "\(converter.maxCharSize)",
               "\(converter.ccsid(names: names))", "\(converter.platform)", converter.isFixedWidth ? "1" : "0", converter.isAmbiguous ? "1" : "0",
               hex(converter.substituteChars), starters].joined(separator: "\t"))
    }

case "converter-selector":
    // icu4s-verify converter-selector <file>   the output as Verification/oracle/icu_converter_selector.cpp.
    var text = [UInt8](FileManager.default.contents(atPath: arguments[1])!)
    if text.starts(with: [0xEF, 0xBB, 0xBF]) { text.removeFirst(3) }
    let strings = text.split(separator: 0x23, omittingEmptySubsequences: false).map { Array($0) }
    for (kind, kindName) in [(UnicodeSetKind.roundtrip, "0"), (.roundtripAndFallback, "1")] {
        for excludedID in 0..<3 {
            let excluded: [ClosedRange<UInt32>] = excludedID == 0 ? [] : [UInt32(excludedID * 30)...UInt32(excludedID * 30 + 500)]
            let selector = ConverterSelector(excluding: excluded, kind: kind, converterNames: data.converterNames, tables: data.converterTables)!
            for (i, string) in strings.enumerated() {
                print("\(kindName)\t\(excludedID)\t\(i)\tutf8\t" + selector.select(utf8: string).joined(separator: " "))
                print("\(kindName)\t\(excludedID)\t\(i)\tutf16\t" + selector.select(units: Array(String(decoding: string, as: UTF8.self).utf16)).joined(separator: " "))
            }
        }
    }

case "next-uchar":
    // icu4s-verify next-uchar   standard input: a converter, a callback ("?", "0", "."), bytes in hex; the output as
    // Verification/oracle/icu_next_uchar.cpp.
    let names = data.converterNames, tables = data.converterTables
    let errors: [ConversionError: String] = [.illegalCharacter: "U_ILLEGAL_CHAR_FOUND", .invalidCharacter: "U_INVALID_CHAR_FOUND",
                                                .truncatedCharacter: "U_TRUNCATED_CHAR_FOUND", .illegalEscapeSequence: "U_ILLEGAL_ESCAPE_SEQUENCE",
                                                .unsupportedEscapeSequence: "U_UNSUPPORTED_ESCAPE_SEQUENCE"]
    while let line = readLine() {
        let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard var converter = Converter(named: String(parts[0]), names: names, tables: tables) else {
            print(line + "\t-")
            continue
        }
        if parts[1] == "0" { converter = converter.with(toUnicode: .skip()) } else if parts[1] == "." { converter = converter.with(toUnicode: .stop) }
        let hex = Array(parts[2].utf8)
        let bytes = stride(from: 0, to: hex.count, by: 2).map { UInt8(String(decoding: hex[$0..<$0 + 2], as: UTF8.self), radix: 16)! }
        var conversion = converter.toUnicode()
        var position = 0, results: [String] = []
        for _ in 0..<1000 {
            let (c, error) = conversion.nextCodePoint(bytes, &position)
            if let error {
                results.append("e:\(errors[error]!)@\(position)")
            } else if let c {
                results.append(String(c, radix: 16) + "@\(position)")
            } else {
                break
            }
        }
        print(line + "\t" + results.joined(separator: ","))
    }

case "unicode-set":
    // icu4s-verify unicode-set   standard input: a converter, a tab, 0 or 1 (with fallbacks); the output as
    // Verification/oracle/icu_unicode_set.cpp.
    let names = data.converterNames, tables = data.converterTables
    while let line = readLine() {
        let parts = line.split(separator: "\t")
        guard let converter = Converter(named: String(parts[0]), names: names, tables: tables) else {
            print(line + "\t-")
            continue
        }
        let set = converter.unicodeSet(parts[1] == "0" ? .roundtrip : .roundtripAndFallback)
        let ranges = set.ranges.map { $0.count == 1 ? String($0.lowerBound, radix: 16) : String($0.lowerBound, radix: 16) + "-" + String($0.upperBound, radix: 16) }
        let strings = set.strings.map { $0.map { String(repeating: "0", count: 4 - String($0, radix: 16).count) + String($0, radix: 16) }.joined() }
        print(line + "\t" + ranges.joined(separator: ",") + "\t" + strings.joined(separator: ","))
    }

case "converter-names":
    // icu4s-verify converter-names   standard input: one name on each line; the output as Verification/oracle/icu_converter_names.cpp.
    let names = data.converterNames
    let standards = names.standards
    func list(_ items: [String]) -> String { items.joined(separator: ",") }
    while let name = readLine() {
        if name.hasPrefix("*open ") {
            let opened = Converter(named: String(name.dropFirst(6)), names: names, tables: data.converterTables)
            print(name + "\t" + (opened?.name ?? "-") + (opened == nil ? "" : names.isAmbiguousToOpen(String(name.dropFirst(6))) ? "\tambiguous" : "\t"))
        } else if name == "*standards" {
            print(([name] + standards).joined(separator: "\t"))
        } else if name == "*all" {
            print(name + "\t" + list(names.allNames))
        } else {
            var out = name + "\t" + (names.canonicalName(of: name) ?? "-") + (names.isAmbiguous(name) ? "\t1\t" : "\t0\t") + list(names.aliases(of: name))
            for standard in standards {
                out += "\t" + (names.standardName(of: name, standard: standard) ?? "-") + "|" + (names.standardNames(of: name, standard: standard).map(list) ?? "-")
                out += "|" + (names.canonicalName(of: name, standard: standard) ?? "-")
            }
            print(out)
        }
    }

case "convert":
    // icu4s-verify convert          standard input: one case on each line, with tabs between its parts:
    //   the converter, "to" or "from" (Unicode), the callback, the size of the pieces (0: all at once), the input in hex
    // The callback as in ICU4C's conversion.txt: "?" substitute, "0" skip, "." stop, "&" escape, and a letter for its option.
    // The input: bytes, or UTF-16 code units of 4 digits. Each line of the output: the case, the result in hex, the
    // offsets (only for a conversion all at once), the error ("" for none), the input of the error in hex.
    var lines = ""
    while let line = readLine() {
        lines += conversionCase(line, tables: data.converterTables) + "\n"
        if lines.utf8.count > 1 << 20 {
            print(lines, terminator: "")
            lines = ""
        }
    }
    print(lines, terminator: "")
case "localenames":
    // icu4s-verify localenames <items file>     standard input: one display locale on each line
    // An item: "locale <identifier>", "language <code>", "script <code>", "region <code>", "variant <code>",
    // "key <key>", "keyvalue <key> <value>". Each line of the output: display locale, settings, item, the name ("NULL": none).
    let items = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    var settings: [(String, DisplayNameOptions)] = []
    for (name, change) in [("std", { (_: inout DisplayNameOptions) in }), ("dialect", { $0.dialectNames = true }), ("short", { $0.shortNames = true }),
                           ("dialect-short", { $0.dialectNames = true; $0.shortNames = true }), ("nosub", { $0.substitute = false }),
                           ("menu", { $0.capitalization = .uiListOrMenu }), ("alone", { $0.capitalization = .standalone }),
                           ("sentence", { $0.capitalization = .beginningOfSentence })] as [(String, (inout DisplayNameOptions) -> Void)] {
        var options = DisplayNameOptions()
        change(&options)
        settings.append((name, options))
    }
    while let locale = readLine() {
        var out = ""
        for (name, options) in settings {
            var names = data.localeDisplayNames.names(options, inLocaleIdentifier: locale)
            let currencies = data.currencyFormat
            names.currencyName = { currencies.displayName(ofCurrencyCode: $0, inLocaleIdentifier: locale) }
            for item in items {
                // An identifier of a locale can have spaces: it is all that follows "locale ".
                let parts = item.split(separator: " ", maxSplits: item.hasPrefix("keyvalue ") || item.hasPrefix("uvalue ") ? 2 : 1, omittingEmptySubsequences: false).map(String.init)
                // The older functions have no settings: once for each display locale.
                if parts[0].hasPrefix("u") && name != "std" { continue }
                let text: String?
                switch parts[0] {
                // ICU4C's identifiers in ICU's form, read as BCP 47 (decision 214; as LocaleDisplayNamesTests.againstICU4C).
                case "locale": text = names.localeDisplayName(LocaleForm.bcp47(parts[1]))
                case "language": text = names.languageDisplayName(parts[1])
                case "script": text = names.scriptDisplayName(parts[1])
                case "region": text = names.regionDisplayName(parts[1])
                case "variant": text = names.variantDisplayName(parts[1])
                case "key": text = names.keyDisplayName(parts[1])
                default: text = names.keyValueDisplayName(key: parts[1], value: parts[2])
                }
                out += "\(locale)\t\(name)\t\(item)\t\(text ?? "NULL")\n"
            }
        }
        print(out, terminator: "")
    }
case "regioncurrency":
    // icu4s-verify regioncurrency     standard input: one locale on each line
    // Each line of the output: locale, "currency", the currency of the region of the locale, or "-".
    while let locale = readLine() {
        print("\(locale)\tcurrency\t\(data.currencyFormat.localCurrencyCode(inLocaleIdentifier: locale) ?? "-")")
    }
case "plurals":
    // icu4s-verify plurals <numbers file>     standard input: one locale on each line
    // Each line of the output: locale, "cardinal" or "ordinal", number, the category.
    let numbers = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for type in [PluralType.cardinal, .ordinal] {
            let rules = data.pluralRules.rules(type, inLocaleIdentifier: locale)
            for number in numbers {
                out += "\(locale)\t\(type == .cardinal ? "cardinal" : "ordinal")\t\(number)\t\(rules.category(forDecimal: number)?.rawValue ?? "ERROR")\n"
            }
        }
        print(out, terminator: "")
    }
case "rule-numbers":
    // icu4s-verify rule-numbers <systems file> <numbers file>     standard input: one locale on each line
    // Numbers in a numbering system written by rules ("hant", "armn"). Each line: locale, system, number, the text.
    let systems = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    let numbers = try! String(contentsOfFile: arguments[2], encoding: .utf8).split(separator: "\n").map(String.init)
    let format = data.numberFormat
    let table = NumbersTable(table: TableReader(table: format.numbers, locales: format.locales, kind: 3, name: "numbers"))
    while let locale = readLine() {
        var out = ""
        let start = LocaleStart(table: table.table, kind: "numbers", identifier: locale).start
        for system in systems {
            for number in numbers {
                out += "\(locale)\t\(system)\t\(number)\t\(table.formatByRules(Double(number)!, system: system, from: start) ?? "ERROR")\n"
            }
        }
        print(out, terminator: "")
    }
case "currencies":
    // icu4s-verify currencies <currency codes file>     standard input: one locale on each line
    // Each line of the output: locale, currency, what (symbol, narrow, formal, variant, name, or a plural form), the text.
    let codes = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map(String.init)
    while let locale = readLine() {
        var out = ""
        for code in codes {
            let texts = data.currencyFormat.texts(ofCurrency: code, inLocaleIdentifier: locale)
            for (what, text) in zip(["symbol", "narrow", "formal", "variant", "name", "zero", "one", "two", "few", "many", "other"], texts) {
                out += "\(locale)\t\(code)\t\(what)\t\(text)\n"
            }
        }
        print(out, terminator: "")
    }
case "offsets":
    // icu4s-verify offsets <first> <last> <step>     standard input: one zone identifier on each line
    // For each zone: a line for the first point in time, and a line where the offset is not the offset of the point before.
    let first = Int(arguments[1])!, last = Int(arguments[2])!, step = Int(arguments[3])!
    while let identifier = readLine() {
        guard let zone = data.timeZones.zone(identifier: identifier) else { fatalError("the data has no zone \(identifier)") }
        var out = ""
        var before: (standard: Int, daylight: Int)? = nil
        var seconds = first
        while seconds <= last {
            let offset = zone.offset(atSecondsSince1970: Double(seconds))
            if before == nil || before! != offset {
                out += "\(identifier)\t\(seconds)\t\(offset.standard)\t\(offset.daylight)\n"
                before = offset
            }
            seconds += step
        }
        print(out, terminator: "")
    }
default:
    print("usage: icu4s-verify dates <calendar>... | regions | format <calendar> <seconds>... | pattern <calendar> <pattern> <seconds>...")
}

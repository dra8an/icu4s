// ICU4X's tests of date arithmetic (components/calendar/src/tests, ICU4X 2.4.0), on PlainDate (decision 102: the bar
// for date arithmetic is ICU4X). The cases are taken out of ICU4X's snapshot files by
// Verification/icu4x_arithmetic_cases.py (Tests/Golden/icu4x-*.tsv).

import Foundation
import Testing
@testable import Dates
import TestSupport

/// The issues of one calendar: the case, what PlainDate gives, what ICU4X gives.
typealias Issues = [String]

private func month(_ code: String) -> Month {
    let number = UInt8(code.dropFirst().prefix(2))!
    return code.hasSuffix("L") ? .leap(number) : .new(number)
}

private func duration(_ f: ArraySlice<String>) -> DateDuration {
    let v = f.map { $0 }
    return DateDuration(isNegative: v[0] == "-", years: UInt32(v[1])!, months: UInt32(v[2])!, weeks: UInt32(v[3])!, days: UInt64(v[4])!)
}

private func text<C>(_ date: PlainDate<C>) -> String { "\(date.extendedYear).\(date.month.month.code).\(date.day)" }

private func text(_ d: DateDuration) -> String { "\(d.isNegative ? "-" : "+")\(d.years)y \(d.months)m \(d.weeks)w \(d.days)d" }

/// test_arithmetic: each line of the snapshot, with constrain, with reject, and until back.
private func arithmetic<C: CalendarProtocol>(_ calendar: C, _ rows: [[String]]) -> (count: Int, issues: Issues) {
    var issues: Issues = []
    for f in rows {
        let caseText = f[1...8].joined(separator: " ")
        guard let start = try? PlainDate(year: .extended(Int32(f[1])!), month: month(f[2]), day: UInt8(f[3])!, calendar: calendar, overflow: .reject) else {
            issues.append("\(caseText): no start date"); continue
        }
        let d = duration(f[4...8])
        let expectedEnd = "\(f[9]).\(f[10]).\(f[11])"
        let end = try? start.added(d)
        if end.map(text) != expectedEnd { issues.append("\(caseText): \(end.map(text) ?? "error"), ICU4X \(expectedEnd)") }
        let rejected = (try? start.added(d, overflow: .reject)) == nil
        if rejected != (f[17] == "1") { issues.append("\(caseText): rejected \(rejected), ICU4X \(f[17] == "1")") }
        if let end {
            let unit: DateDurationUnit = d.years != 0 ? .years : d.months != 0 ? .months : .days
            let back = start.until(end, largestUnit: unit), expectedBack = duration(f[12...16])
            if back != expectedBack { issues.append("\(caseText): until \(text(back)), ICU4X \(text(expectedBack))") }
        }
    }
    return (rows.count, issues)
}

/// date_add_snapshot: an ISO date, a duration, and the result as era year (or year of the cycle), month position, day.
private func adds<C: CalendarProtocol>(_ calendar: C, _ rows: [[String]]) -> (count: Int, issues: Issues) {
    var issues: Issues = []
    for f in rows {
        let iso = try! PlainDate(year: .extended(Int32(f[1])!), month: .new(UInt8(f[2])!), day: UInt8(f[3])!, calendar: Iso(), overflow: .reject)
        let start = iso.converting(to: calendar)
        let d = DateDuration(years: UInt32(f[4])!, months: UInt32(f[5])!, weeks: UInt32(f[6])!, days: UInt64(f[7])!)
        guard let end = try? start.added(d) else { issues.append("\(f.joined(separator: " ")): error"); continue }
        let year: String
        switch end.year {
        case .era(let era): year = "\(era.year)"
        case .cyclic(let cycle): year = "\(cycle.yearOfCycle)"
        }
        let have = "\(year)-\(end.month.ordinal)-\(end.day)", want = "\(f[8])-\(f[10])-\(f[11])"
        if have != want { issues.append("\(f[1])-\(f[2])-\(f[3]) +\(f[4...7].joined(separator: " ")): \(have), ICU4X \(want)") }
    }
    return (rows.count, issues)
}

/// test_date_until_snapshot: until between 2 day numbers, with each largest unit.
/// The cases of the Chinese and Korean calendars before 1645 that differ from ICU4X (see untils).
nonisolated(unsafe) private var knownEastAsian = 0
/// The cases of the Gregorian-based calendars before 1582 that differ from ICU4X (see untils).
nonisolated(unsafe) private var knownJulian = 0

private func untils<C: CalendarProtocol>(_ calendar: C, _ rows: [[String]]) -> (count: Int, issues: Issues) {
    var issues: Issues = []
    let units: [String: DateDurationUnit] = ["years": .years, "months": .months, "weeks": .weeks, "days": .days]
    for f in rows {
        let from = PlainDate.fromRataDie(RataDie(Int64(f[1])!), calendar: calendar)
        let to = PlainDate.fromRataDie(RataDie(Int64(f[2])!), calendar: calendar)
        let have = from.until(to, largestUnit: units[f[3]]!), want = duration(f[4...8])
        // Known difference: before 1645 ICU4X's Chinese and Korean calendars are an approximation (its "simple"
        // years, by mean lengths of the moon and the sun); the engines compute those years by the moon and the sun, as
        // ICU4C does. The months differ, and so the durations (known-differences.md).
        let east = C.calendarIdentifier == "chinese" || C.calendarIdentifier == "dangi"
        if east && min(Int64(f[1])!, Int64(f[2])!) < 600_000 && have != want { knownEastAsian += 1; continue }
        // Known difference: before 15 October 1582 (rata die 577,736) the Gregorian-based calendars are Julian, as in
        // Foundation and ICU (decision 105); ICU4X's are proleptic Gregorian.
        let gregorianBased = ["gregorian", "iso8601", "buddhist", "roc", "japanese"].contains(C.calendarIdentifier)
        if gregorianBased && min(Int64(f[1])!, Int64(f[2])!) < 577_736 && have != want { knownJulian += 1; continue }
        if have != want { issues.append("\(f[1]) → \(f[2]) \(f[3]): \(text(have)), ICU4X \(text(want))") }
    }
    return (rows.count, issues)
}

/// Runs a check for each calendar of ICU4X's snapshots that the engines have.
private func eachCalendar(_ file: String, _ check: (String, [[String]]) -> (count: Int, issues: Issues)?) -> [String: (count: Int, issues: Issues)] {
    var byCalendar: [String: [[String]]] = [:]
    for line in golden(file) {
        let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        byCalendar[f[0], default: []].append(f)
    }
    var results: [String: (count: Int, issues: Issues)] = [:]
    // ARITHMETIC_CALENDARS="Gregorian,Hebrew": only these calendars (for a quicker run while working).
    let only = ProcessInfo.processInfo.environment["ARITHMETIC_CALENDARS"].map { Set($0.split(separator: ",").map(String.init)) }
    for (name, rows) in byCalendar.sorted(by: { $0.key < $1.key }) where only?.contains(name) ?? true {
        if let result = check(name, rows) { results[name] = result }
    }
    return results
}

private func run<R>(_ name: String, _ rows: [[String]], _ body: (any CalendarProtocol) -> R?) -> R? {
    switch name {
    case "Buddhist": return body(Buddhist())
    case "Chinese": return body(Chinese())
    case "Coptic": return body(Coptic())
    case "Ethiopian": return body(Ethiopian())
    case "Ethiopian (Amete Alem)": return body(EthiopianAmeteAlem())
    case "Gregorian": return body(Gregorian())
    case "Hebrew": return body(Hebrew())
    // ICU4X calls the tabular calendar with the Thursday epoch "Hijri (astronomical)": it is islamic-tbla
    // (the tabular algorithm with the astronomical epoch), not a calendar by the moon.
    case "Hijri (astronomical)": return body(IslamicTabular())
    case "Hijri (civil)": return body(IslamicCivil())
    case "Hijri (Umm al-Qura)": return body(IslamicUmmAlQura())
    case "Indian": return body(Indian())
    case "ISO": return body(Iso())
    case "Julian": return body(Julian())
    case "Korean": return body(Dangi())
    case "Persian": return body(Persian())
    case "ROC": return body(Roc())
    case "Japanese": return body(Japanese())
    default: return nil
    }
}

@Suite struct ICU4XDateArithmeticTests {
    func report(_ results: [String: (count: Int, issues: Issues)]) -> Int {
        var total = 0
        for (name, result) in results.sorted(by: { $0.key < $1.key }) where !result.issues.isEmpty {
            Issue.record("\(name): \(result.issues.count) of \(result.count): \(result.issues.prefix(4).joined(separator: " | "))")
            // ARITHMETIC_ALL_ISSUES=1: print every issue, not only the first 4.
            if ProcessInfo.processInfo.environment["ARITHMETIC_ALL_ISSUES"] != nil { for issue in result.issues { print("ISSUE \(name): \(issue)") } }
            total += result.issues.count
        }
        return total
    }

    /// test_arithmetic: ±30 months, ±10 years, with ±1 month and ±1 day, from the first and last days of each month of
    /// 2000–2004 (the lines that ICU4X keeps in its snapshots): 146,759 cases in 17 calendars.
    @Test func test_arithmetic() {
        let results = eachCalendar("icu4x-arithmetic.tsv") { name, rows in
            run(name, rows) { calendar in arithmetic(calendar, rows) }
        }
        #expect(report(results) == 0)
        #expect(results.values.map(\.count).reduce(0, +) == 146_759)
    }

    @Test func date_add_snapshot() {
        let results = eachCalendar("icu4x-date-add.tsv") { name, rows in run(name, rows) { calendar in adds(calendar, rows) } }
        #expect(report(results) == 0)
        #expect(results.values.map(\.count).reduce(0, +) == 204)
    }

    @Test func test_date_until_snapshot() {
        knownEastAsian = 0
        knownJulian = 0
        let results = eachCalendar("icu4x-date-until.tsv") { name, rows in run(name, rows) { calendar in untils(calendar, rows) } }
        #expect(report(results) == 0)
        if ProcessInfo.processInfo.environment["ARITHMETIC_CALENDARS"] == nil {
            #expect(knownEastAsian == 226)
            print("known differences: Chinese and Korean before 1645: \(knownEastAsian); Gregorian-based before 1582: \(knownJulian)")
        }
        #expect(results.values.map(\.count).reduce(0, +) == 8228)
    }
}

/// ICU4X's components/calendar/tests/arithmetic.rs: cases of until with each largest unit and the way back with
/// added, in ISO, Hebrew and Chinese dates. The expected values are those of the Rust file.
@Suite struct ICU4XArithmeticTests {
    /// check(): until with days, weeks, months and years; each result added to the first date gives the second.
    func check<C: CalendarProtocol>(_ d0: PlainDate<C>, _ d1: PlainDate<C>, _ days: UInt64, _ wd: (UInt32, UInt64), _ md: (UInt32, UInt64),
                                    _ ymd: (UInt32, UInt32, UInt64), sourceLocation: SourceLocation = #_sourceLocation) throws {
        let negative = d0 > d1
        let p0 = d0.until(d1, largestUnit: .days)
        #expect(p0 == DateDuration(isNegative: negative, days: days), "\(d0) \(d1)", sourceLocation: sourceLocation)
        let p1 = d0.until(d1, largestUnit: .weeks)
        #expect(p1 == DateDuration(isNegative: negative, weeks: wd.0, days: wd.1), "\(d0) \(d1)", sourceLocation: sourceLocation)
        let p2 = d0.until(d1, largestUnit: .months)
        #expect(p2 == DateDuration(isNegative: negative, months: md.0, days: md.1), "\(d0) \(d1)", sourceLocation: sourceLocation)
        let p3 = d0.until(d1, largestUnit: .years)
        #expect(p3 == DateDuration(isNegative: negative, years: ymd.0, months: ymd.1, days: ymd.2), "\(d0) \(d1)", sourceLocation: sourceLocation)
        for p in [p0, p1, p2, p3] {
            #expect(try d0.added(p) == d1, "\(d0) + \(p)", sourceLocation: sourceLocation)
        }
        let difference = d1.rataDie.dayNumber - d0.rataDie.dayNumber
        #expect(p0.days == difference.magnitude && UInt64(p1.weeks) * 7 + p1.days == difference.magnitude, sourceLocation: sourceLocation)
    }

    func iso(_ text: String) throws -> PlainDate<Iso> {
        let p = text.split(separator: "-").map { Int($0)! }
        return try PlainDate(year: .extended(Int32(p[0])), month: .new(UInt8(p[1])), day: UInt8(p[2]), calendar: Iso(), overflow: .reject)
    }

    func hebrew(_ year: Int32, _ month: Month, _ day: UInt8) throws -> PlainDate<Hebrew> {
        try PlainDate(year: .extended(year), month: month, day: day, calendar: Hebrew(), overflow: .reject)
    }

    @Test func test_arithmetic_cases() throws {
        let pairs: [(String, String, UInt64, (UInt32, UInt64), (UInt32, UInt64), (UInt32, UInt32, UInt64))] = [
            ("2020-01-03", "2020-02-15", 43, (6, 1), (1, 12), (0, 1, 12)),
            ("2020-01-31", "2020-06-30", 151, (21, 4), (4, 30), (0, 4, 30)),
            ("2020-03-31", "2020-07-30", 121, (17, 2), (3, 30), (0, 3, 30)),
            ("2020-03-31", "2020-07-31", 122, (17, 3), (4, 0), (0, 4, 0)),
            ("2016-03-20", "2020-03-05", 1446, (206, 4), (47, 14), (3, 11, 14)),
            ("2020-02-29", "2022-03-01", 731, (104, 3), (24, 1), (2, 0, 1)),
            ("2020-02-15", "2020-01-03", 43, (6, 1), (1, 12), (0, 1, 12)),
            ("2020-06-30", "2020-01-31", 151, (21, 4), (4, 29), (0, 4, 29)),
            ("2020-07-30", "2020-03-31", 121, (17, 2), (3, 30), (0, 3, 30)),
            ("2020-07-31", "2020-03-31", 122, (17, 3), (4, 0), (0, 4, 0)),
            ("2020-03-05", "2016-03-20", 1446, (206, 4), (47, 16), (3, 11, 16)),
            ("2022-03-01", "2020-02-29", 731, (104, 3), (24, 1), (2, 0, 1)),
        ]
        for (a, b, d, wd, md, ymd) in pairs { try check(iso(a), iso(b), d, wd, md, ymd) }
    }

    @Test func test_hebrew() throws {
        let m06z_20 = try hebrew(5783, .new(6), 20), m05l_15 = try hebrew(5784, .leap(5), 15), m05l_30 = try hebrew(5784, .leap(5), 30)
        let m06a_29 = try hebrew(5784, .new(6), 29), m07a_10 = try hebrew(5784, .new(7), 10)
        let m06b_15 = try hebrew(5785, .new(6), 15), m07b_20 = try hebrew(5785, .new(7), 20)
        let cases: [(PlainDate<Hebrew>, PlainDate<Hebrew>, UInt64, (UInt32, UInt64), (UInt32, UInt64), (UInt32, UInt32, UInt64))] = [
            (m06z_20, m05l_15, 348, (49, 5), (11, 25), (0, 11, 25)), (m06z_20, m05l_30, 363, (51, 6), (12, 10), (0, 12, 10)),
            (m06z_20, m06a_29, 392, (56, 0), (13, 9), (1, 0, 9)), (m06z_20, m07a_10, 402, (57, 3), (13, 19), (1, 0, 19)),
            (m06z_20, m06b_15, 733, (104, 5), (24, 25), (1, 11, 25)), (m06z_20, m07b_20, 767, (109, 4), (26, 0), (2, 1, 0)),
            (m05l_15, m05l_30, 15, (2, 1), (0, 15), (0, 0, 15)), (m05l_15, m06a_29, 44, (6, 2), (1, 14), (0, 1, 14)),
            (m05l_15, m07a_10, 54, (7, 5), (1, 24), (0, 1, 24)), (m05l_15, m06b_15, 385, (55, 0), (13, 0), (1, 0, 0)),
            (m05l_15, m07b_20, 419, (59, 6), (14, 5), (1, 1, 5)), (m05l_30, m06a_29, 29, (4, 1), (0, 29), (0, 0, 29)),
            (m05l_30, m07a_10, 39, (5, 4), (1, 10), (0, 1, 10)), (m05l_30, m06b_15, 370, (52, 6), (12, 15), (0, 12, 15)),
            (m05l_30, m07b_20, 404, (57, 5), (13, 20), (1, 0, 20)), (m06a_29, m07a_10, 10, (1, 3), (0, 10), (0, 0, 10)),
            (m06a_29, m06b_15, 341, (48, 5), (11, 16), (0, 11, 16)), (m06a_29, m07b_20, 375, (53, 4), (12, 20), (1, 0, 20)),
            (m07a_10, m06b_15, 331, (47, 2), (11, 5), (0, 11, 5)), (m07a_10, m07b_20, 365, (52, 1), (12, 10), (1, 0, 10)),
            (m06b_15, m07b_20, 34, (4, 6), (1, 5), (0, 1, 5)),
        ]
        for (a, b, d, wd, md, ymd) in cases { try check(a, b, d, wd, md, ymd) }
    }

    @Test func test_gregory_leap_addition() throws {
        let leapDay = try PlainDate(year: 2020, month: .new(2), day: 29, calendar: Gregorian(), overflow: .reject)
        #expect(try leapDay.added(.forYears(4), overflow: .reject) == PlainDate(year: 2024, month: .new(2), day: 29, calendar: Gregorian(), overflow: .reject))
    }

    @Test func test_tricky_leap_months() throws {
        // M06 + 1 year = M06 (common to leap)
        let date0 = try hebrew(5783, .new(6), 20)
        let date1 = try date0.added(.forYears(1))
        #expect(try date1 == hebrew(5784, .new(6), 20))
        #expect(date0.until(date1, largestUnit: .years) == .forYears(1))
        // M02L until M02 = 12 months
        let c0 = try PlainDate(year: 2023, month: .leap(2), day: 1, calendar: Chinese(), overflow: .reject)
        let c1 = try PlainDate(year: 2024, month: .new(2), day: 1, calendar: Chinese(), overflow: .reject)
        #expect(c0.until(c1, largestUnit: .years) == .forMonths(12))
        // M06 - 1 month = M05L (leap to leap)
        let date2 = try date1.added(.forMonths(-1))
        #expect(try date2 == hebrew(5784, .leap(5), 20))
        #expect(date1.until(date2, largestUnit: .years) == .forMonths(-1))
        // M05L until the M06 before = -12 months (leap to common)
        #expect(date2.until(date0, largestUnit: .years) == .forMonths(-12))
        // M05L + 1 year 1 month = M07 (leap to common)
        let oneYearOneMonth = DateDuration(years: 1, months: 1)
        let date3 = try date2.added(oneYearOneMonth)
        #expect(try date3 == hebrew(5785, .new(7), 20))
        #expect(date2.until(date3, largestUnit: .years) == oneYearOneMonth)
        // M06 + 1 year 1 month = M07 (leap to common)
        let date4 = try date1.added(oneYearOneMonth)
        #expect(try date4 == hebrew(5785, .new(7), 20))
        #expect(date1.until(date4, largestUnit: .years) == oneYearOneMonth)
    }
}

/// ICU4X's components/calendar/src/tests/continuity_test.rs: day by day for 20 years, and every 250 days for 2,000
/// steps, from the same first dates as ICU4X, in every calendar.
@Suite struct ICU4XContinuityTests {
    /// check_continuity: each next day has the next day number and weekday, and the same leap-year flag within a year.
    func continuity<C: CalendarProtocol>(_ start: PlainDate<C>, _ years: Int, sourceLocation: SourceLocation = #_sourceLocation) throws {
        var date = start
        for _ in 0..<(366 * years) {
            let next = try date.added(.forDays(1))
            #expect(next.rataDie.dayNumber == date.rataDie.dayNumber + 1, "\(next)", sourceLocation: sourceLocation)
            #expect(next.weekday.rawValue % 7 == (date.weekday.rawValue + 1) % 7, "\(next)", sourceLocation: sourceLocation)
            if next.extendedYear == date.extendedYear { #expect(next.isInLeapYear == date.isInLeapYear, "\(next)", sourceLocation: sourceLocation) }
            date = next
        }
    }

    /// check_every_250_days: 250 days on is 250 day numbers on, and the same as the date of that day number.
    func every250Days<C: CalendarProtocol>(_ start: PlainDate<C>, _ steps: Int, sourceLocation: SourceLocation = #_sourceLocation) throws {
        var date = start
        for _ in 0..<steps {
            let next = try date.added(.forDays(250))
            #expect(next.rataDie.dayNumber == date.rataDie.dayNumber + 250, "\(next)", sourceLocation: sourceLocation)
            #expect(next == PlainDate.fromRataDie(next.rataDie, calendar: next.calendar), "\(next)", sourceLocation: sourceLocation)
            date = next
        }
    }

    func start<C: CalendarProtocol>(_ year: Int32, _ calendar: C, month: Month = .new(1)) throws -> PlainDate<C> {
        try PlainDate(year: .extended(year), month: month, day: 1, calendar: calendar, overflow: .reject)
    }

    @Test func test_buddhist_continuity() throws { try continuity(start(-10, Buddhist()), 20); try every250Days(start(-300, Buddhist()), 2000) }
    @Test func test_chinese_continuity() throws {
        try continuity(start(-10, Chinese()), 20); try every250Days(start(-300, Chinese()), 2000)
        try every250Days(start(-9999, Chinese()), 2000)
        try continuity(start(1899, Chinese()), 20); try continuity(start(2099, Chinese()), 20)
    }
    @Test func test_coptic_continuity() throws { try continuity(start(-10, Coptic()), 20); try every250Days(start(-300, Coptic()), 2000) }
    @Test func test_korean_continuity() throws {
        try continuity(start(-10, Dangi()), 20); try every250Days(start(-300, Dangi()), 2000)
        try continuity(start(1900, Dangi()), 20); try continuity(start(2100, Dangi()), 20)
    }
    @Test func test_ethiopian_continuity() throws { try continuity(start(-10, Ethiopian()), 20); try every250Days(start(-300, Ethiopian()), 2000) }
    @Test func test_ethiopian_amete_alem_continuity() throws {
        try continuity(start(-10, EthiopianAmeteAlem()), 20); try every250Days(start(-300, EthiopianAmeteAlem()), 2000)
    }
    @Test func test_gregorian_continuity() throws { try continuity(start(-10, Gregorian()), 20); try every250Days(start(-300, Gregorian()), 2000) }
    @Test func test_hebrew_continuity() throws { try continuity(start(-10, Hebrew()), 20); try every250Days(start(-300, Hebrew()), 2000) }
    @Test func test_indian_continuity() throws { try continuity(start(-10, Indian()), 20); try every250Days(start(-300, Indian()), 2000) }
    @Test func test_hijri_civil_continuity() throws { try continuity(start(-10, IslamicCivil()), 20); try every250Days(start(-300, IslamicCivil()), 2000) }
    /// ICU4X's "simulated Mecca" calendar is Umm al-Qura; here `.islamic` is too (decision 105).
    @Test func test_hijri_simulated_mecca_continuity() throws {
        try continuity(start(-10, IslamicAstronomical()), 20); try continuity(start(1290, IslamicAstronomical()), 20)
        try continuity(start(1590, IslamicAstronomical()), 20); try every250Days(start(-300, IslamicAstronomical()), 2000)
    }
    @Test func test_hijri_tabular_continuity() throws { try continuity(start(-10, IslamicTabular()), 20); try every250Days(start(-300, IslamicTabular()), 2000) }
    @Test func test_hijri_umm_al_qura_continuity() throws {
        try continuity(start(-10, IslamicUmmAlQura()), 20); try continuity(start(1290, IslamicUmmAlQura()), 20)
        try continuity(start(1590, IslamicUmmAlQura()), 20); try every250Days(start(-300, IslamicUmmAlQura()), 2000)
    }
    @Test func test_iso_continuity() throws { try continuity(start(-10, Iso()), 20); try every250Days(start(-300, Iso()), 2000) }
    @Test func test_japanese_continuity() throws {
        try continuity(PlainDate(year: .eraYear(era: "heisei", year: 20), month: .new(1), day: 1, calendar: Japanese(), overflow: .reject), 20)
        try every250Days(PlainDate(year: .eraYear(era: "bce", year: 500), month: .new(1), day: 1, calendar: Japanese(), overflow: .reject), 2000)
    }
    @Test func test_persian_continuity() throws { try continuity(start(-10, Persian()), 20); try every250Days(start(-300, Persian()), 2000) }
    @Test func test_roc_continuity() throws { try continuity(start(-10, Roc()), 20); try every250Days(start(-300, Roc()), 2000) }
}

/// ICU4X's components/calendar/src/tests/extended_year.rs, constructor_roundtrip.rs and exhaustive.rs: the parts that
/// PlainDate's API has (a date from an extended year or an era year, a month code and a day; not from an ordinal month
/// or a month code as text, which PlainDate does not take).
@Suite struct ICU4XConstructorTests {
    /// Runs `body` with each calendar and the epoch of its extended year in ICU4X's extended_year.rs (the ISO year of
    /// the extended year 0).
    func eachCalendar(_ body: (any CalendarProtocol, Int32) throws -> Void) rethrows {
        let calendars: [(any CalendarProtocol, Int32)] = [
            (Buddhist(), -543), (Chinese(), 0), (Coptic(), 283), (Dangi(), 0), (EthiopianAmeteAlem(), -5493), (Ethiopian(), 7),
            (Gregorian(), 0), (Hebrew(), -3761), (IslamicCivil(), 621), (IslamicTabular(), 621), (IslamicUmmAlQura(), 621),
            (Indian(), 78), (Japanese(), 0), (Persian(), 621), (Roc(), 1911),
        ]
        for (calendar, epoch) in calendars { try body(calendar, epoch) }
    }

    /// extended_year: the first day of the extended year 0 is in the ISO year of the epoch; in 2025 the extended year is
    /// the year of the modern era (the related ISO year for Chinese and Dangi; 2025 for Japanese).
    @Test func extended_year() throws {
        func check<C: CalendarProtocol>(_ calendar: C, _ epoch: Int32) throws {
            let first = try PlainDate(year: 0, month: .new(1), day: 1, calendar: calendar, overflow: .reject)
            #expect(first.converting(to: Iso()).extendedYear == epoch, "\(C.calendarIdentifier)")
            let in2025 = try PlainDate(year: 2025, month: .new(1), day: 1, calendar: Iso(), overflow: .reject).converting(to: calendar)
            let expected: Int32
            switch in2025.year {
            case .era(let era): expected = C.calendarIdentifier == "japanese" ? 2025 : era.year
            case .cyclic(let cycle): expected = cycle.relatedIso
            }
            #expect(in2025.extendedYear == expected, "\(C.calendarIdentifier)")
        }
        try eachCalendar { calendar, epoch in try check(calendar, epoch) }
    }

    /// The days of get_interesting_rds() in tests/mod.rs.
    func interestingDays() throws -> [RataDie] {
        func hebrew(_ m: Month) throws -> RataDie { try PlainDate(year: 5784, month: m, day: 15, calendar: Hebrew(), overflow: .reject).rataDie }
        return [
            try PlainDate(year: 2020, month: .new(2), day: 29, calendar: Iso(), overflow: .reject).rataDie,
            try hebrew(.leap(5)), try hebrew(.new(6)), try hebrew(.new(1)),
            try PlainDate(year: 2023, month: .leap(2), day: 1, calendar: Chinese(), overflow: .reject).rataDie,
            try PlainDate(year: 2023, month: .new(1), day: 1, calendar: Chinese(), overflow: .reject).rataDie,
            try PlainDate(year: .eraYear(era: "reiwa", year: 1), month: .new(5), day: 1, calendar: Japanese(), overflow: .reject).rataDie,
            try PlainDate(year: 2015, month: .new(13), day: 5, calendar: Ethiopian(), overflow: .reject).rataDie,
            try PlainDate(year: 1686, month: .new(13), day: 5, calendar: Coptic(), overflow: .reject).rataDie,
        ] + [0, 1, -1, 730_000, 100, -100, 1_000_000, -1_000_000, 123_456, -123_456].map { RataDie(Int64($0)) }
    }

    /// check_constructor_roundtrip, tests 1, 4 and 5: the date of each day again from its extended year, month and day,
    /// and from its era and era year, with both overflow options.
    @Test func check_constructor_roundtrip() throws {
        let days = try interestingDays()
        func check<C: CalendarProtocol>(_ calendar: C) throws {
            for rd in days {
                let date = PlainDate.fromRataDie(rd, calendar: calendar)
                for overflow in [Overflow.reject, .constrain] {
                    let byExtended = try PlainDate(year: .extended(date.extendedYear), month: date.month.month, day: date.day, calendar: calendar, overflow: overflow)
                    #expect(byExtended.rataDie == rd, "\(C.calendarIdentifier) \(rd)")
                    if case .era(let era) = date.year {
                        let byEra = try PlainDate(year: .eraYear(era: era.era, year: era.year), month: date.month.month, day: date.day, calendar: calendar, overflow: overflow)
                        #expect(byEra.rataDie == rd, "\(C.calendarIdentifier) \(rd) \(era.era) \(era.year)")
                    }
                }
            }
        }
        try eachCalendar { calendar, _ in try check(calendar) }
    }

    /// check_from_fields (ICU4X runs it only by hand: it takes about 90 seconds there): every month code 1-18 and leap
    /// 1-18, days 1-49, both overflow options, in years of the constructor range, does not crash. Here every 211th year
    /// of -9999...9999.
    @Test func check_from_fields() {
        let months = (1...18).flatMap { [Month.new(UInt8($0)), Month.leap(UInt8($0))] }
        func check<C: CalendarProtocol>(_ calendar: C) {
            for year in stride(from: Int32(-9999), through: 9999, by: 211) {
                for overflow in [Overflow.constrain, .reject] {
                    for month in months {
                        for day in UInt8(1)...49 { _ = try? PlainDate(year: .extended(year), month: month, day: day, calendar: calendar, overflow: overflow) }
                    }
                }
            }
        }
        eachCalendar { calendar, _ in check(calendar) }
    }
}

/// ICU4X's components/calendar/src/tests/extrema.rs, the parts that do not depend on ICU4X's own range of dates
/// (VALID_RD_RANGE): icu4s's range is its own (RataDie.validRange and the year limits of the user's calendar code), so
/// the checks of the exact border of ICU4X's range (check_representation_extrema, check_added_extrema,
/// check_from_fields_extrema, check_from_codes_extrema and the per-calendar snapshots of the extreme dates) do not
/// apply.
@Suite struct ICU4XExtremaTests {
    /// 100,000,000 days before and after 1 January 1970: the range of ECMAScript dates (and of Temporal).
    static let minTemporal = RataDie(719_163 - 100_000_000), maxTemporal = RataDie(719_163 + 100_000_000)

    func eachCalendar(_ body: (any CalendarProtocol) -> Void) {
        let calendars: [any CalendarProtocol] = [Buddhist(), Chinese(), Coptic(), Dangi(), Ethiopian(), EthiopianAmeteAlem(), Gregorian(), Hebrew(),
                                                 IslamicCivil(), IslamicTabular(), IslamicUmmAlQura(), IslamicAstronomical(), Indian(), Iso(), Japanese(),
                                                 Julian(), Persian(), Roc()]
        for calendar in calendars { body(calendar) }
    }

    /// check_ecma_extrema: the first and the last day of that range give their day number back in every calendar.
    ///
    /// Not the Chinese and Korean calendars: at these days (about the years -271,821 and 275,760) the astronomy of the
    /// user's swift-foundation code gives a month that is not 29 or 30 days long, and its `assert` in
    /// `_CalendarChinese.year(relatedISOYear:)` stops the process (open for the user, known-differences.md).
    @Test func check_ecma_extrema() {
        func check<C: CalendarProtocol>(_ calendar: C) {
            if C.calendarIdentifier == "chinese" || C.calendarIdentifier == "dangi" { return }
            for rd in [Self.minTemporal, Self.maxTemporal] {
                #expect(PlainDate.fromRataDie(rd, calendar: calendar).rataDie == rd, "\(C.calendarIdentifier) \(rd)")
            }
        }
        eachCalendar { check($0) }
    }

    /// check_generous_duration: ICU4X's largest durations (GENEROUS_MAX_YEARS, _MONTHS, _DAYS) added to a date give
    /// an overflow error with both options, and do not crash. From the days -1000, 0 and 1000 (ICU4X also starts at the
    /// ends of its range).
    @Test func check_generous_duration() {
        let years: UInt32 = 2_080_000, months = years * 13
        func check<C: CalendarProtocol>(_ calendar: C) {
            for rd in [-1000, 0, 1000] {
                let start = PlainDate.fromRataDie(RataDie(Int64(rd)), calendar: calendar)
                for negative in [false, true] {
                    let duration = DateDuration(isNegative: negative, years: years, months: months, days: UInt64(months) * 31)
                    for overflow in [Overflow.constrain, .reject] {
                        #expect(throws: DateAddError.overflow, "\(C.calendarIdentifier) \(rd)") { try start.added(duration, overflow: overflow) }
                    }
                }
            }
        }
        eachCalendar { check($0) }
    }
}

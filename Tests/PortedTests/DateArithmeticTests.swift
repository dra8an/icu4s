// ICU4X's tests of date arithmetic (components/calendar/src/tests, ICU4X 2.4.0), on PlainDate (decision 102: the bar
// for date arithmetic is ICU4X). The cases are taken out of ICU4X's snapshot files by
// Verification/icu4x_arithmetic_cases.py (Tests/Golden/icu4x-*.tsv). The Japanese calendar waits for step A2b.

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
        let gregorianBased = ["gregorian", "iso8601", "buddhist", "roc"].contains(C.calendarIdentifier)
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
    default: return nil   // Japanese: step A2b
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
    /// 2000–2004 (the lines that ICU4X keeps in its snapshots): 137,586 cases in 16 calendars.
    @Test func test_arithmetic() {
        let results = eachCalendar("icu4x-arithmetic.tsv") { name, rows in
            run(name, rows) { calendar in arithmetic(calendar, rows) }
        }
        #expect(report(results) == 0)
        #expect(results.values.map(\.count).reduce(0, +) == 137_586)
    }

    @Test func date_add_snapshot() {
        let results = eachCalendar("icu4x-date-add.tsv") { name, rows in run(name, rows) { calendar in adds(calendar, rows) } }
        #expect(report(results) == 0)
        #expect(results.values.map(\.count).reduce(0, +) == 192)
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
        #expect(results.values.map(\.count).reduce(0, +) == 7744)
    }
}

// The Hebrew calendar's arithmetic (HebrewFast, decision 241, from benjoffe/fast-world-calendars) against the user's
// swift-foundation code that it replaced (Upstream/HebrewArithmetic.swift, still synced, kept as the oracle here).
// ICU4S_HEBREW_EXHAUSTIVE=1 compares every day of RataDie.validRange (run it in release:
// swift test -c release -Xswiftc -enable-testing --filter HebrewFastTests).

import Testing
@testable import CalendarComplex
import CalendarCore

@Suite struct HebrewFastTests {
    /// The old arithmetic's date of an R.D., with its month in civil order (Adar I 6 and Elul 13 in a leap year).
    func old(_ rd: Int64) -> (year: Int32, month: UInt32, day: UInt32) {
        let (year, biblical, day) = HebrewArithmetic.hebrewFromFixed(rd)
        let slot = HebrewArithmetic.biblicalToCivil(year: year, biblicalMonth: biblical)
        let month = slot <= 5 || HebrewArithmetic.isLeapYear(year) ? UInt32(slot) : UInt32(slot) - 1
        return (year, month, UInt32(day))
    }

    /// The days from `start` on, `count` of them, every `step`-th: the date of each, and back to the day.
    func compare(from start: Int64, count: Int64, step: Int64 = 1) -> Int {
        var wrong = 0
        var rd = start
        for _ in 0..<count {
            let new = HebrewFast.date(Int32(rd))
            let expected = old(rd)
            if new != expected || Int64(HebrewFast.rataDie(year: new.year, month: new.month, day: new.day)) != rd {
                if wrong < 5 { print("R.D. \(rd): new \(new), old \(expected)") }
                wrong += 1
            }
            rd += step
        }
        return wrong
    }

    @Test func daysOfModernYears() {
        // 1 Tishri 5000 (R.D. 452,889 is in 5000) to past 6000: every day.
        #expect(compare(from: 450_000, count: 400_000) == 0)
    }

    @Test func daysOfTheFirstYears() {
        // From 1 Tishri 1 AM (R.D. -1,373,427), every day of the first 3,000 years.
        #expect(compare(from: -1_373_427, count: 1_100_000) == 0)
    }

    @Test func sampleOfTheValidRange() {
        // Every 997th day of RataDie.validRange (±365,000,000).
        #expect(compare(from: -365_000_000, count: 730_000_000 / 997, step: 997) == 0)
    }

    @Test func yearsAndMonths() {
        var wrong = 0
        for year in Int32(-1_000_000)...1_010_000 {
            let length = HebrewFast.daysInYear(year)
            let leap = HebrewFast.isLeapYear(year)
            if length != UInt32(HebrewArithmetic.daysInYear(year)) || leap != HebrewArithmetic.isLeapYear(year) {
                wrong += 1
                continue
            }
            if year % 97 != 0 { continue }
            for slot in UInt8(1)...13 where slot != 6 || leap {
                let month = slot <= 5 || leap ? UInt32(slot) : UInt32(slot) - 1
                if HebrewFast.daysInMonth(month, yearLength: length) != UInt32(HebrewArithmetic.daysInCivilMonth(year: year, civilMonth: slot)) {
                    wrong += 1
                }
            }
        }
        #expect(wrong == 0)
    }

    @Test func throughTheCalendar() throws {
        // The engine as an app sees it: 30 Adar I 5784, Rosh Hashana 5785, and the day of the year.
        let adarI = try PlainDate(year: 5784, month: .leap(5), day: 30, calendar: Hebrew())
        #expect(adarI.rataDie.dayNumber == 738_955)  // 10 March 2024
        let roshHashana = try PlainDate(year: 5785, month: .new(1), day: 1, calendar: Hebrew())
        #expect(roshHashana.rataDie.dayNumber == 739_162)  // 3 October 2024
        #expect(roshHashana.dayOfYear == 1)
        let elul = PlainDate.fromRataDie(RataDie(739_161), calendar: Hebrew())
        #expect(elul.extendedYear == 5784 && elul.month.ordinal == 13 && elul.day == 29 && elul.dayOfYear == 383)
        #expect(throws: DateNewError.invalidYear) { try PlainDate(year: 5_000_001, month: .new(1), day: 1, calendar: Hebrew()) }
    }

    @Test(.enabled(if: HebrewFastEnvironment.exhaustive)) func everyDayOfTheValidRange() {
        #expect(compare(from: -365_000_000, count: 730_000_001) == 0)
    }
}

private enum HebrewFastEnvironment {
    static var exhaustive: Bool { getenv("ICU4S_HEBREW_EXHAUSTIVE") != nil }
}

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// The arithmetic tests of icu-swift (Tests/DateArithmeticTests), on PlainDate (decisions 102, 103). Most of their
// cases come from ICU4X's tests.

import Foundation
import Testing
@testable import Dates

@Suite("DateDuration")
struct DateDurationTests {

    @Test("Factory methods")
    func factoryMethods() {
        let d1 = DateDuration.forYears(3)
        #expect(d1.years == 3 && !d1.isNegative)

        let d2 = DateDuration.forMonths(-5)
        #expect(d2.months == 5 && d2.isNegative)

        let d3 = DateDuration.forDays(100)
        #expect(d3.days == 100 && !d3.isNegative)

        let d4 = DateDuration.forWeeks(-2)
        #expect(d4.weeks == 2 && d4.isNegative)

        let d5 = DateDuration.zero
        #expect(d5.years == 0 && d5.months == 0 && d5.weeks == 0 && d5.days == 0 && !d5.isNegative)
    }

    @Test("Weeks and days decomposition")
    func weeksAndDays() {
        let d = DateDuration.forWeeksAndDays(17)
        #expect(d.weeks == 2)
        #expect(d.days == 3)
        #expect(!d.isNegative)

        let neg = DateDuration.forWeeksAndDays(-10)
        #expect(neg.weeks == 1)
        #expect(neg.days == 3)
        #expect(neg.isNegative)
    }
}

@Suite("Date Addition")
struct DateAdditionTests {

    let iso = Iso()

    // MARK: - Basic Day Offsets (from ICU4X iso.rs test_offset)

    @Test("Add 5000 days")
    func add5000Days() throws {
        let today = try PlainDate(year: 2021, month: 6, day: 23, calendar: iso)
        let expected = try PlainDate(year: 2035, month: 3, day: 2, calendar: iso)
        let result = try today.added(.forDays(5000))
        #expect(result == expected)
    }

    @Test("Subtract 5000 days")
    func subtract5000Days() throws {
        let today = try PlainDate(year: 2021, month: 6, day: 23, calendar: iso)
        let expected = try PlainDate(year: 2007, month: 10, day: 15, calendar: iso)
        let result = try today.added(.forDays(-5000))
        #expect(result == expected)
    }

    // MARK: - Month Boundary Tests (from ICU4X iso.rs)

    @Test("Feb 28 + 2 days = Mar 1 (leap year)")
    func leapYearFebBoundary() throws {
        let date = try PlainDate(year: 2020, month: 2, day: 28, calendar: iso)
        let result = try date.added(.forDays(2))
        #expect(try result == PlainDate(year: 2020, month: 3, day: 1, calendar: iso))
    }

    @Test("Feb 28 + 1 day = Feb 29 (leap year)")
    func leapYearFeb29() throws {
        let date = try PlainDate(year: 2020, month: 2, day: 28, calendar: iso)
        let result = try date.added(.forDays(1))
        #expect(try result == PlainDate(year: 2020, month: 2, day: 29, calendar: iso))
    }

    @Test("Feb 28 + 1 day = Mar 1 (non-leap year)")
    func nonLeapYearFebBoundary() throws {
        let date = try PlainDate(year: 2019, month: 2, day: 28, calendar: iso)
        let result = try date.added(.forDays(1))
        #expect(try result == PlainDate(year: 2019, month: 3, day: 1, calendar: iso))
    }

    @Test("Mar 1 - 1 day = Feb 29 (leap year)")
    func leapYearBackward() throws {
        let date = try PlainDate(year: 2020, month: 3, day: 1, calendar: iso)
        let result = try date.added(.forDays(-1))
        #expect(try result == PlainDate(year: 2020, month: 2, day: 29, calendar: iso))
    }

    // MARK: - Month Arithmetic (from ICU4X iso.rs)

    @Test("Negative month offsets")
    func negativeMonthOffsets() throws {
        let date = try PlainDate(year: 2020, month: 3, day: 1, calendar: iso)

        let minus2m = try date.added(.forMonths(-2))
        #expect(try minus2m == PlainDate(year: 2020, month: 1, day: 1, calendar: iso))

        let minus4m = try date.added(.forMonths(-4))
        #expect(try minus4m == PlainDate(year: 2019, month: 11, day: 1, calendar: iso))

        let minus24m = try date.added(.forMonths(-24))
        #expect(try minus24m == PlainDate(year: 2018, month: 3, day: 1, calendar: iso))

        let minus27m = try date.added(.forMonths(-27))
        #expect(try minus27m == PlainDate(year: 2017, month: 12, day: 1, calendar: iso))
    }

    // MARK: - Month-End Clamping (from ICU4X iso.rs)

    @Test("Jan 31 + 1 month = Feb 28 (constrain)")
    func monthEndConstrain() throws {
        let date = try PlainDate(year: 2021, month: 1, day: 31, calendar: iso)
        let result = try date.added(.forMonths(1), overflow: .constrain)
        #expect(try result == PlainDate(year: 2021, month: 2, day: 28, calendar: iso))
    }

    @Test("Jan 31 + 1 month = error (reject)")
    func monthEndReject() throws {
        let date = try PlainDate(year: 2021, month: 1, day: 31, calendar: iso)
        #expect(throws: DateAddError.self) {
            try date.added(.forMonths(1), overflow: .reject)
        }
    }

    @Test("Jan 31 + 1 month + 1 day = Mar 1 (constrain)")
    func monthEndConstrainPlusDay() throws {
        let date = try PlainDate(year: 2021, month: 1, day: 31, calendar: iso)
        let duration = DateDuration(years: 0, months: 1, days: 1)
        let result = try date.added(duration, overflow: .constrain)
        #expect(try result == PlainDate(year: 2021, month: 3, day: 1, calendar: iso))
    }

    // MARK: - Combined Duration (from ICU4X duration.rs doctest)

    @Test("1992-09-02 + 1Y2M3W4D = 1993-11-27")
    func combinedDuration() throws {
        let date = try PlainDate(year: 1992, month: 9, day: 2, calendar: iso)
        let duration = DateDuration(years: 1, months: 2, weeks: 3, days: 4)
        let result = try date.added(duration)
        #expect(result.extendedYear == 1993)
        #expect(result.month.number == 11)
        #expect(result.day == 27)
    }

    @Test("1993-11-27 - 1Y2M3W4D = 1992-09-02 (reverse)")
    func combinedDurationReverse() throws {
        let date = try PlainDate(year: 1993, month: 11, day: 27, calendar: iso)
        let duration = DateDuration(isNegative: true, years: 1, months: 2, weeks: 3, days: 4)
        let result = try date.added(duration)
        #expect(result.extendedYear == 1992)
        #expect(result.month.number == 9)
        #expect(result.day == 2)
    }

    // MARK: - Year Arithmetic

    @Test("Feb 29 + 1 year = Feb 28 (constrain)")
    func leapDayYearAdd() throws {
        let date = try PlainDate(year: 2020, month: 2, day: 29, calendar: iso)
        let result = try date.added(.forYears(1), overflow: .constrain)
        #expect(try result == PlainDate(year: 2021, month: 2, day: 28, calendar: iso))
    }

    @Test("Feb 29 + 4 years = Feb 29 (next leap)")
    func leapDayFourYears() throws {
        let date = try PlainDate(year: 2020, month: 2, day: 29, calendar: iso)
        let result = try date.added(.forYears(4))
        #expect(try result == PlainDate(year: 2024, month: 2, day: 29, calendar: iso))
    }
}

@Suite("Date Difference")
struct DateDifferenceTests {

    let iso = Iso()

    // MARK: - Day Differences

    @Test("Same date = zero duration")
    func sameDateZero() throws {
        let date = try PlainDate(year: 2024, month: 3, day: 15, calendar: iso)
        let diff = date.until(date)
        #expect(diff == .zero)
    }

    @Test("Day difference via RataDie")
    func dayDifference() throws {
        let d1 = try PlainDate(year: 2024, month: 1, day: 1, calendar: iso)
        let d2 = try PlainDate(year: 2024, month: 1, day: 31, calendar: iso)
        let diff = d1.until(d2, largestUnit: .days)
        #expect(diff.days == 30)
        #expect(!diff.isNegative)
    }

    @Test("Negative day difference")
    func negativeDayDifference() throws {
        let d1 = try PlainDate(year: 2024, month: 1, day: 31, calendar: iso)
        let d2 = try PlainDate(year: 2024, month: 1, day: 1, calendar: iso)
        let diff = d1.until(d2, largestUnit: .days)
        #expect(diff.days == 30)
        #expect(diff.isNegative)
    }

    @Test("Week difference")
    func weekDifference() throws {
        let d1 = try PlainDate(year: 2024, month: 1, day: 1, calendar: iso)
        let d2 = try PlainDate(year: 2024, month: 1, day: 22, calendar: iso)
        let diff = d1.until(d2, largestUnit: .weeks)
        #expect(diff.weeks == 3)
        #expect(diff.days == 0)
    }

    // MARK: - Year/Month Differences (from ICU4X duration.rs doctest)

    @Test("2022-10-30 until 1992-09-02 = -30Y -1M -28D")
    func yearMonthDifference() throws {
        let newer = try PlainDate(year: 2022, month: 10, day: 30, calendar: iso)
        let older = try PlainDate(year: 1992, month: 9, day: 2, calendar: iso)
        let diff = newer.until(older, largestUnit: .years)
        #expect(diff.isNegative)
        #expect(diff.years == 30)
        #expect(diff.months == 1)
        #expect(diff.days == 28)
    }

    // MARK: - Round-Trip: add then until

    @Test("Round-trip: date + duration → until = original duration (day-level)")
    func roundTripDays() throws {
        let date = try PlainDate(year: 2020, month: 6, day: 15, calendar: iso)
        for dayOffset: Int64 in [-365, -30, -1, 1, 30, 365, 1000] {
            let duration = DateDuration.forDays(dayOffset)
            let added = try date.added(duration)
            let recovered = date.until(added, largestUnit: .days)
            #expect(recovered == duration,
                    "Round-trip failed for \(dayOffset) days")
        }
    }

    @Test("Round-trip: add months then until recovers same months")
    func roundTripMonths() throws {
        // Only test dates where day doesn't need clamping (day 1)
        let date = try PlainDate(year: 2020, month: 1, day: 1, calendar: iso)
        for monthOffset: Int32 in [-24, -12, -1, 1, 6, 12, 24] {
            let duration = DateDuration.forMonths(monthOffset)
            let added = try date.added(duration)
            let recovered = date.until(added, largestUnit: .months)
            #expect(recovered.months == UInt32(abs(monthOffset)),
                    "Round-trip failed for \(monthOffset) months: got \(recovered.months)")
            #expect(recovered.isNegative == (monthOffset < 0))
        }
    }
}

@Suite("Day Arithmetic Exhaustive")
struct DayArithmeticExhaustiveTests {

    let iso = Iso()

    @Test("Day add round-trip for every day in 2000-2001")
    func dayAddRoundTrip() throws {
        let startRd = GregorianArithmetic.fixedFromGregorian(year: 2000, month: 1, day: 1)
        let endRd = GregorianArithmetic.fixedFromGregorian(year: 2001, month: 12, day: 31)

        for rdOffset in stride(from: Int64(0), through: endRd.dayNumber - startRd.dayNumber, by: 1) {
            let date = PlainDate<Iso>.fromRataDie(startRd + rdOffset, calendar: iso)

            // Check +/- 35 days
            for dayDelta: Int64 in [-35, -1, 0, 1, 35] {
                let duration = DateDuration.forDays(dayDelta)
                let added = try date.added(duration)
                let diff = date.until(added, largestUnit: .days)
                #expect(diff == duration,
                        "Day round-trip failed at RD \(startRd.dayNumber + rdOffset) + \(dayDelta)")
                #expect(added.rataDie.dayNumber - date.rataDie.dayNumber == dayDelta)
            }
        }
    }
}

/// Every calendar: a date made from the extended year, the month code and the day that it gives back is the same date
/// (the Buddhist and ROC calendars gave the ISO year as their extended year, which made the arithmetic drift).
@Suite(.serialized) struct PlainDateFieldsRoundTripTests {
    func check<C: CalendarProtocol>(_ calendar: C) throws {
        for day in stride(from: Int64(-400_000), through: 1_000_000, by: 3_331) {
            if ProcessInfo.processInfo.environment["ROUNDTRIP_TRACE"] != nil { print("day", day) }
            let date = PlainDate.fromRataDie(RataDie(day), calendar: calendar)
            let again = try PlainDate(year: .extended(date.extendedYear), month: date.month.month, day: date.day, calendar: calendar, overflow: .reject)
            #expect(again == date, "\(C.calendarIdentifier) \(date)")
        }
    }

    @Test(arguments: ["gregorian", "iso8601", "julian", "buddhist", "roc", "coptic", "ethiopian", "ethiopic-amete-alem", "hebrew", "indian",
                      "persian", "islamic-civil", "islamic-tbla", "islamic-umalqura", "islamic", "chinese", "dangi", "japanese"])
    func calendar(_ name: String) throws {
        // ROUNDTRIP_CALENDAR=hebrew: only that calendar (to find one that fails).
        if let only = ProcessInfo.processInfo.environment["ROUNDTRIP_CALENDAR"], only != name { return }
        switch name {
        case "gregorian": try check(Gregorian())
        case "iso8601": try check(Iso())
        case "julian": try check(Julian())
        case "buddhist": try check(Buddhist())
        case "roc": try check(Roc())
        case "coptic": try check(Coptic())
        case "ethiopian": try check(Ethiopian())
        case "ethiopic-amete-alem": try check(EthiopianAmeteAlem())
        case "hebrew": try check(Hebrew())
        case "indian": try check(Indian())
        case "persian": try check(Persian())
        case "islamic-civil": try check(IslamicCivil())
        case "islamic-tbla": try check(IslamicTabular())
        case "islamic-umalqura": try check(IslamicUmmAlQura())
        case "islamic": try check(IslamicAstronomical())
        case "chinese": try check(Chinese())
        case "japanese": try check(Japanese())
        default: try check(Dangi())
        }
    }
}

/// What the Gregorian-based calendars match (decision 105): Foundation and ICU, the Julian calendar before
/// 15 October 1582. ICU4X's Gregorian calendar is proleptic; these cases differ from it on purpose.
@Suite struct GregorianChangeTests {
    @Test func theChangeOf1582() throws {
        let last = try PlainDate(year: 1582, month: .new(10), day: 4, calendar: Gregorian(), overflow: .reject)
        #expect(last.rataDie == RataDie(577_735))
        let first = try last.added(.forDays(1))
        #expect((first.extendedYear, first.month.ordinal, first.day) == (1582, 10, 15))
        #expect(first.rataDie == RataDie(577_736))
        #expect(last.until(first) == .forDays(1))
    }

    @Test func julianLeapYearsBeforeTheChange() throws {
        // 1500 is a leap year by the Julian rule (not by the Gregorian one); 1700 is not.
        #expect(try PlainDate(year: 1500, month: .new(2), day: 29, calendar: Gregorian(), overflow: .reject).isInLeapYear)
        #expect((try? PlainDate(year: 1700, month: .new(2), day: 29, calendar: Gregorian(), overflow: .reject)) == nil)
        // A Julian date before the change is the same day as in the Julian calendar.
        let julian = try PlainDate(year: 1000, month: .new(3), day: 1, calendar: Julian(), overflow: .reject)
        let gregorian = julian.converting(to: Gregorian())
        #expect((gregorian.extendedYear, gregorian.month.ordinal, gregorian.day) == (1000, 3, 1))
    }

    @Test func theCalendarsOnTheGregorianOneChangeTheSameDay() throws {
        let rd = RataDie(577_735)
        for (year, calendar) in [(1582, PlainDate.fromRataDie(rd, calendar: Iso()).extendedYear), (2125, PlainDate.fromRataDie(rd, calendar: Buddhist()).extendedYear),
                                 (-329, PlainDate.fromRataDie(rd, calendar: Roc()).extendedYear)] {
            #expect(year == Int(calendar))
        }
        #expect(PlainDate.fromRataDie(rd, calendar: Iso()).day == 4 && PlainDate.fromRataDie(rd + 1, calendar: Iso()).day == 15)
    }
}

/// The eras of the Japanese calendar, as the user's swift-foundation table has them (decision 104): the 5 modern eras,
/// Meiji from 23 October 1868; before it the Gregorian era. ICU4X has the same eras.
@Suite struct JapaneseEraTests {
    func era(_ year: Int32, _ month: UInt8, _ day: UInt8) throws -> (String, Int32) {
        let date = try PlainDate(year: .extended(year), month: .new(month), day: day, calendar: Japanese(), overflow: .reject)
        guard case .era(let era) = date.year else { return ("", 0) }
        return (era.era, era.year)
    }

    @Test func boundaries() throws {
        #expect(try era(1868, 10, 22) == ("ce", 1868))
        #expect(try era(1868, 10, 23) == ("meiji", 1))
        #expect(try era(1912, 7, 29) == ("meiji", 45))
        #expect(try era(1912, 7, 30) == ("taisho", 1))
        #expect(try era(1926, 12, 25) == ("showa", 1))
        #expect(try era(1989, 1, 7) == ("showa", 64))
        #expect(try era(1989, 1, 8) == ("heisei", 1))
        #expect(try era(2019, 4, 30) == ("heisei", 31))
        #expect(try era(2019, 5, 1) == ("reiwa", 1))
    }

    @Test func fromAnEraAndAYear() throws {
        let date = try PlainDate(year: .eraYear(era: "reiwa", year: 5), month: .new(1), day: 1, calendar: Japanese(), overflow: .reject)
        #expect(date.extendedYear == 2023)
        #expect(date.converting(to: Gregorian()).extendedYear == 2023)
    }
}

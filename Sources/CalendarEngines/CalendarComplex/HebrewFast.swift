// The arithmetic of the Hebrew calendar (decision 241): the days of a year, a month and a day, and back, without a
// loop, a table, a cache or a lock. Ported from benjoffe/fast-world-calendars, hebrew/algorithms/benjoffe.hpp, at commit
// 2b64c3b3cbdb7c369201a4a73a2c56c9d4196849 (2026-12-11); the reasoning is at https://www.benjoffe.com/fast-hebrew-date.
// The C++ computes in 32-bit unsigned integers that wrap; here the same with &+, &- and &*.
//
// MIT License
//
// Copyright (c) 2026 - Ben Joffe <https://www.benjoffe.com/>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// The Hebrew calendar's arithmetic on rata die (R.D. 1 = 1 January 1, proleptic Gregorian) in 32 bits: exact for every
/// day whose R.D. fits an `Int32` (about ±5.88 million years). Months are in civil order: Tishri 1 to Elul 12; in a leap
/// year Adar I is 6, Adar II 7 and Elul 13.
enum HebrewFast {
    /// The day before 1 Tishri 1 AM (R.D. -1,373,427).
    static let epoch: Int32 = -1_373_428

    // Parts (chalakim) in a day, and the parts of a lunar month above 29 days.
    private static let partsPerDay: UInt32 = 25_920  // 24 * 1080
    private static let monthFraction: UInt32 = 13_753  // 12 * 1080 + 793
    // Whole weeks, in days, of 2^16 months of excess parts: (monthFraction << 16) / (partsPerDay * 7) * 7.
    private static let weekRemainder: UInt32 = 34_769

    // A fixed-point multiplier from days to years, 235 months of 29 days and `monthFraction` parts in 19 years:
    // ((19 * partsPerDay) << 40) / (235 * (29 * partsPerDay + monthFraction)) + 1. And the shift of the estimate,
    // ((347 - epoch) * daysToYear) >> 32. The constants are literals, so that nothing is computed at run time.
    private static let daysToYear: Int64 = 3_010_324_967
    private static let estimateShift: Int32 = 962_873

    // 9 cycles of the 47 years that begin on a Monday with no remainder of parts: everything in the positive domain.
    // shiftMonths = 1,887,378 + 181,440 * 19 * 423; shiftDays = 2,933,804 + 5,358,031 * 423.
    private static let shiftMonths: UInt32 = 1_460_120_658
    private static let shiftDays: UInt32 = 2_269_380_917

    /// x % 7 for x up to 178,956,972.
    @inline(__always) private static func mod7(_ x: UInt32) -> UInt32 {
        (x &* 613_566_757) >> 29  // (1 << 32) / 7 + 1
    }

    /// x / 19 for x up to about 88% of the 32-bit range.
    @inline(__always) private static func div19(_ x: UInt32) -> UInt32 {
        UInt32(truncatingIfNeeded: (UInt64(x) &* 1_808_407_283) >> 35)  // (1 << 35) / 19 + 1
    }

    /// The days from `epoch` to 1 Tishri of `year`.
    @inline(__always) static func daysBeforeYear(_ year: Int32) -> Int32 {
        // The months (235 in 19 years).
        let m = UInt32(bitPattern: year) &* 235 &+ shiftMonths
        let months = div19(m)
        let monthInCycle = m &- 19 &* months
        // The parts.
        let high = months >> 16
        let parts = months &* monthFraction &- high &* (weekRemainder &* partsPerDay)
        let days = parts / partsPerDay
        let partsOfDay = parts % partsPerDay
        // The weekday of the molad (Monday 0 ... Sunday 6), and the postponements.
        let weekday = mod7(months &+ days)
        let mondayBump: UInt32 = monthInCycle < 7 && partsOfDay >= 23_269 ? 1 : 0
        let tuesdayBump: UInt32 = monthInCycle < 12 && partsOfDay >= 16_404 ? 2 : 0
        let weekdayBump = 1 - (weekday & 1)
        let moladBump = weekday != 0 ? tuesdayBump : mondayBump
        let bump = weekday > 1 ? weekdayBump : moladBump
        let day = months &* 29 &+ high &* weekRemainder &+ days
        return Int32(bitPattern: day &- shiftDays &+ bump)
    }

    /// The day of the year from 0 when `rd` is in `year`; a value above 2^32 - 385 when it is in the year before.
    @inline(__always) private static func dayOfYear(_ rd: Int32, _ year: Int32) -> UInt32 {
        UInt32(bitPattern: rd) &- UInt32(bitPattern: epoch) &- UInt32(bitPattern: daysBeforeYear(year))
    }

    /// The days of a year: 353, 354, 355, 383, 384 or 385.
    @inline(__always) static func daysInYear(_ year: Int32) -> UInt32 {
        UInt32(bitPattern: daysBeforeYear(year &+ 1) &- daysBeforeYear(year))
    }

    /// Whether a year has 13 months: (7 × year + 1) mod 19 < 7, for the years -536,838,161 to 536,903,679.
    @inline(__always) static func isLeapYear(_ year: Int32) -> Bool {
        let multiplier: UInt32 = 1_582_356_372  // (7 << 32) / 19
        return UInt32(bitPattern: year) &* multiplier &+ 0x1436_0000 < multiplier
    }

    /// The days of a month (civil order) in a year of `yearLength` days.
    @inline(__always) static func daysInMonth(_ month: UInt32, yearLength: UInt32) -> UInt32 {
        // From Adar I on in a leap year, and the month that a complete (2) or deficient (3) year changes, the other length.
        let leap = month >= 6 && yearLength > 355
        let changed = month == (yearLength &* 0x4428_0000) >> 30
        return 29 + ((month & 1) ^ (leap || changed ? 1 : 0))
    }

    /// The year, the month (civil order) and the day of `rd`.
    static func date(_ rd: Int32) -> (year: Int32, month: UInt32, day: UInt32) {
        // An estimate of the year that may be one too small, never too large.
        let offset = Int32(truncatingIfNeeded: (Int64(rd) &* daysToYear) >> 32)
        let estimate = (offset &+ estimateShift) >> 8
        let day0 = dayOfYear(rd, estimate)
        let day1 = dayOfYear(rd, estimate &+ 1)
        let undershot = day1 < 385
        let length = day0 &- day1
        let day = undershot ? day1 : day0
        // The month and the day from the day of the year and the year's length.
        let k: UInt32 = day < 88 ? 239 : 187
        let p = (length &* k) & 255
        let n = day &* 2218 &+ 62_048 &+ p &* 32
        return (undershot ? estimate &+ 1 : estimate, n >> 16, (n & 0xFFFF) / 2218 + 1)
    }

    /// The day of the year (from 1) of a month (civil order) and day, and the start of the year (`daysBeforeYear`).
    @inline(__always) static func dayOfYear(year: Int32, month: UInt32, day: UInt32) -> (dayOfYear: Int32, yearStart: Int32) {
        let start = daysBeforeYear(year)
        let length = Int32(bitPattern: UInt32(bitPattern: daysBeforeYear(year &+ 1) &- start))
        let leap = isLeapYear(year)
        let monthDays = Int32((month * 945 - 926 + (leap ? 8 : 0)) / 32)
        let type = length - (leap ? 384 : 354)  // -1 deficient, 0 regular, 1 complete
        let dayValue = 5 - Int32(month) * 2 < type ? Int32(day) + type : Int32(day)
        return (monthDays + dayValue, start)
    }

    /// The R.D. of a year, a month (civil order) and a day.
    @inline(__always) static func rataDie(year: Int32, month: UInt32, day: UInt32) -> Int32 {
        let (dayOfYear, start) = dayOfYear(year: year, month: month, day: day)
        return epoch &- 1 &+ start &+ dayOfYear
    }
}

// DurationFormatter (overnight T10) against ICU4C's MeasureFormat::formatMeasures in its 4 widths: the durations of
// Verification/duration-cases.txt in en, de, ja, ar, fr (Tests/Golden/durations-icu4c.txt, from
// Verification/oracle/icu_durations.cpp; all locales in Scripts/verify-icu4c.sh units).

import Durations
import Foundation
import Testing
import TestSupport

@Suite struct DurationTests {
    @Test func measureFormatOfICU4C() throws {
        let durations = try String(contentsOfFile: LoadedData.checkout + "/Verification/duration-cases.txt", encoding: .utf8).split(separator: "\n")
            .filter { !$0.hasPrefix("#") }.map { $0.split(separator: " ").map { Double($0)! } }
        let names = ["year", "month", "week", "day", "hour", "minute", "second", "millisecond", "microsecond", "nanosecond"]
        let styles: [String: DurationFormatter.Style] = ["long": .long, "short": .short, "narrow": .narrow, "digital": .digital]
        var same = 0, wrong: [String] = []
        for line in golden("durations-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let formatter = DurationFormatter(units: full.unitFormat, units: names, inLocaleIdentifier: f[0], style: styles[f[1]]!)
            let d = durations[Int(f[2])! - 1]
            let got = formatter.format(Duration(years: d[0], months: d[1], weeks: d[2], days: d[3], hours: d[4], minutes: d[5], seconds: d[6],
                                                milliseconds: d[7], microseconds: d[8], nanoseconds: d[9]))
            if got == f[3] { same += 1 } else { wrong.append("\(f[0]) \(f[1]) \(f[2]): \(got) | ICU4C \(f[3])") }
        }
        #expect(same == 720 && wrong.isEmpty, "\(same) the same; \(wrong.prefix(10))")
    }
}

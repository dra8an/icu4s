// ICU4X's relative time tests (components/experimental/tests/relativetime/tests.rs, ICU4X at d39c574): the
// generate_test! cases, every width and unit, numeric always and auto, in en and ar-EG. The cases are in
// Tests/Golden/icu4x-relativetime.tsv (Verification/icu4x_relativetime_cases.py); ICU4C gives the same 672 texts
// (checked 2026-11-25 with Verification/oracle/icu_relative_time.cpp).

import Testing
import Core
import Numbers
@testable import RelativeDates
import TestSupport

@Suite struct ICU4XRelativeTimeTests {
    @Test func generatedCases() throws {
        let cases = golden("icu4x-relativetime.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        #expect(cases.count == 672)
        let widths: [String: RelativeDateStyle] = ["long": .long, "short": .short, "narrow": .narrow]
        let units = Dictionary(uniqueKeysWithValues: RelativeTimeFormatter.Unit.allCases.map { ("\($0)", $0) })
        var wrong: [String] = []
        for f in cases {
            let unit = try #require(units[f[2]], "\(f[2])")
            let formatter = full.relativeDateFormat.relativeTimeFormatter(unit: unit, width: widths[f[1]]!, numeric: f[3] == "auto" ? .auto : .always,
                                                                          inLocaleIdentifier: f[0])
            let made = formatter.format(try #require(DecimalNumber(f[4])))
            if !made.unicodeScalars.elementsEqual(f[5].unicodeScalars) { wrong.append("\(f[0]) \(f[1]) \(f[2]) \(f[3]) \(f[4]): \(made) | \(f[5])") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }
}

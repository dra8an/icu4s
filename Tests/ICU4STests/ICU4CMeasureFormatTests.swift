// ICU4C's measfmttest.cpp, the tests that format one measure with MeasureFormat (Tests/Golden/measfmttest-cases.tsv,
// taken out by Verification/measfmttest_cases.py): a MeasureFormat with a width is the number skeleton
// "unit/<identifier> unit-width-…" here, as ICU4C's MeasureFormat is a LocalizedNumberFormatter inside.

import Testing
@testable import ICU4SNumbers
import ICU4SUnits
import ICU4STestSupport

@Suite struct ICU4CMeasureFormatTests {
    @Test func oneMeasure() throws {
        var counts: [String: Int] = [:]
        for line in golden("measfmttest-cases.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let formatter = try #require(numberFormatter(skeleton: f[2], locale: f[1]), "\(f[0]) \(f[2])")
            #expect(formatter.format(Double(f[3])!) == f[4], "\(f[0]) \(f[1]) \(f[2]) \(f[3])")
            counts[f[0], default: 0] += 1
        }
        #expect(counts == ["TestGram": 2, "TestGreek": 56, "Test20332_PersonUnits": 12, "TestSimplePer": 16, "TestNumeratorPlurals": 4,
                           "TestUnitPerUnitResolution": 1, "TestIndividualPluralFallback": 1, "Test10219FractionalPlurals": 6], "\(counts)")
    }
}

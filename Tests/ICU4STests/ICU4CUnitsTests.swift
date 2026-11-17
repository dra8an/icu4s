// units_test.cpp of ICU4C: the conversion of units.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SUnits
import ICU4STestSupport

@Suite struct ICU4CUnitsTests {
    static let data = full.unitConversion.data

    /// testConverterWithCLDRTests: the test data of CLDR (Tests/Golden/cldr-unitsTest.txt, a copy of ICU4C's file).
    /// 1000 of a unit, converted to another unit, is the number of the file to 4 digits; and back it is 1000.
    @Test func testConverterWithCLDRTests() throws {
        let text = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/cldr-unitsTest.txt", encoding: .utf8)
        var checked = 0
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count == 5 else { continue }
            let (x, y) = (fields[1], fields[2])
            let expected = try #require(Double(fields[4].replacing(",", with: "")), "\(line)")
            let source = try #require(ICU4CUnitsTests.data.unit(x), "\(x)"), target = try #require(ICU4CUnitsTests.data.unit(y), "\(y)")
            #expect(ICU4CUnitsTests.data.convertibility(source, target) != .unconvertible, "\(x) \(y)")
            let converter = try #require(UnitsConverter(source, target, ICU4CUnitsTests.data), "\(x) to \(y)")
            let got = converter.convert(1000)
            #expect(abs(got - expected) <= 0.0001 * abs(expected), "1000 \(x) to \(y): \(got), expected \(expected)")
            // The scale of Beaufort has whole numbers: it does not come back (a known problem of the test data).
            if !x.hasPrefix("beaufort") { #expect(abs(converter.convertInverse(got) - 1000) <= 0.0001, "back to \(x) from \(y)") }
            checked += 1
        }
        #expect(checked == 237)
    }

    @Test func thePublicConversion() {
        let conversion = full.unitConversion
        #expect(conversion.convert(1000, from: "foot", to: "meter") == 304.8 && conversion.convert(100, from: "celsius", to: "fahrenheit").map { abs($0 - 212) < 1e-9 } == true)
        #expect(conversion.convert(1, from: "foot", to: "second") == nil && conversion.convert(1, from: "feet", to: "meter") == nil)
        #expect(conversion.quantity(ofUnitIdentifier: "mile-per-hour") == "speed" && conversion.quantity(ofUnitIdentifier: "foot") == "length")
    }
}

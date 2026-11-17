// measfmttest.cpp of ICU4C: the tests of unit identifiers.
// Tests/Golden/measfmttest-identifiers.tsv has the cases of TestIdentifiers and TestInvalidIdentifiers, taken from the C++ file.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SUnits
import ICU4STestSupport

@Suite struct ICU4CMeasureUnitTests {
    static let data = UnitData(table: TableReader(table: full.unitFormat.units, locales: full.unitFormat.locales, kind: 10, name: "units"), locale: "en")

    func normal(_ identifier: String) -> String? { MeasureUnit(identifier, data: ICU4CMeasureUnitTests.data)?.serialized() }

    /// An identifier and its one form. (The empty identifier, the unit with no dimension of ICU4C, is no unit in the library.)
    @Test func TestIdentifiers() {
        var checked = 0
        for line in golden("measfmttest-identifiers.tsv") where line.hasPrefix("valid\t") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if fields[1].isEmpty { continue }
            #expect(normal(fields[1]) == fields[2], "\(fields[1])")
            checked += 1
        }
        #expect(checked == 54)
    }

    @Test func TestInvalidIdentifiers() {
        var checked = 0
        for line in golden("measfmttest-identifiers.tsv") where line.hasPrefix("invalid\t") {
            let identifier = String(line.dropFirst(8))
            #expect(normal(identifier) == nil, "\(identifier)")
            checked += 1
        }
        #expect(checked == 42)
    }

    /// TestParseBuiltIns: every unit of CLDR is an identifier in its one form. (The temperature with no scale,
    /// "generic", is not an identifier, in ICU4C as well.)
    @Test func TestParseBuiltIns() throws {
        let units = try String(contentsOfFile: LoadedData.checkout + "/Verification/units.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        let other = units.filter { normal($0) != $0 }
        #expect(units.count == 238 && other == ["generic"])
    }

    /// TestKilogramIdentifier: the kilogram is the gram with the prefix kilo.
    @Test func TestKilogramIdentifier() throws {
        let kilogram = try #require(MeasureUnit("kilogram", data: ICU4CMeasureUnitTests.data))
        #expect(kilogram.singles.count == 1 && kilogram.singles[0].name == "gram" && kilogram.singles[0].prefix?.name == "kilo")
        let microgram = try #require(MeasureUnit("microgram", data: ICU4CMeasureUnitTests.data))
        #expect(microgram.singles[0].name == "gram" && microgram.singles[0].prefix?.power == -6)
    }
}

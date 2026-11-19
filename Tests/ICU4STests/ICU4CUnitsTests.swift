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

    /// testUnitPreferencesWithCLDRTests: the test data of CLDR (Tests/Golden/cldr-unitPreferencesTest.txt, a copy of
    /// ICU4C's file). A number of a unit, for a usage in a region, is the numbers and the units of the file.
    @Test func testUnitPreferencesWithCLDRTests() throws {
        let text = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/cldr-unitPreferencesTest.txt", encoding: .utf8)
        var checked = 0
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count == 9 || fields.count == 11 else { continue }
            let (usage, region, inputUnit) = (fields[1], fields[2], fields[5])
            let input = try #require(Double(fields[4]), "\(line)")
            // The expected measures: a whole number and a unit for each larger part, then the number (as a ratio and
            // as a decimal) and the unit of the smallest part.
            var amounts: [Double] = [], units: [String] = []
            if fields.count == 11 {
                amounts.append(try #require(Double(fields[6])))
                units.append(fields[7])
            }
            amounts.append(try #require(Double(fields[fields.count - 2])))
            units.append(fields[fields.count - 1])
            let unit = try #require(ICU4CUnitsTests.data.unit(inputUnit), "\(inputUnit)")
            let router = try #require(UnitsRouter(input: unit, usage: usage, region: region, ICU4CUnitsTests.data), "\(line)")
            let route = router.route(input)
            let (values, _) = route.converter.convert(input, round: nil)
            #expect(route.unit.serialized() == units.joined(separator: "-and-"), "\(line)")
            #expect(values.count == amounts.count, "\(line)")
            for (value, expected) in zip(values, amounts) {
                let permitted = expected == 0 ? 0.00000001 : abs(0.0000000001 * expected)
                #expect(abs(value - expected) <= permitted, "\(line): \(value)")
            }
            checked += 1
        }
        #expect(checked == 370)
    }

    // The next 4 tests read their cases from Tests/Golden/units-test-cases.tsv, which Verification/units_test_cases.py
    // takes from the C++ file.
    static func cases(_ test: String) -> [[String]] {
        golden("units-test-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }.filter { $0[0] == test }
    }

    @Test func testExtractConvertibility() throws {
        let cases = ICU4CUnitsTests.cases("convertibility")
        #expect(cases.count == 20)
        for fields in cases {
            let source = try #require(ICU4CUnitsTests.data.unit(fields[1]), "\(fields[1])"), target = try #require(ICU4CUnitsTests.data.unit(fields[2]), "\(fields[2])")
            let expected: ConversionData.Convertibility = fields[3] == "CONVERTIBLE" ? .convertible : fields[3] == "RECIPROCAL" ? .reciprocal : .unconvertible
            #expect(ICU4CUnitsTests.data.convertibility(source, target) == expected, "\(fields[1]) to \(fields[2])")
        }
    }

    /// The number of "per-100": a unit with one is a compound unit.
    @Test func testUnitsConstantsDenomenator() throws {
        let cases = ICU4CUnitsTests.cases("constant")
        #expect(cases.count == 59)
        for fields in cases {
            let unit = try #require(ICU4CUnitsTests.data.unit(fields[1]), "\(fields[1])")
            #expect(unit.constantDenominator == UInt64(fields[2]), "\(fields[1])")
            if unit.constantDenominator != 0 { #expect(unit.isCompound && !unit.isMixed, "\(fields[1])") }
        }
    }

    @Test func testUnitsConstantsDenomenator_getIdentifier() {
        let cases = ICU4CUnitsTests.cases("identifier")
        #expect(cases.count == 17)
        for fields in cases { #expect(ICU4CUnitsTests.data.unit(fields[1])?.serialized() == fields[2], "\(fields[1])") }
    }

    @Test func testConverter() throws {
        let cases = ICU4CUnitsTests.cases("converter")
        #expect(cases.count == 83)
        func near(_ one: Double, _ other: Double, _ delta: Double) -> Bool { one == other || abs(one - other) <= delta }
        for fields in cases {
            let source = try #require(ICU4CUnitsTests.data.unit(fields[1]), "\(fields[1])"), target = try #require(ICU4CUnitsTests.data.unit(fields[2]), "\(fields[2])")
            let input = try #require(Double(fields[3])), expected = try #require(Double(fields[4]))
            let converter = try #require(UnitsConverter(source, target, ICU4CUnitsTests.data), "\(fields[1]) to \(fields[2])")
            #expect(near(converter.convert(input), expected, expected == 0 ? 1e-12 : 1e-6 * abs(expected)), "\(fields): \(converter.convert(input))")
            #expect(near(converter.convertInverse(expected), input, input == 0 ? 1e-12 : 1e-6 * abs(input)), "\(fields) back: \(converter.convertInverse(expected))")
        }
    }

    @Test func testConversionInfo() throws {
        let cases: [(String, String, Double, Double, Bool)] = [
            ("meter", "meter", 1.0, 0, false), ("meter", "foot", 3.28084, 0, false), ("foot", "meter", 0.3048, 0, false),
            ("celsius", "kelvin", 1, 273.15, false), ("fahrenheit", "kelvin", 5.0 / 9.0, 255.372, false),
            ("fahrenheit", "celsius", 5.0 / 9.0, -17.7777777778, false), ("celsius", "fahrenheit", 9.0 / 5.0, 32, false),
            ("fahrenheit", "fahrenheit", 1.0, 0, false), ("mile-per-gallon", "liter-per-100-kilometer", 0.00425143707, 0, true),
        ]
        for (from, to, rate, offset, reciprocal) in cases {
            let source = try #require(ICU4CUnitsTests.data.unit(from)), target = try #require(ICU4CUnitsTests.data.unit(to))
            let info = try #require(UnitsConverter(source, target, ICU4CUnitsTests.data)).info
            #expect(abs(info.rate - rate) <= (rate == 0 ? 1e-12 : 1e-6 * abs(rate)), "\(from) to \(to): the rate \(info.rate)")
            #expect(abs(info.offset - offset) <= (offset == 0 ? 1e-12 : 1e-6 * abs(offset)), "\(from) to \(to): the offset \(info.offset)")
            #expect(info.reciprocal == reciprocal, "\(from) to \(to)")
        }
    }

    /// The numbers of the parts of a mixed unit: whole numbers but the last, which is near the expected number.
    @Test func testComplexUnitsConverter() throws {
        let epsilon = Double.ulpOfOne
        let cases: [(String, String, String, Double, [Double], Double)] = [
            ("1.9999", "foot", "foot-and-inch", 1.9999, [1, 11.9988], 0),
            ("2-eps", "foot", "foot-and-inch", 2.0 - epsilon, [2, 0], 0),
            ("2-3eps", "foot", "foot-and-inch", 2.0 - 3 * epsilon, [1, 12 - 36 * epsilon], 12 * epsilon),
            ("2-eps", "light-year", "light-year-and-meter", 2.0 - epsilon, [2, 0], 0),
            ("1-eps", "light-year", "light-year-and-meter", 1.0 - epsilon, [1, 0], 0),
            ("1 + 1e-15", "light-year", "light-year-and-meter", 1.0 + 1e-15, [1, 9.46073], 1.5),
            ("1 + eps", "light-year", "light-year-and-meter", 1.0 + epsilon, [1, 2.1], 0.001),
            ("Negative number conversion", "yard", "mile-and-yard", -1800, [-1, -40], 1e-10),
        ]
        for (message, from, to, value, expected, accuracy) in cases {
            let input = try #require(ICU4CUnitsTests.data.unit(from)), output = try #require(ICU4CUnitsTests.data.unit(to))
            let converter = try #require(ComplexUnitsConverter(input: input, output: output, ICU4CUnitsTests.data), "\(message)")
            let (values, _) = converter.convert(value, round: nil)
            #expect(values.count == 2 && values[0] == expected[0], "\(message) \(from): \(values)")
            if values.count == 2 { #expect(abs(values[1] - expected[1]) <= accuracy, "\(message) \(from): \(values)") }
        }
    }

    /// The parts of a mixed unit come back in the order of the unit, whatever their sizes.
    @Test func testComplexUnitsConverterSorting() throws {
        let meter = try #require(ICU4CUnitsTests.data.unit("meter"))
        for (to, value, expected, accuracy) in [("inch-and-foot", 10.0, [9.70079, 32], 0.00001), ("inch-and-yard-and-foot", 100.0, [1.0079, 109, 1], 0.0001)] {
            let output = try #require(ICU4CUnitsTests.data.unit(to))
            let (values, index) = try #require(ComplexUnitsConverter(input: meter, output: output, ICU4CUnitsTests.data)).convert(value, round: nil)
            #expect(values.count == expected.count && index == 0, "\(to): \(values)")
            for (one, other) in zip(values, expected) { #expect(abs(one - other) <= accuracy, "\(to): \(values)") }
        }
    }

    // units_data_test.cpp

    @Test func testGetUnitCategory() throws {
        for (unit, expected) in [("kilogram-per-cubic-meter", "mass-density"), ("cubic-meter-per-kilogram", "specific-volume"), ("meter-per-second", "speed"),
                                 ("second-per-meter", "speed"), ("cubic-meter-per-meter", "consumption"), ("meter-per-cubic-meter", "consumption"),
                                 ("kilogram-meter-per-square-meter-square-second", "pressure")] {
            #expect(ICU4CUnitsTests.data.quantity(of: try #require(ICU4CUnitsTests.data.unit(unit))) == expected, "\(unit)")
        }
    }

    /// Every simple unit has a base unit, and a factor or a special scale.
    @Test func testGetAllConversionRates() throws {
        let units = ICU4CMeasureUnitTests.data
        var count = 0
        // The simple units are the units of CLDR's test data for conversion (and more).
        let text = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/cldr-unitsTest.txt", encoding: .utf8)
        var names: Set<String> = []
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            if fields.count == 5, let unit = MeasureUnitImpl(fields[1], data: units) { for single in unit.singles { names.insert(single.name) } }
        }
        for name in names {
            let info = try #require(ICU4CUnitsTests.data.info(name), "\(name)")
            #expect(!info.baseUnit.isEmpty && (!info.factor.isEmpty || !info.special.isEmpty), "\(name)")
            count += 1
        }
        #expect(count > 140)
    }

    /// The first and the last unit of the preferences for a usage in a region.
    @Test func testGetPreferencesFor() throws {
        let cases: [(String, String, String, String, String, String)] = [
            ("US road", "length", "road", "US", "mile", "foot"), ("001 road", "length", "road", "001", "kilometer", "meter"),
            ("US lengths", "length", "default", "US", "mile", "inch"), ("001 lengths", "length", "default", "001", "kilometer", "centimeter"),
            ("XX road falls back to 001", "length", "road", "XX", "kilometer", "meter"),
            ("XX default falls back to 001", "length", "default", "XX", "kilometer", "centimeter"),
            ("Unknown usage US", "length", "foobar", "US", "mile", "inch"), ("Unknown usage 001", "length", "foobar", "XX", "kilometer", "centimeter"),
            ("Fallback", "length", "person-height-xyzzy", "DE", "centimeter", "centimeter"),
            ("Fallback twice", "length", "person-height-xyzzy-foo", "DE", "centimeter", "centimeter"),
            ("001 area", "area", "default", "001", "square-kilometer", "square-centimeter"), ("GB area", "area", "default", "GB", "square-mile", "square-inch"),
            ("001 area geograph", "area", "geograph", "001", "square-kilometer", "square-kilometer"),
            ("GB area geograph", "area", "geograph", "GB", "square-mile", "square-mile"),
            ("CA person-height", "length", "person-height", "CA", "foot-and-inch", "inch"),
            ("AT person-height", "length", "person-height", "AT", "meter-and-centimeter", "meter-and-centimeter"),
        ]
        for (name, category, usage, region, biggest, smallest) in cases {
            let preferences = try #require(ICU4CUnitsTests.data.preferences(category: category, usage: usage, region: region), "\(name)")
            #expect(preferences.first?.unit == biggest && preferences.last?.unit == smallest, "\(name): \(preferences.map(\.unit))")
        }
        // A quantity with no preferences.
        #expect(ICU4CUnitsTests.data.preferences(category: "nonsense", usage: "default", region: "001") == nil)
    }

    @Test func thePublicConversion() {
        let conversion = full.unitConversion
        #expect(conversion.convert(1000, from: "foot", to: "meter") == 304.8 && conversion.convert(100, from: "celsius", to: "fahrenheit").map { abs($0 - 212) < 1e-9 } == true)
        #expect(conversion.convert(1, from: "foot", to: "second") == nil && conversion.convert(1, from: "feet", to: "meter") == nil)
        #expect(conversion.quantity(ofUnitIdentifier: "mile-per-hour") == "speed" && conversion.quantity(ofUnitIdentifier: "foot") == "length")
    }
}

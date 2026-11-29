// measfmttest.cpp of ICU4C: the tests of unit identifiers.
// Tests/Golden/measfmttest-identifiers.tsv has the cases of TestIdentifiers and TestInvalidIdentifiers, taken from the C++ file.

import Foundation
import Testing
@testable import Core
@testable import Units
@testable import MeasureUnits
import TestSupport

@Suite struct MeasureUnitTests {
    static let data = UnitData(table: TableReader(table: full.unitFormat.units, locales: full.unitFormat.locales, kind: 10, name: "units"), locale: "en")

    func normal(_ identifier: String) -> String? { MeasureUnitImpl(identifier, data: MeasureUnitTests.data)?.serialized() }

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

    /// The parser tries simple units and old names of at most `dashesInNames` dashes, and none at a "-" (S2,
    /// 2026-11-28): no name of CLDR's units.xml (convertUnit sources, unitAlias types) has more, or starts with one.
    @Test func namesHaveFewDashes() throws {
        let xml = try String(contentsOfFile: LoadedData.checkout + "/work/cldr/common/supplemental/units.xml", encoding: .utf8)
        var names: [Substring] = []
        for line in xml.split(separator: "\n") {
            // The attributes are quoted with ' or ".
            for mark in ["<convertUnit source=", "<unitAlias type="] {
                guard let range = line.range(of: mark), range.upperBound < line.endIndex else { continue }
                let quote = line[range.upperBound]
                names.append(line[line.index(after: range.upperBound)...].prefix { $0 != quote })
            }
        }
        #expect(names.count > 150)
        let most = names.map { $0.filter { $0 == "-" }.count }.max() ?? 0
        #expect(most <= MeasureUnitImpl.dashesInNames)
        #expect(most == MeasureUnitImpl.dashesInNames)
        #expect(!names.contains { $0.hasPrefix("-") })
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
        let kilogram = try #require(MeasureUnitImpl("kilogram", data: MeasureUnitTests.data))
        #expect(kilogram.singles.count == 1 && kilogram.singles[0].name == "gram" && kilogram.singles[0].prefix?.name == "kilo")
        let microgram = try #require(MeasureUnitImpl("microgram", data: MeasureUnitTests.data))
        #expect(microgram.singles[0].name == "gram" && microgram.singles[0].prefix?.power == -6)
    }

    // The operations on units (decision 78): MeasureUnit. Where ICU4C sets an error, the result is nil.

    func unit(_ identifier: String) throws -> MeasureUnit { try #require(full.unitFormat.unit(identifier: identifier), "\(identifier)") }

    func verifySingle(_ unit: MeasureUnit?, _ prefix: MeasureUnit.Prefix, _ power: Int, _ identifier: String) {
        guard let unit else { Issue.record("no unit for \(identifier)"); return }
        #expect(unit.complexity == .single && unit.prefix == prefix && unit.dimensionality == power && unit.identifier == identifier, "\(identifier)")
        #expect(full.unitFormat.unit(identifier: identifier) == unit, "\(identifier) parsed")
    }

    func verifyCompound(_ unit: MeasureUnit?, _ identifier: String, _ parts: [String]) {
        guard let unit else { Issue.record("no unit for \(identifier)"); return }
        #expect(unit.complexity == .compound && unit.identifier == identifier, "\(identifier)")
        #expect(unit.singleUnits.map(\.identifier) == parts, "\(identifier)")
    }

    @Test func TestCompoundUnitOperations() throws {
        #expect(full.unitFormat.unit(identifier: "kilometer-per-second-joule") != nil)
        let kilometer = try unit("kilometer"), cubicMeter = try unit("cubic-meter")
        let meter = try #require(kilometer.withPrefix(.one))
        let centimeter1 = kilometer.withPrefix(.centi), centimeter2 = meter.withPrefix(.centi), cubicDecimeter = cubicMeter.withPrefix(.deci)
        verifySingle(kilometer, .kilo, 1, "kilometer")
        verifySingle(meter, .one, 1, "meter")
        verifySingle(centimeter1, .centi, 1, "centimeter")
        verifySingle(centimeter2, .centi, 1, "centimeter")
        verifySingle(cubicDecimeter, .deci, 3, "cubic-decimeter")
        #expect(centimeter1 == centimeter2 && centimeter1 != kilometer)

        let squareMeter = meter.withDimensionality(2), overCubicCentimeter = centimeter1?.withDimensionality(-3)
        let quarticKilometer = try #require(kilometer.withDimensionality(4)), overQuarticKilometer1 = kilometer.withDimensionality(-4)
        verifySingle(squareMeter, .one, 2, "square-meter")
        verifySingle(overCubicCentimeter, .centi, -3, "per-cubic-centimeter")
        verifySingle(quarticKilometer, .kilo, 4, "pow4-kilometer")
        verifySingle(overQuarticKilometer1, .kilo, -4, "per-pow4-kilometer")
        #expect(quarticKilometer != overQuarticKilometer1)
        let overQuarticKilometer2 = quarticKilometer.reciprocal()
        let overQuarticKilometer3 = kilometer.product(kilometer)?.product(kilometer)?.product(kilometer)?.reciprocal()
        let overQuarticKilometer4 = meter.withDimensionality(4)?.reciprocal()?.withPrefix(.kilo)
        for (one, name) in [(overQuarticKilometer2, "2"), (overQuarticKilometer3, "3"), (overQuarticKilometer4, "4")] {
            verifySingle(one, .kilo, -4, "per-pow4-kilometer")
            #expect(overQuarticKilometer1 == one, "\(name)")
        }

        let kiloSquareSecond = try #require(try unit("second").withDimensionality(2)?.withPrefix(.kilo))
        let meterSecond = try #require(meter.product(kiloSquareSecond))
        let cubicMeterSecond1 = meter.withDimensionality(3)?.product(kiloSquareSecond)
        let centimeterSecond1 = meter.withPrefix(.centi)?.product(kiloSquareSecond)
        let secondCubicMeter = try #require(meter.withDimensionality(3).flatMap { kiloSquareSecond.product($0) })
        let secondCentimeter = try #require(meter.withPrefix(.centi).flatMap { kiloSquareSecond.product($0) })
        let secondCentimeterPerKilometer = kilometer.reciprocal().flatMap { secondCentimeter.product($0) }
        verifySingle(kiloSquareSecond, .kilo, 2, "square-kilosecond")
        verifyCompound(meterSecond, "meter-square-kilosecond", ["meter", "square-kilosecond"])
        verifyCompound(cubicMeterSecond1, "cubic-meter-square-kilosecond", ["cubic-meter", "square-kilosecond"])
        verifyCompound(centimeterSecond1, "centimeter-square-kilosecond", ["centimeter", "square-kilosecond"])
        verifyCompound(secondCubicMeter, "cubic-meter-square-kilosecond", ["cubic-meter", "square-kilosecond"])
        verifyCompound(secondCentimeter, "centimeter-square-kilosecond", ["centimeter", "square-kilosecond"])
        verifyCompound(secondCentimeterPerKilometer, "centimeter-square-kilosecond-per-kilometer", ["centimeter", "square-kilosecond", "per-kilometer"])
        #expect(cubicMeterSecond1 == secondCubicMeter && secondCubicMeter != secondCentimeter)

        // No power or prefix on a compound unit.
        #expect(meterSecond.dimensionality == nil && meterSecond.withDimensionality(3) == nil)
        #expect(meterSecond.prefix == nil && meterSecond.withPrefix(.centi) == nil)

        // The first 10 characters of an identifier.
        let centimeter3 = try unit(String(secondCentimeter.identifier.prefix(10)))
        verifySingle(centimeter3, .centi, 1, "centimeter")
        #expect(centimeter1 == centimeter3)

        let footInch = try unit("foot-and-inch"), inchFoot = try unit("inch-and-foot")
        #expect(footInch.complexity == .mixed && footInch.identifier == "foot-and-inch" && footInch.singleUnits.map(\.identifier) == ["foot", "inch"])
        #expect(inchFoot.complexity == .mixed && inchFoot.identifier == "inch-and-foot" && inchFoot.singleUnits.map(\.identifier) == ["inch", "foot"])
        #expect(footInch != inchFoot)

        let dimensionless = MeasureUnit.dimensionless, dimensionless2 = try unit("")
        #expect(dimensionless == dimensionless2)
        // From no unit, by product.
        let kilometer2 = dimensionless.product(kilometer)
        verifySingle(kilometer2, .kilo, 1, "kilometer")
        #expect(kilometer == kilometer2)

        // Powers up to 15.
        let power15 = try unit("pow15-kilometer")
        verifySingle(power15, .kilo, 15, "pow15-kilometer")
        #expect(full.unitFormat.unit(identifier: "pow16-kilometer") == nil && power15.product(kilometer) == nil)
        let powerN15 = try unit("per-pow15-kilometer")
        verifySingle(powerN15, .kilo, -15, "per-pow15-kilometer")
        #expect(full.unitFormat.unit(identifier: "per-pow16-kilometer") == nil && overQuarticKilometer1.flatMap { powerN15.product($0) } == nil)
    }

    @Test func TestDimensionlessBehaviour() throws {
        let dimensionless = MeasureUnit.dimensionless
        #expect(dimensionless.singleUnits.isEmpty)
        verifySingle(try unit("mile").product(dimensionless), .one, 1, "mile")
        #expect(dimensionless.prefix == .one)
        let modified = try #require(dimensionless.withPrefix(.kilo))
        #expect(modified.singleUnits.isEmpty && modified.prefix == .one)
        #expect(dimensionless.complexity == .single && dimensionless.dimensionality == 0)
        let lower = try #require(dimensionless.withDimensionality(-1))
        #expect(lower.dimensionality == 0 && lower.identifier == "")
    }

    @Test func TestIdentifierDetails() throws {
        let joule = try unit("joule")
        #expect(joule.identifier == "joule")
        // A prefix that does not exist (ICU4C's prefix 99) cannot be named here.
        #expect(joule.withPrefix(MeasureUnit.Prefix(base: 10, power: 99)) == nil)
        let hecto = try #require(joule.withPrefix(.hecto))
        #expect(hecto.identifier == "hectojoule")
        #expect(hecto.withPrefix(.exbi)?.identifier == "exbijoule")
    }

    @Test func TestPrefixes() throws {
        let prefixes: [(MeasureUnit.Prefix, Int, Int)] = [
            (.quecto, 10, -30), (.ronto, 10, -27), (.yocto, 10, -24), (.zepto, 10, -21), (.atto, 10, -18), (.femto, 10, -15), (.pico, 10, -12),
            (.nano, 10, -9), (.micro, 10, -6), (.milli, 10, -3), (.centi, 10, -2), (.deci, 10, -1), (.one, 10, 0), (.deka, 10, 1), (.hecto, 10, 2),
            (.kilo, 10, 3), (.mega, 10, 6), (.giga, 10, 9), (.tera, 10, 12), (.peta, 10, 15), (.exa, 10, 18), (.zetta, 10, 21), (.yotta, 10, 24),
            (.ronna, 10, 27), (.quetta, 10, 30), (.kibi, 1024, 1), (.mebi, 1024, 2), (.gibi, 1024, 3), (.tebi, 1024, 4), (.pebi, 1024, 5),
            (.exbi, 1024, 6), (.zebi, 1024, 7), (.yobi, 1024, 8),
        ]
        let ampere = try unit("ampere")
        for (prefix, base, power) in prefixes {
            let prefixed = try #require(ampere.withPrefix(prefix))
            #expect(prefixed.prefix?.power == power && prefixed.prefix?.base == base, "\(base) \(power)")
        }
    }
}

extension MeasureUnitTests {
    /// An identifier that is written another way gives the built-in unit.
    @Test func TestParseToBuiltIn() {
        let cases = [("meter-per-second-per-second", "meter-per-square-second"), ("meter-per-second-second", "meter-per-square-second"),
                     ("centimeter-centimeter", "square-centimeter"), ("square-foot", "square-foot"), ("pow2-inch", "square-inch"),
                     ("pound-force-per-pow2-inch", "pound-force-per-square-inch"), ("yard-pow2-yard", "cubic-yard"), ("square-yard-yard", "cubic-yard")]
        for (identifier, builtIn) in cases { #expect(normal(identifier) == builtIn, "\(identifier)") }
    }

    /// Products with "per-meter" and the identifier of a product read again (ICU4C starts from the empty identifier,
    /// which is no unit in the library, so the first product is "per-meter" itself).
    @Test func Test21060_AddressSanitizerProblem() throws {
        let crux = try unit("per-meter")
        let first = try #require(crux.product(crux))
        var second = try unit(first.identifier)
        second = try #require(second.product(crux))
        #expect(first.identifier == "per-square-meter" && second.identifier == "per-cubic-meter")
    }
}

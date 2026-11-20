// Numbers with a unit of measure (the product Units). The values are those of ICU4C 80.

import Foundation
import Testing
@testable import ICU4S
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
@testable import Units
import DataKit
import TestSupport

@Suite struct UnitFormatTests {
    func text(_ unit: String, _ width: NumberOptions.CurrencyWidth, _ number: Double, _ locale: String = "en") -> String {
        var options = NumberOptions()
        options.currencyWidth = width
        return full.unitFormat.formatter(unitIdentifier: unit, options, inLocaleIdentifier: locale).format(number)
    }

    @Test func theThreeWidths() {
        #expect(text("meter", .fullName, 5) == "5 meters" && text("meter", .fullName, 1) == "1 meter" && text("meter", .short, 5) == "5 m" && text("meter", .narrow, 5) == "5m")
        #expect(text("kilometer-per-hour", .short, 120, "de") == "120 km/h" && text("kilometer-per-hour", .fullName, 120, "de") == "120 Kilometer pro Stunde")
        // The plural forms of Russian; the digits of Arabic.
        #expect(text("hour", .fullName, 1, "ru") == "1 час" && text("hour", .fullName, 3, "ru") == "3 часа" && text("hour", .fullName, 5, "ru") == "5 часов")
        #expect(text("hour", .fullName, 1.5, "ru") == "1,5 часа" && text("kilogram", .short, 12.5, "ar-EG") == "١٢٫٥ كغم")
        // The sign is a part of the number.
        #expect(text("celsius", .short, -3, "de") == "-3 °C" && text("fahrenheit", .narrow, 68) == "68°")
    }

    @Test func aUnitWithItsCategory() {
        #expect(text("length-meter", .short, 5) == "5 m" && text("duration-year", .fullName, 2) == "2 years")
        // The category must be the one of the unit.
        var options = NumberOptions()
        options.unit = .measure("mass-meter")
        let formatter = full.unitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: "en")
        #expect(formatter.missing == ["the unit mass-meter"] && formatter.format(5) == "5")
    }

    @Test func aUnitDividedByAUnit() throws {
        // CLDR has "meter-per-second" as one unit.
        let options = try #require(NumberOptions(skeleton: "measure-unit/length-meter per-measure-unit/duration-second unit-width-full-name"))
        #expect(full.unitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: "en").format(3) == "3 meters per second")
    }

    @Test func percentIsAUnitWithItsNameAndInCompactNotation() throws {
        func format(_ skeleton: String, _ number: Double) throws -> String {
            try #require(numberFormatter(skeleton: skeleton, locale: "en")).format(number)
        }
        #expect(try format("percent", 50) == "50%" && format("percent unit-width-full-name", 50) == "50 percent" && format("percent unit-width-full-name", 1) == "1 percent")
        #expect(try format("compact-short percent", 12345) == "12K%" && format("compact-long measure-unit/length-meter unit-width-full-name", 65000) == "65 thousand meters")
    }

    @Test func theNameOfAUnit() {
        let units = full.unitFormat
        #expect(units.displayName(ofUnitIdentifier: "meter", width: .fullName, inLocaleIdentifier: "en") == "meters")
        #expect(units.displayName(ofUnitIdentifier: "meter", inLocaleIdentifier: "en") == "m" && units.displayName(ofUnitIdentifier: "hour", width: .fullName, inLocaleIdentifier: "de") == "Stunden")
        #expect(units.displayName(ofUnitIdentifier: "no-such-unit", inLocaleIdentifier: "en") == nil)
    }

    @Test func compoundUnits() {
        // Made from the patterns of the simple units, the prefixes, the powers, and "per" and "times".
        #expect(text("square-kilometer-per-hour", .fullName, 5) == "5 square kilometers per hour" && text("square-kilometer-per-hour", .short, 5) == "5 km²/h")
        #expect(text("kilometer-second", .fullName, 1) == "1 kilometer-second" && text("joule-furlong", .short, 2.4) == "2.4 J⋅fur" && text("per-second", .short, 2.4, "de-CH") == "2.4/s")
        // The parts in the order of CLDR; an old name of a unit.
        #expect(text("second-meter", .fullName, 3) == "3 meter-seconds" && text("metric-ton", .fullName, 3) == "3 metric tons")
        // No unit: the formatter says so.
        let formatter = full.unitFormat.formatter(unitIdentifier: "pow4-meter", inLocaleIdentifier: "en")
        #expect(formatter.missing == ["the unit pow4-meter"])
    }

    @Test func unitIdentifiers() throws {
        let data = UnitData(table: TableReader(table: full.unitFormat.units, locales: full.unitFormat.locales, kind: 10, name: "units"), locale: "en")
        func normal(_ identifier: String) -> String? { MeasureUnitImpl(identifier, data: data)?.serialized() }
        #expect(normal("meter") == "meter" && normal("kilometer-per-hour") == "kilometer-per-hour" && normal("second-meter") == "meter-second")
        #expect(normal("square-meter-per-square-meter") == "square-meter-per-square-meter" && normal("meter-meter") == "square-meter" && normal("per-second") == "per-second")
        #expect(normal("liter-per-100-kilometer") == "liter-per-100-kilometer" && normal("part-per-1000000") == "part-per-1e6" && normal("metric-ton") == "tonne")
        #expect(normal("foot-and-inch") == "foot-and-inch" && normal("kilogram") == "kilogram" && normal("pow4-meter") == "pow4-meter")
        // No identifiers.
        for text in ["", "meters", "kilo", "meter-per", "square-kilo", "kilo-meter", "foot-and-inch-per-second", "meter-per-100-per-200", "length-meter", "100-meter"] {
            #expect(normal(text) == nil, "\(text)")
        }
        let unit = try #require(MeasureUnitImpl("kilowatt-hour-per-100-kilometer", data: data))
        #expect(unit.singles.map(\.prefixedName) == ["kilowatt", "hour", "kilometer"] && unit.constantDenominator == 100 && unit.singles.map(\.dimensionality) == [1, 1, -1])
    }

    /// ICU4C 80: 40 compound units, old names and texts that are no units, in 3 widths with 14 numbers, in 6 locales.
    @Test func compoundUnitsAgainstICU4C() {
        var formatters: [String: NumberOptionsFormatter] = [:]
        var same = 0, different: [String] = []
        let widths: [String: NumberOptions.CurrencyWidth] = ["long": .fullName, "short": .short, "narrow": .narrow]
        for line in golden("compound-units-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let parts = fields[1].split(separator: "|").map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if formatters[key] == nil {
                var options = NumberOptions()
                options.currencyWidth = widths[parts[1]]!
                formatters[key] = full.unitFormat.formatter(unitIdentifier: parts[0], options, inLocaleIdentifier: fields[0])
            }
            let text = formatters[key]!.missing.isEmpty ? formatters[key]!.format(decimal: fields[2]) ?? "ERROR" : "ERROR"
            if text == fields[3] { same += 1 } else if different.count < 5 { different.append("\(line): \(text)") }
        }
        #expect(different == [] && same == 10_080)
    }

    @Test func mixedUnits() {
        let units = full.convertedUnitFormat
        // The number is of the largest part.
        #expect(units.formatter(unitIdentifier: "foot-and-inch", inLocaleIdentifier: "en").format(5.25) == "5 ft, 3 in")
        var long = NumberOptions()
        long.currencyWidth = .fullName
        #expect(units.formatter(unitIdentifier: "foot-and-inch", long, inLocaleIdentifier: "en").format(1.5) == "1 foot, 6 inches")
        #expect(units.formatter(unitIdentifier: "hour-and-minute-and-second", long, inLocaleIdentifier: "de").format(2.75) == "2 Stunden, 45 Minuten und 0 Sekunden")
        // Only the first number has the sign.
        #expect(units.formatter(unitIdentifier: "foot-and-inch", inLocaleIdentifier: "en").format(-3.5) == "-3 ft, 6 in")
        // The formatter of plain units has no conversion: it says so.
        #expect(full.unitFormat.formatter(unitIdentifier: "foot-and-inch", inLocaleIdentifier: "en").missing == ["the unit foot-and-inch"])
    }

    @Test func theUnitOfARegionForAUsage() {
        let units = full.convertedUnitFormat
        func road(_ meters: Double, _ locale: String) -> String { units.formatter(unitIdentifier: "meter", usage: "road", inLocaleIdentifier: locale).format(meters) }
        #expect(road(300, "en") == "1,000 ft" && road(300, "en-GB") == "350 yd" && road(300, "de") == "300 m" && road(98765.4321, "en") == "61 mi")
        // The height of a person: feet and inches in the United States, centimeters in Germany.
        func height(_ meters: Double, _ locale: String) -> String { units.formatter(unitIdentifier: "meter", usage: "person-height", inLocaleIdentifier: locale).format(meters) }
        #expect(height(1.5, "en") == "4 ft, 11 in" && height(1.5, "de") == "150 cm")
        // A usage that CLDR does not have is the usage "default".
        #expect(units.formatter(unitIdentifier: "meter", usage: "nonsense", inLocaleIdentifier: "de").format(1234.5) == "1,2 km")
        // A unit with no preferences for its quantity: the formatter says so.
        #expect(!units.formatter(unitIdentifier: "no-such-unit", usage: "road", inLocaleIdentifier: "en").missing.isEmpty)
    }

    /// ICU4C 80: 38 skeletons with a mixed unit or a usage, 13 numbers, 10 locales with different regions.
    @Test func mixedUnitsAndUsageAgainstICU4C() throws {
        var formatters: [String: NumberOptionsFormatter?] = [:]
        var same = 0, different: [String] = []
        for line in golden("unit-skeletons-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if formatters[key] == nil { formatters[key] = .some(numberFormatter(skeleton: fields[1], locale: fields[0])) }
            let text = formatters[key]!.flatMap { $0.format(decimal: fields[2]) } ?? "ERROR"
            if text == fields[3] { same += 1 } else if different.count < 5 { different.append("\(line): \(text)") }
        }
        #expect(different == [] && same == 4_940)
    }

    /// The number of a unit in a key is the same in the library and in the tool.
    @Test func theNumberOfAUnit() {
        for name in ["meter", "kilometer-per-hour", "liter-per-100-kilometer"] { #expect(UnitData.number(name) == Registry.unitNumber(name)) }
    }

    /// ICU4C 80: each 4th unit of CLDR in 3 widths with 14 numbers, and the names of the units, in 5 locales.
    @Test func againstICU4C() {
        var formatters: [String: NumberOptionsFormatter] = [:]
        var same = 0, different: [String] = []
        let widths: [String: NumberOptions.CurrencyWidth] = ["long": .fullName, "short": .short, "narrow": .narrow]
        for line in golden("units-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let parts = fields[1].split(separator: "|").map(String.init)
            let text: String
            if fields[2] == "name" {
                text = full.unitFormat.displayName(ofUnitIdentifier: parts[0], width: widths[parts[1]]!, inLocaleIdentifier: fields[0]) ?? "ERROR"
            } else {
                let key = fields[0] + "\t" + fields[1]
                if formatters[key] == nil {
                    var options = NumberOptions()
                    options.currencyWidth = widths[parts[1]]!
                    formatters[key] = full.unitFormat.formatter(unitIdentifier: parts[0], options, inLocaleIdentifier: fields[0])
                }
                text = formatters[key]!.format(decimal: fields[2]) ?? "ERROR"
            }
            if text == fields[3] { same += 1 } else if different.count < 5 { different.append("\(line): \(text)") }
        }
        #expect(different == [] && same == 13_500)
    }
}

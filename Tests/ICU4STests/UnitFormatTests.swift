// Numbers with a unit of measure (the product ICU4SUnits). The values are those of ICU4C 80.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
@testable import ICU4SUnits
import ICU4SDataKit
import ICU4STestSupport

@Suite struct UnitFormatTests {
    func text(_ unit: String, _ width: ICUNumberOptions.CurrencyWidth, _ number: Double, _ locale: String = "en") -> String {
        var options = ICUNumberOptions()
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
        var options = ICUNumberOptions()
        options.unit = .measure("mass-meter")
        let formatter = full.unitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: "en")
        #expect(formatter.missing == ["the unit mass-meter"] && formatter.format(5) == "5")
    }

    @Test func aUnitDividedByAUnit() throws {
        // CLDR has "meter-per-second" as one unit.
        let options = try #require(ICUNumberOptions(skeleton: "measure-unit/length-meter per-measure-unit/duration-second unit-width-full-name"))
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

    /// The number of a unit in a key is the same in the library and in the tool.
    @Test func theNumberOfAUnit() {
        for name in ["meter", "kilometer-per-hour", "liter-per-100-kilometer"] { #expect(UnitData.number(name) == Registry.unitNumber(name)) }
    }

    /// ICU4C 80: each 4th unit of CLDR in 3 widths with 14 numbers, and the names of the units, in 5 locales.
    @Test func againstICU4C() {
        var formatters: [String: ICUNumberFormatter] = [:]
        var same = 0, different: [String] = []
        let widths: [String: ICUNumberOptions.CurrencyWidth] = ["long": .fullName, "short": .short, "narrow": .narrow]
        for line in golden("units-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let parts = fields[1].split(separator: "|").map(String.init)
            let text: String
            if fields[2] == "name" {
                text = full.unitFormat.displayName(ofUnitIdentifier: parts[0], width: widths[parts[1]]!, inLocaleIdentifier: fields[0]) ?? "ERROR"
            } else {
                let key = fields[0] + "\t" + fields[1]
                if formatters[key] == nil {
                    var options = ICUNumberOptions()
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

// ICU4X's unit tests (components/experimental/tests/units/units_test.rs, ICU4X at d39c574): units that cannot be
// converted into each other, and identifiers that are no unit. Its test_cldr_unit_tests is CLDR's unitsTest.txt, which
// UnitsTests runs. One change to ICU4X: "meter-per-second-per-second" is a unit, as in ICU4C 80
// (MeasureUnit::forIdentifier reads it; checked 2026-11-25); ICU4X refuses it.

import Testing
import Units
@testable import MeasureUnits
import TestSupport

@Suite struct ICU4XUnitsTests {
    @Test func nonConvertible() {
        let pairs: [(String, String)] = [("meter", "second"), ("kilogram", "liter"), ("celsius", "meter"), ("ampere", "candela"), ("radian", "steradian"), ("byte", "meter"), ("kilogram", "radian"), ("kelvin", "candela"), ("second", "radian"), ("second", "steradian"), ("second", "byte"), ("second", "kilogram"), ("second", "kelvin"), ("second", "ampere"), ("second", "candela"), ("meter", "radian"), ("meter", "steradian"), ("meter", "byte"), ("meter", "kilogram"), ("meter", "kelvin"), ("meter", "ampere"), ("meter", "candela"), ("kilogram", "radian"), ("kilogram", "steradian"), ("kilogram", "byte"), ("kilogram", "kelvin"), ("kilogram", "ampere"), ("kilogram", "candela"), ("kelvin", "radian"), ("kelvin", "steradian"), ("kelvin", "byte"), ("kelvin", "ampere"), ("kelvin", "candela"), ("ampere", "radian"), ("ampere", "steradian"), ("ampere", "byte"), ("ampere", "kelvin"), ("ampere", "candela"), ("candela", "radian"), ("candela", "steradian"), ("candela", "byte"), ("candela", "kelvin"), ("candela", "ampere"), ("radian", "second"), ("radian", "meter"), ("radian", "kilogram"), ("radian", "kelvin"), ("radian", "ampere"), ("radian", "candela"), ("steradian", "second"), ("steradian", "meter"), ("steradian", "kilogram"), ("steradian", "kelvin"), ("steradian", "ampere"), ("steradian", "candela"), ("byte", "second"), ("byte", "meter"), ("byte", "kilogram"), ("byte", "kelvin"), ("byte", "ampere"), ("byte", "candela"), ("square-meter-per-second", "second"), ("square-meter-per-second", "kilogram"), ("square-meter-per-second", "kelvin"), ("square-meter-per-second", "ampere"), ("square-meter-per-second", "candela"), ("square-meter-per-second", "radian"), ("square-meter-per-second", "steradian"), ("square-meter-per-second", "byte"), ("second", "square-meter-per-second"), ("kilogram", "square-meter-per-second"), ("kelvin", "square-meter-per-second"), ("ampere", "square-meter-per-second"), ("candela", "square-meter-per-second"), ("radian", "square-meter-per-second"), ("steradian", "square-meter-per-second"), ("byte", "square-meter-per-second"), ("cubic-meter-per-second", "second"), ("cubic-meter-per-second", "kilogram"), ("cubic-meter-per-second", "kelvin"), ("cubic-meter-per-second", "ampere"), ("cubic-meter-per-second", "candela"), ("cubic-meter-per-second", "radian"), ("cubic-meter-per-second", "steradian"), ("cubic-meter-per-second", "byte"), ("second", "cubic-meter-per-second"), ("kilogram", "cubic-meter-per-second"), ("kelvin", "cubic-meter-per-second"), ("ampere", "cubic-meter-per-second"), ("candela", "cubic-meter-per-second"), ("radian", "cubic-meter-per-second"), ("steradian", "cubic-meter-per-second"), ("byte", "cubic-meter-per-second"), ("joule-per-second", "second"), ("joule-per-second", "kilogram"), ("joule-per-second", "kelvin"), ("joule-per-second", "ampere"), ("joule-per-second", "candela"), ("joule-per-second", "radian"), ("joule-per-second", "steradian"), ("joule-per-second", "byte"), ("second", "joule-per-second"), ("kilogram", "joule-per-second"), ("kelvin", "joule-per-second"), ("ampere", "joule-per-second"), ("candela", "joule-per-second"), ("radian", "joule-per-second"), ("steradian", "joule-per-second"), ("byte", "joule-per-second"), ("cubic-meter-per-second", "joule-per-second"), ("joule-per-second", "cubic-meter-per-second"), ("meter-per-second", "newton-meter"), ("newton-meter", "meter-per-square-second"), ("watt-per-square-meter", "pascal-second"), ("pascal-second", "watt-per-square-meter"), ("volt-per-meter", "ohm-meter"), ("ohm-meter", "volt-per-meter"), ("tesla-second", "weber-meter"), ("weber-meter", "tesla-second")]
        #expect(pairs.count == 119)
        for (a, b) in pairs {
            #expect(full.unitConversion.convert(1, from: a, to: b) == nil, "\(a) \(b)")
            #expect(full.unitConversion.convert(1, from: b, to: a) == nil, "\(b) \(a)")
        }
    }

    @Test func unparsable() {
        let identifiers: [String] = [
            "garbage-unit-dafdsafdsafdsaf",
            "meter-per-second-",
            "meter-per-second-per-second",
            "-meter-per-second-per-second",
            "kilo-squared-meter",
            "metersecond",
            "metersecond-per-second",
            "metersecond-per-second-per-second",
            "-metersecond-per-second-per-second",
            "kilo-squared-meter-second",
            "squarefoot",
            "p4meter",
            "nonexistent-unit",
            "mega--kilogram",
            "giga--meter",
            "invalid-unit-format",
            "unit-without-measurement",
            "meter123",
            "123meter",
            "meter^second",
            "meter/second",
            "meter*second",
            "meter+second",
            "meter@second",
            "meter!second",
            "meter?second",
            "meter.second",
            "meter:second",
            "meter;second",
            "meter[second",
            "meter]second",
            "meter{second",
            "meter}second",
            "meter<second",
            "meter>second",
            "meter,second",
            "meter%second",
            "meter$second",
            "meter#second",
            "meter&second",
            "meter=second",
            "meter_second",
            "meter|second",
            "meter~second",
            "meter`second",
            "meter'second",
            "meter\"second",
            "meter\\second",
            "meter\nsecond",
            "meter\tsecond",
            "meter\rsecond",
            "meter second",
        ]
        #expect(identifiers.count == 52)
        for identifier in identifiers {
            let parses = identifier == "meter-per-second-per-second"
            #expect((full.unitFormat.unit(identifier: identifier) != nil) == parses, "\(identifier.debugDescription)")
        }
    }
}

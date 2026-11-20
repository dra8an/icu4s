// numbertest_skeletons.cpp of ICU4C: which number skeletons are valid.
// Tests/Golden/numbertest-skeletons.tsv has the lists of validTokens and invalidTokens, taken from the C++ file.

import Foundation
import Testing
@testable import ICU4S
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import Units
import TestSupport

@Suite struct NumberSkeletonTests {
    static func cases(_ test: String) -> [String] {
        golden("numbertest-skeletons.tsv").compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            return fields[0] == test ? String(fields[1]) : nil
        }
    }

    /// A skeleton that is valid in ICU4C is taken by the library.
    @Test func validTokens() {
        var taken = 0, notTaken: [String] = []
        for skeleton in NumberSkeletonTests.cases("validTokens") {
            if NumberOptions(skeleton: skeleton) != nil { taken += 1 } else { notTaken.append(skeleton) }
        }
        #expect(taken == 101 && notTaken.isEmpty, "\(taken) taken, not: \(notTaken)")
    }

    @Test func invalidTokens() {
        let cases = NumberSkeletonTests.cases("invalidTokens")
        #expect(cases.count == 60)
        for skeleton in cases { #expect(NumberOptions(skeleton: skeleton) == nil, "\(skeleton)") }
    }

    @Test func unknownTokens() {
        for skeleton in ["maesure-unit", "numbering-system/dummy", "français", "measure-unit/français-français", "numbering-system/français", "currency-USD"] {
            #expect(NumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
        // The library knows a unit only from its data: the skeleton is read, and the formatter says that it has no such unit.
        #expect(numberFormatter(skeleton: "measure-unit/foo-bar", locale: "en") == nil)
        let options = NumberOptions(skeleton: "measure-unit/foo-bar")
        #expect(options.map { full.unitFormat.formatter(unitIdentifier: nil, $0, inLocaleIdentifier: "en").missing } == ["the unit foo-bar"])
    }

    @Test func unexpectedTokens() {
        for skeleton in [".00/w/w", "group-thousands/foo", "precision-integer//@## group-off", "precision-integer//@##  group-off", "precision-integer/ group-off", "precision-integer// group-off"] {
            #expect(NumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
    }

    @Test func duplicateValues() {
        for skeleton in ["precision-integer precision-integer", "precision-integer .00+", "precision-integer precision-unlimited", "precision-integer @@@",
                         "scientific engineering", "engineering compact-long", "sign-auto sign-always"] {
            #expect(NumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
    }

    /// A stem that needs an option, with none or with one that is not for it. (ICU4C also checks where the error is.)
    @Test func stemsRequiringOption() {
        for stem in ["precision-increment", "measure-unit", "per-measure-unit", "currency", "integer-width", "numbering-system", "scale"] {
            for suffix in ["", "/@##", " scientific", "/@## scientific"] {
                #expect(NumberOptions(skeleton: stem + suffix) == nil, "\(stem + suffix)")
            }
        }
    }

    @Test func flexibleSeparators() throws {
        for (skeleton, expected) in [("precision-integer group-off", "5142"), ("precision-integer  group-off", "5142"),
                                     ("precision-integer/@## group-off", "5140"), ("precision-integer/@##  group-off", "5140")] {
            #expect(try #require(numberFormatter(skeleton: skeleton, locale: "en")).format(5142.3) == expected, "\(skeleton)")
        }
    }

    /// "*" and "+" say the same. (ICU4C checks that "+" becomes "*" in the normal form of a skeleton; the library
    /// has no such form, so the settings of both are compared.)
    @Test func wildcardCharacters() throws {
        for (star, plus) in [(".00*", ".00+"), ("@@*", "@@+"), ("scientific/*ee", "scientific/+ee"), ("integer-width/*00", "integer-width/+00")] {
            let one = try #require(NumberOptions(skeleton: star)), other = try #require(NumberOptions(skeleton: plus))
            #expect(one.precision == other.precision && one.notation == other.notation && one.minIntegerDigits == other.minIntegerDigits)
        }
    }

    /// Each pair of 43 units, one divided by the other, in Arabic: the formatter has patterns for it.
    /// (ICU4C leaves the units of volume out, for a known problem there. The library does them too.)
    @Test func perUnitInArabic() throws {
        let units = ["area-acre", "digital-bit", "digital-byte", "temperature-celsius", "length-centimeter", "duration-day", "angle-degree",
                     "temperature-fahrenheit", "volume-fluid-ounce", "length-foot", "volume-gallon", "digital-gigabit", "digital-gigabyte", "mass-gram",
                     "area-hectare", "duration-hour", "length-inch", "digital-kilobit", "digital-kilobyte", "mass-kilogram", "length-kilometer",
                     "volume-liter", "digital-megabit", "digital-megabyte", "length-meter", "length-mile", "length-mile-scandinavian",
                     "volume-milliliter", "length-millimeter", "duration-millisecond", "duration-minute", "duration-month", "mass-ounce",
                     "concentr-percent", "digital-petabyte", "mass-pound", "duration-second", "mass-stone", "digital-terabit", "digital-terabyte",
                     "duration-week", "length-yard", "duration-year"]
        var made = 0
        for unit in units {
            for per in units {
                let formatter = try #require(numberFormatter(skeleton: "measure-unit/\(unit) per-measure-unit/\(per)", locale: "ar"), "\(unit) per \(per)")
                if !formatter.format(5142.3).isEmpty { made += 1 }
            }
        }
        #expect(made == 43 * 43)
    }

    /// An old name of a unit is the unit.
    @Test func unitAliases() throws {
        for (skeleton, expected) in [("measure-unit/concentr-part-per-1e6", "3.14 ppm"), ("measure-unit/concentr-part-per-million", "3.14 ppm"),
                                     ("measure-unit/concentr-permillion", "3.14 ppm"), ("measure-unit/concentr-milligram-ofglucose-per-deciliter", "3.14 mg/dL"),
                                     ("measure-unit/concentr-milligram-per-deciliter", "3.14 mg/dL"), ("measure-unit/mass-tonne", "3.14 t"),
                                     ("measure-unit/mass-metric-ton", "3.14 t")] {
            #expect(try #require(numberFormatter(skeleton: skeleton, locale: "en-US"), "\(skeleton)").format(3.14) == expected, "\(skeleton)")
        }
    }

    /// A skeleton of a million characters does not crash.
    @Test func longSkeletonCrash() {
        #expect(NumberOptions(skeleton: String(repeating: "x", count: 1_000_000)) == nil)
    }
}

// numbertest_skeletons.cpp of ICU4C: which number skeletons are valid.
// Tests/Golden/numbertest-skeletons.tsv has the lists of validTokens and invalidTokens, taken from the C++ file.

import Foundation
import Testing
@testable import ICU4S
@testable import ICU4SNumbers
import ICU4SUnits
import ICU4STestSupport

@Suite struct ICU4CNumberSkeletonTests {
    static func cases(_ test: String) -> [String] {
        golden("numbertest-skeletons.tsv").compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            return fields[0] == test ? String(fields[1]) : nil
        }
    }

    /// A skeleton that is valid in ICU4C is taken by the library.
    @Test func validTokens() {
        var taken = 0, notTaken: [String] = []
        for skeleton in ICU4CNumberSkeletonTests.cases("validTokens") {
            if ICUNumberOptions(skeleton: skeleton) != nil { taken += 1 } else { notTaken.append(skeleton) }
        }
        #expect(taken == 101 && notTaken.isEmpty, "\(taken) taken, not: \(notTaken)")
    }

    @Test func invalidTokens() {
        let cases = ICU4CNumberSkeletonTests.cases("invalidTokens")
        #expect(cases.count == 60)
        for skeleton in cases { #expect(ICUNumberOptions(skeleton: skeleton) == nil, "\(skeleton)") }
    }

    @Test func unknownTokens() {
        for skeleton in ["maesure-unit", "numbering-system/dummy", "français", "measure-unit/français-français", "numbering-system/français", "currency-USD"] {
            #expect(ICUNumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
        // The library knows a unit only from its data: the skeleton is read, and the formatter says that it has no such unit.
        #expect(numberFormatter(skeleton: "measure-unit/foo-bar", locale: "en") == nil)
        let options = ICUNumberOptions(skeleton: "measure-unit/foo-bar")
        #expect(options.map { full.unitFormat.formatter(unitIdentifier: nil, $0, inLocaleIdentifier: "en").missing } == ["the unit foo-bar"])
    }

    @Test func unexpectedTokens() {
        for skeleton in [".00/w/w", "group-thousands/foo", "precision-integer//@## group-off", "precision-integer//@##  group-off", "precision-integer/ group-off", "precision-integer// group-off"] {
            #expect(ICUNumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
    }

    @Test func duplicateValues() {
        for skeleton in ["precision-integer precision-integer", "precision-integer .00+", "precision-integer precision-unlimited", "precision-integer @@@",
                         "scientific engineering", "engineering compact-long", "sign-auto sign-always"] {
            #expect(ICUNumberOptions(skeleton: skeleton) == nil, "\(skeleton)")
        }
    }

    /// A stem that needs an option, with none or with one that is not for it. (ICU4C also checks where the error is.)
    @Test func stemsRequiringOption() {
        for stem in ["precision-increment", "measure-unit", "per-measure-unit", "currency", "integer-width", "numbering-system", "scale"] {
            for suffix in ["", "/@##", " scientific", "/@## scientific"] {
                #expect(ICUNumberOptions(skeleton: stem + suffix) == nil, "\(stem + suffix)")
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
            let one = try #require(ICUNumberOptions(skeleton: star)), other = try #require(ICUNumberOptions(skeleton: plus))
            #expect(one.precision == other.precision && one.notation == other.notation && one.minIntegerDigits == other.minIntegerDigits)
        }
    }

    /// A skeleton of a million characters does not crash.
    @Test func longSkeletonCrash() {
        #expect(ICUNumberOptions(skeleton: String(repeating: "x", count: 1_000_000)) == nil)
    }
}

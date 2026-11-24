// ICU4C 80's UnicodeSet tests of usettest.cpp that the audit listed as missing (overnight D9): TestPropertySet (its DATA
// table, Tests/Golden/usettest-property-set.json from Verification/usettest_cases.py, which lists what is left out, and
// its ≠ queries), TestMinimalRep, TestScriptSet, TestPosixClasses (but [:blank:], which ICU4C builds another way).

import Foundation
import Testing
import UnicodeSets
import TestSupport

struct UnicodeSetPropertyTests {
    private func set(_ pattern: String) -> UnicodeSet { try! UnicodeSet(pattern: pattern, properties: full.propertySource) }

    struct Case: Sendable, CustomStringConvertible {
        let pattern: String, inside: String, outside: String
        var description: String { pattern }
    }

    static let cases: [Case] = {
        let data = try! Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/usettest-property-set.json"))
        return (try! JSONSerialization.jsonObject(with: data) as! [[String: String]]).map {
            Case(pattern: $0["pattern"]!, inside: $0["in"]!, outside: $0["out"]!)
        }
    }()

    /// expectContainment: every code point of `inside` is in the set, none of `outside`.
    @Test(arguments: cases) func propertySet(_ one: Case) {
        let s = set(one.pattern)
        for c in one.inside.unicodeScalars { #expect(s.contains(c), "\(one.pattern) U+\(String(c.value, radix: 16))") }
        for c in one.outside.unicodeScalars { #expect(!s.contains(c), "\(one.pattern) not U+\(String(c.value, radix: 16))") }
    }

    @Test func notEqualQueries() {
        #expect(set("[:Noncharacter_Code_Point≠No:]") == set("[:Noncharacter_Code_Point:]"))
        #expect(set(#"\p{Noncharacter_Code_Point≠No}"#) == set(#"\p{Noncharacter_Code_Point}"#))
        #expect(set(#"\p{dt≠can}"#) == set(#"\P{dt=can}"#))
        #expect(set("[:dt≠can:]") == set("[:^dt=can:]"))
    }

    /// expectPairs: the union's ranges are the minimal ones.
    @Test func minimalRep() {
        for (a, b, want) in [("[h-km-q]", "[i-o]", "h"..."q"), ("[a-m]", "[e-o]", "a"..."o"), ("[e-o]", "[a-m]", "a"..."o"),
                             ("[a-eg-mo-w]", "[d-q]", "a"..."w")] as [(String, String, ClosedRange<Character>)] {
            let union = set(a).union(set(b))
            let range = want.lowerBound.unicodeScalars.first!.value...want.upperBound.unicodeScalars.first!.value
            #expect(union.ranges == [range], "\(a) \(b)")
        }
    }

    @Test func scriptSet() {
        let latin = set("[:Latin:]"), greek = set("[:Greek:]"), common = set("[[:Common:][:Inherited:]]")
        #expect(latin.contains("a") && latin.contains("A") && !latin.contains("\u{391}") && !latin.contains("\u{3B1}"))
        #expect(greek.contains("\u{391}") && greek.contains("\u{3B1}") && !greek.contains("a") && !greek.contains("A"))
        #expect(common.contains("\u{3099}") && common.contains("\u{1D169}") && common.contains("\u{0}") && !common.contains("a"))
    }

    @Test func posixClasses() {
        let pairs = [("[:alpha:]", #"\p{Alphabetic}"#), ("[:lower:]", #"\p{lowercase}"#), ("[:upper:]", #"\p{Uppercase}"#),
                     ("[:punct:]", #"\p{gc=Punctuation}"#), ("[:digit:]", #"\p{gc=DecimalNumber}"#),
                     ("[:xdigit:]", #"[\p{DecimalNumber}\p{HexDigit}]"#), ("[:alnum:]", #"[\p{Alphabetic}\p{DecimalNumber}]"#),
                     ("[:space:]", #"\p{Whitespace}"#), ("[:cntrl:]", #"\p{Control}"#),
                     ("[:graph:]", #"[^\p{Whitespace}\p{Control}\p{Surrogate}\p{Unassigned}]"#),
                     ("[:print:]", #"[[:graph:][:blank:]-[\p{Control}]]"#)]
        for (a, b) in pairs { #expect(set(a) == set(b), "\(a) \(b)") }
    }
}

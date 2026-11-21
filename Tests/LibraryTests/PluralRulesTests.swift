// The plural rules: the category of a number in a locale.

import Foundation
import Testing
@testable import Core
@testable import Plurals
import TestSupport

@Suite struct PluralRulesTests {
    @Test func someCategories() {
        let english = full.pluralRules.rules(inLocaleIdentifier: "en")
        #expect(english.categories == [.one, .other])
        #expect(english.category(for: 1) == .one && english.category(for: 0) == .other && english.category(for: 2) == .other && english.category(for: -1) == .one)
        // "1.0 days": a number with a zero after the decimal point is not "one" in English. A Double has no such zero.
        #expect(english.category(forDecimal: "1.0") == .other && english.category(for: 1.0) == .one && english.category(for: 1.5) == .other)
        #expect(english.category(forDecimal: "abc") == nil)
        let ordinal = full.pluralRules.rules(.ordinal, inLocaleIdentifier: "en-GB")
        #expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111].map { ordinal.category(for: $0) }
                == [.one, .two, .few, .other, .other, .other, .other, .one, .two, .few, .one, .other])
        let arabic = full.pluralRules.rules(inLocaleIdentifier: "ar-EG")
        #expect(arabic.categories == [.zero, .one, .two, .few, .many, .other])
        #expect([0, 1, 2, 3, 10, 11, 99, 100, 102, 103].map { arabic.category(for: $0) } == [.zero, .one, .two, .few, .few, .many, .many, .other, .other, .few])
        let russian = full.pluralRules.rules(inLocaleIdentifier: "ru")
        #expect([1, 2, 5, 11, 21, 22, 25, 111].map { russian.category(for: $0) } == [.one, .few, .many, .many, .one, .few, .many, .many])
        #expect(russian.category(forDecimal: "1.5") == .other)
        // French: 0 and 1 are "one"; a whole million is "many".
        let french = full.pluralRules.rules(inLocaleIdentifier: "fr")
        #expect(french.category(for: 0) == .one && french.category(for: 1.5) == .one && french.category(for: 2) == .other && french.category(for: 1_000_000) == .many)
        // A language with one form, and a locale that the data does not have.
        #expect(full.pluralRules.rules(inLocaleIdentifier: "ja").categories == [.other] && full.pluralRules.rules(inLocaleIdentifier: "zh-Hant-TW").category(for: 1) == .other)
        #expect(full.pluralRules.rules(inLocaleIdentifier: "xx").category(for: 1) == .other && !full.pluralRules.rules(inLocaleIdentifier: "xx").isComplete)
    }

    @Test func theOperandsOfANumber() throws {
        let value = try #require(PluralOperands(decimal: "-1234.5600"))
        #expect(value.n == 1234.56 && value.i == 1234 && value.v == 4 && value.w == 2 && value.f == 5600 && value.t == 56 && value.e == 0)
        let double = PluralOperands(0.25)
        #expect(double.n == 0.25 && double.i == 0 && double.v == 2 && double.f == 25)
        let zero = try #require(PluralOperands(decimal: "0.00"))
        #expect(zero.n == 0 && zero.v == 2 && zero.w == 0 && zero.f == 0)
        #expect(PluralOperands(1e21).i == 0 || PluralOperands(1e21).n == 1e21)
    }

    @Test func rulesInTheirText() {
        let rules = CompiledPluralRules("one:n % 10 = 1 and n % 100 != 11;few:n % 10 = 2..4 and n % 100 != 12..14 or n within 0.2..0.8;many:n is 7 or n not in 0..100")
        #expect(rules.categories == [.one, .few, .many, .other])
        #expect([1, 11, 21, 3, 13, 23, 7, 150, 50].map { rules.category(PluralOperands($0)) } == [.one, .other, .one, .few, .other, .few, .many, .many, .other])
        // "in" is for whole numbers only: 0.9 is "not in 0..100".
        #expect(rules.category(PluralOperands(0.5)) == .few && rules.category(PluralOperands(0.9)) == .many)
        // A rule that the reader cannot read never applies.
        #expect(CompiledPluralRules("one:n = 1;few:n ~ 2").categories == [.one, .other])
    }

    /// ICU4C 80: 255 numbers, cardinal and ordinal, in the sample locales.
    @Test func againstICU4C() {
        var rules: [String: PluralRuleSet] = [:]
        var same = 0, different = 0
        for line in golden("plurals-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if rules[key] == nil { rules[key] = full.pluralRules.rules(fields[1] == "cardinal" ? .cardinal : .ordinal, inLocaleIdentifier: fields[0]) }
            if rules[key]!.category(forDecimal: fields[2])?.rawValue == fields[3] { same += 1 } else { different += 1 }
        }
        #expect(same > 10_000 && different == 0)
    }
}

// Spelled-out numbers (overnight T23, decision 220).

import Testing
@testable import SpelledOutNumbers
@testable import SpelledOutDecimalNumbers
@testable import RuleNumbers
import Numbers
import TestSupport
#if canImport(Darwin)
import Darwin
#endif

private func spell(_ style: SpelledOutNumberFormatter.Style, _ locale: String, gender: SpelledOutNumberFormatter.Gender? = nil,
                   case grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase? = nil) -> SpelledOutNumberFormatter? {
    full.spelledOutNumberData.formatter(style, gender: gender, grammaticalCase: grammaticalCase, capitalization: .none, inLocaleIdentifier: locale)
}

@Suite struct SpelledOutNumberTests {
    @Test func basics() throws {
        let en = try #require(spell(.cardinal, "en"))
        #expect(en.format(1234) == "one thousand two hundred thirty-four")
        #expect(en.format(-5) == "minus five")
        #expect(en.format(1.5) == "one point five")
        #expect(try #require(spell(.ordinal, "en")).format(21) == "twenty-first")
        #expect(try #require(spell(.ordinal, "en")).format(20) == "twentieth")
        #expect(try #require(spell(.ordinal, "en")).format(100) == "one hundredth")
        #expect(try #require(spell(.year, "en")).format(1999) == "nineteen ninety-nine")
        #expect(try #require(spell(.digitsOrdinal, "en")).format(123) == "123rd")
        #expect(try #require(spell(.cardinal, "de")).format(21) == "ein\u{AD}und\u{AD}zwanzig")    // soft hyphens, as ICU4C
        #expect(try #require(spell(.cardinal, "ru")).format(2000) == "две тысячи")
        #expect(try #require(spell(.cardinal, "ru")).format(5000) == "пять тысяч")
        #expect(try #require(spell(.cardinal, "pl")).format(22000) == "dwadzieścia dwa tysiące")
        #expect(try #require(spell(.cardinal, "fr")).format(71) == "soixante-et-onze")
        #expect(try #require(spell(.cardinal, "es", gender: .feminine)).format(1) == "una")
    }

    @Test func capitalization() throws {
        let fr = try #require(full.spelledOutNumberData.formatter(.cardinal, gender: nil, grammaticalCase: nil,
                                                                   capitalization: .beginningOfSentence, inLocaleIdentifier: "fr"))
        #expect(fr.format(71) == "Soixante-et-onze")
    }

    /// RuleBasedNumberFormat::format(const DecimalQuantity&): a whole number within 64 bits by the rules, one that rounds
    /// into 64 bits as a Double, a larger one in the locale's decimal format.
    @Test func decimalNumbers() throws {
        let en = try #require(spell(.cardinal, "en"))
        #expect(en.format(DecimalNumber("1234")!) == "one thousand two hundred thirty-four")
        #expect(en.format(DecimalNumber("1.5")!) == "one point five")
        #expect(en.format(DecimalNumber("-9223372036854775807")!) == en.format(-9_223_372_036_854_775_807))
        #expect(en.format(DecimalNumber("123456789012345678901234567890")!) == "123,456,789,012,345,678,901,234,567,890")
        let de = try #require(spell(.cardinal, "de"))
        #expect(de.format(DecimalNumber("123456789012345678901234567890")!) == "123.456.789.012.345.678.901.234.567.890")
    }

    @Test func callerRules() throws {
        let rules = "%spellout:-x: minus >>;0: zero;1: one;2: two;3: three;10: ten[ and >>];100: << hundred[ >>];"
        let formatter = try full.spelledOutNumberData.formatter(rules: rules, set: nil, capitalization: .none, inLocaleIdentifier: "en")
        #expect(formatter.format(213) == "two hundred ten and three")
        #expect(formatter.format(-2) == "minus two")
        // A rule that cannot be read: the error names it.
        #expect(throws: SpelledOutNumberFormatter.RuleError.self) {
            try full.spelledOutNumberData.formatter(rules: "%a: 0: <%nowhere<;", set: nil, capitalization: .none, inLocaleIdentifier: "en")
        }
        do {
            _ = try full.spelledOutNumberData.formatter(rules: "%a: 0: zero; 10: <%nowhere<;", set: nil, capitalization: .none, inLocaleIdentifier: "en")
        } catch {
            #expect(error.rule == "%a: 10: <%nowhere<")
        }
        #expect(throws: SpelledOutNumberFormatter.RuleError.self) {
            try full.spelledOutNumberData.formatter(rules: "%a: 0: zero;", set: "%b", capitalization: .none, inLocaleIdentifier: "en")
        }
        // A rule that calls its own set twice would apply 2^64 rules within the depth limit: the budget stops it.
        let doubling = try full.spelledOutNumberData.formatter(rules: "%a: 0: x; 1: << <<;", set: nil, capitalization: .none, inLocaleIdentifier: "en")
        let clock = ContinuousClock()
        let start = clock.now
        _ = doubling.format(1)
        #expect(clock.now - start < .seconds(2))
    }

    /// Seeded random rule texts made of the syntax's pieces: the reader and the formatter must not crash or hang.
    @Test func malformedRules() throws {
        let pieces = ["%a:", "%%b:", "%a", "-x:", "x.x:", "0.x:", "x.0:", "Inf:", "NaN:", "0:", "1:", "10:", "100/10:",
                      "1/0:", "0/0:", "x,x:", "<<", ">>", ">>>", "==", "=%a=", "=%%b=", "<%a<", ">%%b>", "<%a<<", "<#,##0<",
                      "=#,##0.#=", "=0.0=", "[", "]", "|", ";", " ", "one", "$(cardinal,one{x}other{y})$", "$(", ")$",
                      "$(ordinal,", "{", "}", "'", "9223372036854775807:", "-1:", "99999999999999999999:"]
        var seed: UInt64 = 20261206
        func next(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % UInt64(n))
        }
        var read = 0
        for _ in 0..<3000 {
            let text = (0..<(2 + next(14))).map { _ in pieces[next(pieces.count)] }.joined()
            if Environment.fuzzTrace { print("FUZZ", text) }
            guard let rules = RuleNumbers.spellout(text) else { continue }
            read += 1
            for set in rules.setNames.indices {
                for number in [0, 1, -1, 13, 100, 12345] { _ = rules.text(Int64(number), set: set) }
                for number in [0.5, -2.25, Double.infinity, Double.nan, 1e30] { _ = rules.text(number, set: set) }
            }
        }
        #expect(read > 100)
    }
}

private enum Environment {
    static let fuzzTrace = getenv("ICU4S_FUZZ_TRACE") != nil
}

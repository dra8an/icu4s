// Spelled-out numbers (overnight T23, decision 220).

import Testing
@testable import SpelledOutNumbers
import TestSupport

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
}

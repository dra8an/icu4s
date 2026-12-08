// ICU4C's tests of spelled-out numbers (itrbnf.cpp, overnight T23, decision 220): the tests that format with the
// locales' spell-out and ordinal rules, their data as in ICU4C (Scripts: an extractor of the arrays), and the tests of
// the engine's rule syntax with their own rules. Parsing (doTest's round trip, doLenientParseTest) is not ported:
// RuleBasedNumberFormat parsing is not in icu4s (decision 220).

import Testing
@testable import RuleNumbers
@testable import SpelledOutNumbers
@testable import Plurals
@testable import SpelledOutDecimalNumbers
import Numbers
import TestSupport

/// Each case: the locale, the rule set ("" for ICU4C's default set), whether the
/// rules are URBNF_ORDINAL's, the number as in ICU4C's test ("1,000", "234.567"), the text.
private func check(_ cases: [(String, String, Bool, String, String)], sourceLocation: SourceLocation = #_sourceLocation) {
    for (locale, set, ordinal, number, expected) in cases {
        guard let rules = full.spelledOutNumberData.rules(ordinalDigits: ordinal, locale: locale) else {
            Issue.record("no rules for \(locale)", sourceLocation: sourceLocation)
            continue
        }
        let index = set.isEmpty ? rules.defaultSet : rules.setIndex(named: set)!
        let plain = number.filter { $0 != "," }
        let text = Int64(plain).map { rules.text($0, set: index) } ?? rules.text(Double(plain)!, set: index)
        #expect(text.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(locale) \(set) \(number): \(text)",
                sourceLocation: sourceLocation)
    }
}

/// A formatter of rules written in the test, with the plural rules of a locale.
private func rules(_ text: String, _ locale: String, decimal: String = ".") -> RuleNumbers {
    let cardinal = full.pluralRules.rules(.cardinal, inLocaleIdentifier: locale)
    let ordinal = full.pluralRules.rules(.ordinal, inLocaleIdentifier: locale)
    return RuleNumbers.spellout(text, symbols: RuleNumbers.Symbols(decimal: decimal), pluralKeyword: { isOrdinal, value in
        (isOrdinal ? ordinal : cardinal).category(for: value).rawValue
    })!
}

@Suite struct RuleBasedNumberFormatTests {
    /// itrbnf.cpp TestEnglishSpellout
    @Test func TestEnglishSpellout() {
        check([
            ("en-US", "", false, "1", "one"),
            ("en-US", "", false, "2", "two"),
            ("en-US", "", false, "15", "fifteen"),
            ("en-US", "", false, "20", "twenty"),
            ("en-US", "", false, "23", "twenty-three"),
            ("en-US", "", false, "73", "seventy-three"),
            ("en-US", "", false, "88", "eighty-eight"),
            ("en-US", "", false, "100", "one hundred"),
            ("en-US", "", false, "106", "one hundred six"),
            ("en-US", "", false, "127", "one hundred twenty-seven"),
            ("en-US", "", false, "200", "two hundred"),
            ("en-US", "", false, "579", "five hundred seventy-nine"),
            ("en-US", "", false, "1,000", "one thousand"),
            ("en-US", "", false, "2,000", "two thousand"),
            ("en-US", "", false, "3,004", "three thousand four"),
            ("en-US", "", false, "4,567", "four thousand five hundred sixty-seven"),
            ("en-US", "", false, "15,943", "fifteen thousand nine hundred forty-three"),
            ("en-US", "", false, "2,345,678", "two million three hundred forty-five thousand six hundred seventy-eight"),
            ("en-US", "", false, "-36", "minus thirty-six"),
            ("en-US", "", false, "234.567", "two hundred thirty-four point five six seven"),
        ])
    }

    /// itrbnf.cpp TestOrdinalAbbreviations
    @Test func TestOrdinalAbbreviations() {
        check([
            ("en-US", "", true, "1", "1st"),
            ("en-US", "", true, "2", "2nd"),
            ("en-US", "", true, "3", "3rd"),
            ("en-US", "", true, "4", "4th"),
            ("en-US", "", true, "7", "7th"),
            ("en-US", "", true, "10", "10th"),
            ("en-US", "", true, "11", "11th"),
            ("en-US", "", true, "13", "13th"),
            ("en-US", "", true, "20", "20th"),
            ("en-US", "", true, "21", "21st"),
            ("en-US", "", true, "22", "22nd"),
            ("en-US", "", true, "23", "23rd"),
            ("en-US", "", true, "24", "24th"),
            ("en-US", "", true, "33", "33rd"),
            ("en-US", "", true, "102", "102nd"),
            ("en-US", "", true, "312", "312th"),
            ("en-US", "", true, "12,345", "12,345th"),
        ])
    }

    /// itrbnf.cpp TestSpanishSpellout
    @Test func TestSpanishSpellout() {
        check([
            ("es-ES", "", false, "1", "uno"),
            ("es-ES", "", false, "6", "seis"),
            ("es-ES", "", false, "16", "diecis\u{00E9}is"),
            ("es-ES", "", false, "20", "veinte"),
            ("es-ES", "", false, "24", "veinticuatro"),
            ("es-ES", "", false, "26", "veintis\u{00E9}is"),
            ("es-ES", "", false, "73", "setenta y tres"),
            ("es-ES", "", false, "88", "ochenta y ocho"),
            ("es-ES", "", false, "100", "cien"),
            ("es-ES", "", false, "106", "ciento seis"),
            ("es-ES", "", false, "127", "ciento veintisiete"),
            ("es-ES", "", false, "200", "doscientos"),
            ("es-ES", "", false, "579", "quinientos setenta y nueve"),
            ("es-ES", "", false, "1,000", "mil"),
            ("es-ES", "", false, "2,000", "dos mil"),
            ("es-ES", "", false, "3,004", "tres mil cuatro"),
            ("es-ES", "", false, "4,567", "cuatro mil quinientos sesenta y siete"),
            ("es-ES", "", false, "15,943", "quince mil novecientos cuarenta y tres"),
            ("es-ES", "", false, "2,345,678", "dos millones trescientos cuarenta y cinco mil seiscientos setenta y ocho"),
            ("es-ES", "", false, "-36", "menos treinta y seis"),
            ("es-ES", "", false, "234.567", "doscientos treinta y cuatro coma cinco seis siete"),
        ])
    }

    /// itrbnf.cpp TestFrenchSpellout
    @Test func TestFrenchSpellout() {
        check([
            ("fr-FR", "", false, "1", "un"),
            ("fr-FR", "", false, "15", "quinze"),
            ("fr-FR", "", false, "20", "vingt"),
            ("fr-FR", "", false, "21", "vingt-et-un"),
            ("fr-FR", "", false, "23", "vingt-trois"),
            ("fr-FR", "", false, "62", "soixante-deux"),
            ("fr-FR", "", false, "70", "soixante-dix"),
            ("fr-FR", "", false, "71", "soixante-et-onze"),
            ("fr-FR", "", false, "73", "soixante-treize"),
            ("fr-FR", "", false, "80", "quatre-vingts"),
            ("fr-FR", "", false, "88", "quatre-vingt-huit"),
            ("fr-FR", "", false, "100", "cent"),
            ("fr-FR", "", false, "106", "cent six"),
            ("fr-FR", "", false, "127", "cent vingt-sept"),
            ("fr-FR", "", false, "200", "deux cents"),
            ("fr-FR", "", false, "579", "cinq cent soixante-dix-neuf"),
            ("fr-FR", "", false, "1,000", "mille"),
            ("fr-FR", "", false, "1,123", "mille cent vingt-trois"),
            ("fr-FR", "", false, "1,594", "mille cinq cent quatre-vingt-quatorze"),
            ("fr-FR", "", false, "2,000", "deux mille"),
            ("fr-FR", "", false, "3,004", "trois mille quatre"),
            ("fr-FR", "", false, "4,567", "quatre mille cinq cent soixante-sept"),
            ("fr-FR", "", false, "15,943", "quinze mille neuf cent quarante-trois"),
            ("fr-FR", "", false, "2,345,678", "deux millions trois cent quarante-cinq mille six cent soixante-dix-huit"),
            ("fr-FR", "", false, "-36", "moins trente-six"),
            ("fr-FR", "", false, "234.567", "deux cent trente-quatre virgule cinq six sept"),
        ])
    }

    /// itrbnf.cpp TestSwissFrenchSpellout
    @Test func TestSwissFrenchSpellout() {
        check([
            ("fr-CH", "", false, "1", "un"),
            ("fr-CH", "", false, "15", "quinze"),
            ("fr-CH", "", false, "20", "vingt"),
            ("fr-CH", "", false, "21", "vingt-et-un"),
            ("fr-CH", "", false, "23", "vingt-trois"),
            ("fr-CH", "", false, "62", "soixante-deux"),
            ("fr-CH", "", false, "70", "septante"),
            ("fr-CH", "", false, "71", "septante-et-un"),
            ("fr-CH", "", false, "73", "septante-trois"),
            ("fr-CH", "", false, "80", "huitante"),
            ("fr-CH", "", false, "88", "huitante-huit"),
            ("fr-CH", "", false, "100", "cent"),
            ("fr-CH", "", false, "106", "cent six"),
            ("fr-CH", "", false, "127", "cent vingt-sept"),
            ("fr-CH", "", false, "200", "deux cents"),
            ("fr-CH", "", false, "579", "cinq cent septante-neuf"),
            ("fr-CH", "", false, "1,000", "mille"),
            ("fr-CH", "", false, "1,123", "mille cent vingt-trois"),
            ("fr-CH", "", false, "1,594", "mille cinq cent nonante-quatre"),
            ("fr-CH", "", false, "2,000", "deux mille"),
            ("fr-CH", "", false, "3,004", "trois mille quatre"),
            ("fr-CH", "", false, "4,567", "quatre mille cinq cent soixante-sept"),
            ("fr-CH", "", false, "15,943", "quinze mille neuf cent quarante-trois"),
            ("fr-CH", "", false, "2,345,678", "deux millions trois cent quarante-cinq mille six cent septante-huit"),
            ("fr-CH", "", false, "-36", "moins trente-six"),
            ("fr-CH", "", false, "234.567", "deux cent trente-quatre virgule cinq six sept"),
        ])
    }

    /// itrbnf.cpp TestBelgianFrenchSpellout
    @Test func TestBelgianFrenchSpellout() {
        check([
            ("fr-BE", "", false, "1", "un"),
            ("fr-BE", "", false, "15", "quinze"),
            ("fr-BE", "", false, "20", "vingt"),
            ("fr-BE", "", false, "21", "vingt-et-un"),
            ("fr-BE", "", false, "23", "vingt-trois"),
            ("fr-BE", "", false, "62", "soixante-deux"),
            ("fr-BE", "", false, "70", "septante"),
            ("fr-BE", "", false, "71", "septante-et-un"),
            ("fr-BE", "", false, "73", "septante-trois"),
            ("fr-BE", "", false, "80", "quatre-vingts"),
            ("fr-BE", "", false, "88", "quatre-vingt-huit"),
            ("fr-BE", "", false, "90", "nonante"),
            ("fr-BE", "", false, "91", "nonante-et-un"),
            ("fr-BE", "", false, "95", "nonante-cinq"),
            ("fr-BE", "", false, "100", "cent"),
            ("fr-BE", "", false, "106", "cent six"),
            ("fr-BE", "", false, "127", "cent vingt-sept"),
            ("fr-BE", "", false, "200", "deux cents"),
            ("fr-BE", "", false, "579", "cinq cent septante-neuf"),
            ("fr-BE", "", false, "1,000", "mille"),
            ("fr-BE", "", false, "1,123", "mille cent vingt-trois"),
            ("fr-BE", "", false, "1,594", "mille cinq cent nonante-quatre"),
            ("fr-BE", "", false, "2,000", "deux mille"),
            ("fr-BE", "", false, "3,004", "trois mille quatre"),
            ("fr-BE", "", false, "4,567", "quatre mille cinq cent soixante-sept"),
            ("fr-BE", "", false, "15,943", "quinze mille neuf cent quarante-trois"),
            ("fr-BE", "", false, "2,345,678", "deux millions trois cent quarante-cinq mille six cent septante-huit"),
            ("fr-BE", "", false, "-36", "moins trente-six"),
            ("fr-BE", "", false, "234.567", "deux cent trente-quatre virgule cinq six sept"),
        ])
    }

    /// itrbnf.cpp TestItalianSpellout
    @Test func TestItalianSpellout() {
        check([
            ("it", "", false, "1", "uno"),
            ("it", "", false, "15", "quindici"),
            ("it", "", false, "20", "venti"),
            ("it", "", false, "23", "venti\u{00AD}tr\u{00E9}"),
            ("it", "", false, "73", "settanta\u{00AD}tr\u{00E9}"),
            ("it", "", false, "88", "ottant\u{00AD}otto"),
            ("it", "", false, "100", "cento"),
            ("it", "", false, "101", "cento\u{00AD}uno"),
            ("it", "", false, "103", "cento\u{00AD}tr\u{00E9}"),
            ("it", "", false, "106", "cento\u{00AD}sei"),
            ("it", "", false, "108", "cent\u{00AD}otto"),
            ("it", "", false, "127", "cento\u{00AD}venti\u{00AD}sette"),
            ("it", "", false, "181", "cent\u{00AD}ottant\u{00AD}uno"),
            ("it", "", false, "200", "due\u{00AD}cento"),
            ("it", "", false, "579", "cinque\u{00AD}cento\u{00AD}settanta\u{00AD}nove"),
            ("it", "", false, "1,000", "mille"),
            ("it", "", false, "2,000", "due\u{00AD}mila"),
            ("it", "", false, "3,004", "tre\u{00AD}mila\u{00AD}quattro"),
            ("it", "", false, "4,567", "quattro\u{00AD}mila\u{00AD}cinque\u{00AD}cento\u{00AD}sessanta\u{00AD}sette"),
            ("it", "", false, "15,943", "quindici\u{00AD}mila\u{00AD}nove\u{00AD}cento\u{00AD}quaranta\u{00AD}tr\u{00E9}"),
            ("it", "", false, "-36", "meno trenta\u{00AD}sei"),
            ("it", "", false, "234.567", "due\u{00AD}cento\u{00AD}trenta\u{00AD}quattro virgola cinque sei sette"),
        ])
    }

    /// itrbnf.cpp TestPortugueseSpellout
    @Test func TestPortugueseSpellout() {
        check([
            ("pt-BR", "", false, "1", "um"),
            ("pt-BR", "", false, "15", "quinze"),
            ("pt-BR", "", false, "20", "vinte"),
            ("pt-BR", "", false, "23", "vinte e tr\u{00EA}s"),
            ("pt-BR", "", false, "73", "setenta e tr\u{00EA}s"),
            ("pt-BR", "", false, "88", "oitenta e oito"),
            ("pt-BR", "", false, "100", "cem"),
            ("pt-BR", "", false, "106", "cento e seis"),
            ("pt-BR", "", false, "108", "cento e oito"),
            ("pt-BR", "", false, "127", "cento e vinte e sete"),
            ("pt-BR", "", false, "181", "cento e oitenta e um"),
            ("pt-BR", "", false, "200", "duzentos"),
            ("pt-BR", "", false, "579", "quinhentos e setenta e nove"),
            ("pt-BR", "", false, "1,000", "mil"),
            ("pt-BR", "", false, "2,000", "dois mil"),
            ("pt-BR", "", false, "3,004", "tr\u{00EA}s mil e quatro"),
            ("pt-BR", "", false, "4,567", "quatro mil quinhentos e sessenta e sete"),
            ("pt-BR", "", false, "15,943", "quinze mil novecentos e quarenta e tr\u{00EA}s"),
            ("pt-BR", "", false, "-36", "menos trinta e seis"),
            ("pt-BR", "", false, "234.567", "duzentos e trinta e quatro v\u{00ED}rgula cinco seis sete"),
        ])
    }

    /// itrbnf.cpp TestGermanSpellout
    @Test func TestGermanSpellout() {
        check([
            ("de-DE", "", false, "1", "eins"),
            ("de-DE", "", false, "15", "f\u{00FC}nfzehn"),
            ("de-DE", "", false, "20", "zwanzig"),
            ("de-DE", "", false, "23", "drei\u{00AD}und\u{00AD}zwanzig"),
            ("de-DE", "", false, "73", "drei\u{00AD}und\u{00AD}siebzig"),
            ("de-DE", "", false, "88", "acht\u{00AD}und\u{00AD}achtzig"),
            ("de-DE", "", false, "100", "ein\u{00AD}hundert"),
            ("de-DE", "", false, "106", "ein\u{00AD}hundert\u{00AD}sechs"),
            ("de-DE", "", false, "127", "ein\u{00AD}hundert\u{00AD}sieben\u{00AD}und\u{00AD}zwanzig"),
            ("de-DE", "", false, "200", "zwei\u{00AD}hundert"),
            ("de-DE", "", false, "579", "f\u{00FC}nf\u{00AD}hundert\u{00AD}neun\u{00AD}und\u{00AD}siebzig"),
            ("de-DE", "", false, "1,000", "ein\u{00AD}tausend"),
            ("de-DE", "", false, "1,101", "ein\u{00AD}tausend\u{00AD}ein\u{00AD}hundert\u{00AD}eins"),
            ("de-DE", "", false, "2,000", "zwei\u{00AD}tausend"),
            ("de-DE", "", false, "3,004", "drei\u{00AD}tausend\u{00AD}vier"),
            ("de-DE", "", false, "4,567", "vier\u{00AD}tausend\u{00AD}f\u{00FC}nf\u{00AD}hundert\u{00AD}sieben\u{00AD}und\u{00AD}sechzig"),
            ("de-DE", "", false, "15,943", "f\u{00FC}nfzehn\u{00AD}tausend\u{00AD}neun\u{00AD}hundert\u{00AD}drei\u{00AD}und\u{00AD}vierzig"),
            ("de-DE", "", false, "2,345,678", "zwei Millionen drei\u{00AD}hundert\u{00AD}f\u{00FC}nf\u{00AD}und\u{00AD}vierzig\u{00AD}tausend\u{00AD}sechs\u{00AD}hundert\u{00AD}acht\u{00AD}und\u{00AD}siebzig"),
            ("de-DE", "%spellout-numbering-year", false, "101", "ein\u{00AD}hundert\u{00AD}eins"),
            ("de-DE", "%spellout-numbering-year", false, "900", "neun\u{00AD}hundert"),
            ("de-DE", "%spellout-numbering-year", false, "1,001", "ein\u{00AD}tausend\u{00AD}eins"),
            ("de-DE", "%spellout-numbering-year", false, "1,100", "elf\u{00AD}hundert"),
            ("de-DE", "%spellout-numbering-year", false, "1,101", "elf\u{00AD}hundert\u{00AD}eins"),
            ("de-DE", "%spellout-numbering-year", false, "1,234", "zw\u{00F6}lf\u{00AD}hundert\u{00AD}vier\u{00AD}und\u{00AD}drei\u{00DF}ig"),
            ("de-DE", "%spellout-numbering-year", false, "2,001", "zwei\u{00AD}tausend\u{00AD}eins"),
            ("de-DE", "%spellout-numbering-year", false, "10,001", "zehn\u{00AD}tausend\u{00AD}eins"),
            ("de-DE", "%spellout-numbering-year", false, "-100", "minus ein\u{00AD}hundert"),
            ("de-DE", "%spellout-numbering-year", false, "12.34", "12,3"),
        ])
    }

    /// itrbnf.cpp TestThaiSpellout
    @Test func TestThaiSpellout() {
        check([
            ("th", "", false, "0", "\u{0E28}\u{0E39}\u{0E19}\u{0E22}\u{0E4C}"),
            ("th", "", false, "1", "\u{0E2B}\u{0E19}\u{0E36}\u{0E48}\u{0E07}"),
            ("th", "", false, "10", "\u{0E2A}\u{0E34}\u{0E1A}"),
            ("th", "", false, "11", "\u{0E2A}\u{0E34}\u{0E1A}\u{200B}\u{0E40}\u{0E2D}\u{0E47}\u{0E14}"),
            ("th", "", false, "21", "\u{0E22}\u{0E35}\u{0E48}\u{200B}\u{0E2A}\u{0E34}\u{0E1A}\u{200B}\u{0E40}\u{0E2D}\u{0E47}\u{0E14}"),
            ("th", "", false, "101", "\u{0E2B}\u{0E19}\u{0E36}\u{0E48}\u{0E07}\u{200B}\u{0E23}\u{0E49}\u{0E2D}\u{0E22}\u{200B}\u{0E2B}\u{0E19}\u{0E36}\u{0E48}\u{0E07}"),
            ("th", "", false, "1.234", "\u{0E2B}\u{0E19}\u{0E36}\u{0E48}\u{0E07}\u{200B}\u{0E08}\u{0E38}\u{0E14}\u{200B}\u{0E2A}\u{0E2D}\u{0E07}\u{0E2A}\u{0E32}\u{0E21}\u{0E2A}\u{0E35}\u{0E48}"),
        ])
    }

    /// itrbnf.cpp TestNorwegianSpellout
    @Test func TestNorwegianSpellout() {
        check([
            ("no", "", false, "1", "\u{00E9}n"),
            ("no", "", false, "2", "to"),
            ("no", "", false, "3", "tre"),
            ("no", "", false, "4", "fire"),
            ("no", "", false, "101", "hundre og \u{00E9}n"),
            ("no", "", false, "123", "hundre og tjue\u{00AD}tre"),
            ("no", "", false, "1,001", "tusen og \u{00E9}n"),
            ("no", "", false, "1,100", "tusen hundre"),
            ("no", "", false, "6.789", "seks komma sju \u{00E5}tte ni"),
            ("no", "", false, "-5.678", "minus fem komma seks sju \u{00E5}tte"),
            ("nb", "", false, "1", "\u{00E9}n"),
            ("nb", "", false, "2", "to"),
            ("nb", "", false, "3", "tre"),
            ("nb", "", false, "4", "fire"),
            ("nb", "", false, "101", "hundre og \u{00E9}n"),
            ("nb", "", false, "123", "hundre og tjue\u{00AD}tre"),
            ("nb", "", false, "1,001", "tusen og \u{00E9}n"),
            ("nb", "", false, "1,100", "tusen hundre"),
            ("nb", "", false, "6.789", "seks komma sju \u{00E5}tte ni"),
            ("nb", "", false, "-5.678", "minus fem komma seks sju \u{00E5}tte"),
        ])
    }

    /// itrbnf.cpp TestSwedishSpellout
    @Test func TestSwedishSpellout() {
        check([
            ("sv", "", false, "101", "ett\u{00AD}hundra\u{00AD}ett"),
            ("sv", "", false, "123", "ett\u{00AD}hundra\u{00AD}tjugo\u{00AD}tre"),
            ("sv", "", false, "1,001", "et\u{00AD}tusen ett"),
            ("sv", "", false, "1,100", "et\u{00AD}tusen ett\u{00AD}hundra"),
            ("sv", "", false, "1,101", "et\u{00AD}tusen ett\u{00AD}hundra\u{00AD}ett"),
            ("sv", "", false, "1,234", "et\u{00AD}tusen tv\u{00E5}\u{00AD}hundra\u{00AD}trettio\u{00AD}fyra"),
            ("sv", "", false, "10,001", "tio\u{00AD}tusen ett"),
            ("sv", "", false, "11,000", "elva\u{00AD}tusen"),
            ("sv", "", false, "12,000", "tolv\u{00AD}tusen"),
            ("sv", "", false, "20,000", "tjugo\u{00AD}tusen"),
            ("sv", "", false, "21,000", "tjugo\u{00AD}et\u{00AD}tusen"),
            ("sv", "", false, "21,001", "tjugo\u{00AD}et\u{00AD}tusen ett"),
            ("sv", "", false, "200,000", "tv\u{00E5}\u{00AD}hundra\u{00AD}tusen"),
            ("sv", "", false, "201,000", "tv\u{00E5}\u{00AD}hundra\u{00AD}et\u{00AD}tusen"),
            ("sv", "", false, "200,200", "tv\u{00E5}\u{00AD}hundra\u{00AD}tusen tv\u{00E5}\u{00AD}hundra"),
            ("sv", "", false, "2,002,000", "tv\u{00E5} miljoner tv\u{00E5}\u{00AD}tusen"),
            ("sv", "", false, "12,345,678", "tolv miljoner tre\u{00AD}hundra\u{00AD}fyrtio\u{00AD}fem\u{00AD}tusen sex\u{00AD}hundra\u{00AD}sjuttio\u{00AD}\u{00E5}tta"),
            ("sv", "", false, "123,456.789", "ett\u{00AD}hundra\u{00AD}tjugo\u{00AD}tre\u{00AD}tusen fyra\u{00AD}hundra\u{00AD}femtio\u{00AD}sex komma sju \u{00E5}tta nio"),
            ("sv", "", false, "-12,345.678", "minus tolv\u{00AD}tusen tre\u{00AD}hundra\u{00AD}fyrtio\u{00AD}fem komma sex sju \u{00E5}tta"),
            ("sv", "%spellout-cardinal-neuter", false, "101", "ett\u{00AD}hundra\u{00AD}ett"),
            ("sv", "%spellout-cardinal-neuter", false, "1,001", "et\u{00AD}tusen ett"),
            ("sv", "%spellout-cardinal-neuter", false, "1,101", "et\u{00AD}tusen ett\u{00AD}hundra\u{00AD}ett"),
            ("sv", "%spellout-cardinal-neuter", false, "10,001", "tio\u{00AD}tusen ett"),
            ("sv", "%spellout-cardinal-neuter", false, "21,001", "tjugo\u{00AD}et\u{00AD}tusen ett"),
            ("sv", "%spellout-numbering-year", false, "101", "ett\u{00AD}hundra\u{00AD}ett"),
            ("sv", "%spellout-numbering-year", false, "900", "nio\u{00AD}hundra"),
            ("sv", "%spellout-numbering-year", false, "1,001", "et\u{00AD}tusen ett"),
            ("sv", "%spellout-numbering-year", false, "1,100", "elva\u{00AD}hundra"),
            ("sv", "%spellout-numbering-year", false, "1,101", "elva\u{00AD}hundra\u{00AD}ett"),
            ("sv", "%spellout-numbering-year", false, "1,234", "tolv\u{00AD}hundra\u{00AD}trettio\u{00AD}fyra"),
            ("sv", "%spellout-numbering-year", false, "2,001", "tjugo\u{00AD}hundra\u{00AD}ett"),
            ("sv", "%spellout-numbering-year", false, "10,001", "tio\u{00AD}tusen ett"),
        ])
    }

    /// itrbnf.cpp TestSmallValues
    @Test func TestSmallValues() {
        check([
            ("en-US", "", false, "0.001", "zero point zero zero one"),
            ("en-US", "", false, "0.0001", "zero point zero zero zero one"),
            ("en-US", "", false, "0.00001", "zero point zero zero zero zero one"),
            ("en-US", "", false, "0.000001", "zero point zero zero zero zero zero one"),
            ("en-US", "", false, "0.0000001", "zero point zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.00000001", "zero point zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.000000001", "zero point zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.0000000001", "zero point zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.00000000001", "zero point zero zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.000000000001", "zero point zero zero zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.0000000000001", "zero point zero zero zero zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.00000000000001", "zero point zero zero zero zero zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "0.000000000000001", "zero point zero zero zero zero zero zero zero zero zero zero zero zero zero zero one"),
            ("en-US", "", false, "10,000,000.001", "ten million point zero zero one"),
            ("en-US", "", false, "10,000,000.0001", "ten million point zero zero zero one"),
            ("en-US", "", false, "10,000,000.00001", "ten million point zero zero zero zero one"),
            ("en-US", "", false, "10,000,000.000001", "ten million point zero zero zero zero zero one"),
            ("en-US", "", false, "10,000,000.0000001", "ten million point zero zero zero zero zero zero one"),
            ("en-US", "", false, "10,000,000", "ten million"),
            ("en-US", "", false, "1,234,567.7654321", "one million two hundred thirty-four thousand five hundred sixty-seven point seven six five four three two one"),
            ("en-US", "", false, "123,456.654321", "one hundred twenty-three thousand four hundred fifty-six point six five four three two one"),
            ("en-US", "", false, "12,345.54321", "twelve thousand three hundred forty-five point five four three two one"),
            ("en-US", "", false, "1,234.4321", "one thousand two hundred thirty-four point four three two one"),
            ("en-US", "", false, "123.321", "one hundred twenty-three point three two one"),
            ("en-US", "", false, "0.0000000011754944", "zero point zero zero zero zero zero zero zero zero one one seven five four nine four four"),
            ("en-US", "", false, "0.000001175494351", "zero point zero zero zero zero zero one one seven five four nine four three five one"),
        ])
    }

    /// itrbnf.cpp TestTurkishSpellout
    @Test func TestTurkishSpellout() {
        check([
            ("tr", "", false, "2", "iki"),
            ("tr", "", false, "6", "alt\u{0131}"),
        ])
    }

    /// itrbnf.cpp TestPluralRules: plural texts in rules ("$(ordinal,one{st}two{nd}few{rd}other{th})$").
    @Test func TestPluralRules() {
        let en = rules("%digits-ordinal:-x: ->>;0: =#,##0=$(ordinal,one{st}two{nd}few{rd}other{th})$;", "en")
        for (number, text) in [(1, "1st"), (2, "2nd"), (3, "3rd"), (4, "4th"), (11, "11th"), (12, "12th"), (13, "13th"),
                               (14, "14th"), (21, "21st"), (22, "22nd"), (23, "23rd"), (24, "24th")] {
            #expect(en.text(Int64(number), set: 0) == text)
        }
        let ru = rules("%spellout-numbering:-x: minus >>;x.x: << point >>;0: zero;1: one;2: two;3: three;4: four;5: five;6: six;"
            + "7: seven;8: eight;9: nine;10: ten;11: eleven;12: twelve;13: thirteen;14: fourteen;15: fifteen;16: sixteen;"
            + "17: seventeen;18: eighteen;19: nineteen;20: twenty[->>];30: thirty[->>];40: forty[->>];50: fifty[->>];"
            + "60: sixty[->>];70: seventy[->>];80: eighty[->>];90: ninety[->>];100: hundred[ >>];200: << hundred[ >>];"
            + "300: << hundreds[ >>];500: << hundredss[ >>];"
            + "1000: << $(cardinal,one{thousand}few{thousands}other{thousandss})$[ >>];"
            + "1000000: << $(cardinal,one{million}few{millions}other{millionss})$[ >>];", "ru")
        for (number, text) in [(1, "one"), (100, "hundred"), (125, "hundred twenty-five"), (399, "three hundreds ninety-nine"),
                               (1000, "one thousand"), (1001, "one thousand one"), (2000, "two thousands"),
                               (2001, "two thousands one"), (2002, "two thousands two"),
                               (3333, "three thousands three hundreds thirty-three"), (5000, "five thousandss"),
                               (11000, "eleven thousandss"), (21000, "twenty-one thousand"), (22000, "twenty-two thousands"),
                               (25001, "twenty-five thousandss one")] {
            #expect(ru.text(Int64(number), set: 0) == text, "\(number)")
        }
    }

    /// itrbnf.cpp TestInfinityNaN: the rules "Inf:" and "NaN:", and the defaults without them.
    @Test func TestInfinityNaN() {
        let en = rules("%default:-x: minus >>;Inf: infinite;NaN: not a number;0: =#,##0=;", "en")
        #expect(en.text(Int64(1), set: 0) == "1")
        #expect(en.text(Double.infinity, set: 0) == "infinite")
        #expect(en.text(-Double.infinity, set: 0) == "minus infinite")
        #expect(en.text(Double.nan, set: 0) == "not a number")
        let plain = rules("%default:-x: ->>;0: =#,##0=;", "en")
        #expect(plain.text(Int64(1), set: 0) == "1")
        #expect(plain.text(Double.infinity, set: 0) == "\u{221E}")
        #expect(plain.text(-Double.infinity, set: 0) == "-\u{221E}")
        #expect(plain.text(Double.nan, set: 0) == "NaN")
    }

    /// itrbnf.cpp TestVariableDecimalPoint: the rules "x.x" and "x,x", chosen by the decimal separator.
    @Test func TestVariableDecimalPoint() {
        let text = "%spellout-numbering:-x: minus >>;x.x: << point >>;x,x: << comma >>;0.x: xpoint >>;0,x: xcomma >>;0: zero;1: one;2: two;3: three;4: four;5: five;6: six;7: seven;8: eight;9: nine;"
        let point = rules(text, "en")
        for (number, expected) in [(1.1, "one point one"), (1.23, "one point two three"), (0.4, "xpoint four")] {
            #expect(point.text(number, set: 0) == expected)
        }
        let comma = rules(text, "en", decimal: ",")
        for (number, expected) in [(1.1, "one comma one"), (1.23, "one comma two three"), (0.4, "xcomma four")] {
            #expect(comma.text(number, set: 0) == expected)
        }
    }
}

/// The data of ICU4C's tests that build their formatter from rule text (taken out of itrbnf.cpp as they are).
private enum CallerRuleData {
    static let omission = (rules: "%cardinal:\n-x: minus >>;\nx.x: << point >>;\nInf: infinite;\nNaN: not a number;\nzero; one; two; three; four; five; six; seven; eight; nine;\nten; eleven; twelve; thirteen; fourteen; fifteen; sixteen; seventeen; eighteen; nineteen;\n20: twenty[->>];\n30: thirty[->>];\n40: forty[->>];\n50: fifty[->>];\n60: sixty[->>];\n70: seventy[->>];\n80: eighty[->>];\n90: ninety[->>];\n100: << hundred[ >>];\n1000: << thousand[ >>];\n1000000: << million[ >>];\n1000000000: << billion[ >>];\n1000000000000: << trillion[ >>];\n1000000000000000: =#,##0=;\n%ordinal:\n-x: minus >>;\nx.x: =#,##0.#=;\nInf: infinitieth;\nzeroth; first; second; third; fourth; fifth; sixth; seventh; eighth; ninth;\ntenth; eleventh; twelfth;\n13: =%cardinal=th;\n20: twent[y->>|ieth];\n30: thirt[y->>|ieth];\n40: fort[y->>|ieth];\n50: fift[y->>|ieth];\n60: sixt[y->>|ieth];\n70: sevent[y->>|ieth];\n80: eight[y->>|ieth];\n90: ninet[y->>|ieth];\n100: <%cardinal< [$(cardinal,one{hundred}other{hundreds})$ >>|$(cardinal,one{hundredth}other{hundredths})$];\n1000: <%cardinal< [$(cardinal,one{thousand}other{thousands})$ >>|$(cardinal,one{thousandth}other{thousandths})$];\n1000000: <%cardinal< [$(cardinal,one{million}other{millions})$ >>|$(cardinal,one{millionth}other{millionths})$];\n1000000000: <%cardinal< [$(cardinal,one{billion}other{billions})$ >>|$(cardinal,one{billionth}other{billionths})$];\n1000000000000: <%cardinal< [$(cardinal,one{trillion}other{trillions})$ >>|$(cardinal,one{trillionth}other{trillionths})$];\n1000000000000000: =#,##0=$(ordinal,one{st}two{nd}few{rd}other{th})$;", locale: "en", cases: [
        ("20", "twentieth"),
        ("21", "twenty-first"),
        ("29", "twenty-ninth"),
        ("30", "thirtieth"),
        ("31", "thirty-first"),
        ("39", "thirty-ninth"),
        ("100", "one hundredth"),
        ("101", "one hundred first"),
        ("200", "two hundredths"),
        ("201", "two hundreds first"),
        ("300", "three hundredths"),
        ("301", "three hundreds first"),
        ("1000", "one thousandth"),
        ("1001", "one thousand first"),
        ("1100", "one thousand one hundredth"),
        ("1101", "one thousand one hundred first"),
        ("1200", "one thousand two hundredths"),
        ("1201", "one thousand two hundreds first"),
        ("2000", "two thousandths"),
        ("2001", "two thousands first"),
        ("2100", "two thousands one hundredth"),
        ("2101", "two thousands one hundred first"),
        ("8000", "eight thousandths"),
        ("8001", "eight thousands first"),
        ("888000", "eight hundred eighty-eight thousandths"),
        ("888001", "eight hundred eighty-eight thousands first"),
        ("888100", "eight hundred eighty-eight thousands one hundredth"),
        ("999101", "nine hundred ninety-nine thousands one hundred first"),
        ("999200", "nine hundred ninety-nine thousands two hundredths"),
        ("999201", "nine hundred ninety-nine thousands two hundreds first"),
    ])
    static let multiplePlurals = (rules: "%spellout-cardinal-feminine-genitive:0: zero;1: ono;2: two;1000: << $(cardinal,one{thousand}few{thousanF}other{thousanO})$[ >>];%spellout-cardinal-feminine:x.x: [<< $(cardinal,one{singleton}other{plurality})$ ]>%%fractions>;0: zero;1: one;2: two;1000: << $(cardinal,one{thousand}few{thousanF}other{thousanO})$[ >>];%%fractions:10: <%spellout-cardinal-feminine< $(cardinal,one{oneth}other{tenth})$;100: <%spellout-cardinal-feminine< $(cardinal,one{1hundredth}other{hundredth})$;", locale: "ru", cases: [
        ("0", "zero"),
        ("1", "one"),
        ("2", "two"),
        ("0.1", "one oneth"),
        ("0.2", "two tenth"),
        ("1.1", "one singleton one oneth"),
        ("1.2", "one singleton two tenth"),
        ("2.1", "two plurality one oneth"),
        ("2.2", "two plurality two tenth"),
        ("0.01", "one 1hundredth"),
        ("0.02", "two hundredth"),
    ])
    static let fractional = (rules: "%main:\n\u{200E}\u{200E}\u{200E}\u{200E}x.0:\u{200E}<#,##0<[ >%%frac>];\n\u{200E}\u{200E}\u{200E}\u{200E}0.x:\u{200E}>%%frac>;\n%%frac:\n\u{200E}\u{200E}\u{200E}\u{200E}2:\u{200E}1/2;\n\u{200E}\u{200E}\u{200E}\u{200E}3:\u{200E}<0</3;\n\u{200E}\u{200E}\u{200E}\u{200E}4:\u{200E}<0</4;\n\u{200E}\u{200E}\u{200E}\u{200E}5:\u{200E}<0</5;\n\u{200E}\u{200E}\u{200E}\u{200E}6:\u{200E}<0</6;\n\u{200E}\u{200E}\u{200E}\u{200E}7:\u{200E}<0</7;\n\u{200E}\u{200E}\u{200E}\u{200E}8:\u{200E}<0</8;\n\u{200E}\u{200E}\u{200E}\u{200E}9:\u{200E}<0</9;\n\u{200E}\u{200E}\u{200E}10:\u{200E}<0</10;\n", locale: "en", cases: [
        ("0", "0"),
        (".1", "1/10"),
        (".11", "1/9"),
        (".125", "1/8"),
        (".1428", "1/7"),
        (".1667", "1/6"),
        (".2", "1/5"),
        (".25", "1/4"),
        (".333", "1/3"),
        (".5", "1/2"),
        ("1.1", "1 1/10"),
        ("2.11", "2 1/9"),
        ("3.125", "3 1/8"),
        ("4.1428", "4 1/7"),
        ("5.1667", "5 1/6"),
        ("6.2", "6 1/5"),
        ("7.25", "7 1/4"),
        ("8.333", "8 1/3"),
        ("9.5", "9 1/2"),
        (".2222", "2/9"),
        (".4444", "4/9"),
        (".5555", "5/9"),
        ("1.2856", "1 2/7"),
    ])
    static let largeNumbers = (rules: "", locale: "en", cases: [
        ("-9007199254740991", "minus nine quadrillion seven trillion one hundred ninety-nine billion two hundred fifty-four million seven hundred forty thousand nine hundred ninety-one"),
        ("9007199254740991", "nine quadrillion seven trillion one hundred ninety-nine billion two hundred fifty-four million seven hundred forty thousand nine hundred ninety-one"),
        ("-9007199254740992", "minus nine quadrillion seven trillion one hundred ninety-nine billion two hundred fifty-four million seven hundred forty thousand nine hundred ninety-two"),
        ("9007199254740992", "nine quadrillion seven trillion one hundred ninety-nine billion two hundred fifty-four million seven hundred forty thousand nine hundred ninety-two"),
        ("9999999999999998", "nine quadrillion nine hundred ninety-nine trillion nine hundred ninety-nine billion nine hundred ninety-nine million nine hundred ninety-nine thousand nine hundred ninety-eight"),
        ("9999999999999999", "nine quadrillion nine hundred ninety-nine trillion nine hundred ninety-nine billion nine hundred ninety-nine million nine hundred ninety-nine thousand nine hundred ninety-nine"),
        ("999999999999999999", "nine hundred ninety-nine quadrillion nine hundred ninety-nine trillion nine hundred ninety-nine billion nine hundred ninety-nine million nine hundred ninety-nine thousand nine hundred ninety-nine"),
        ("1000000000000000000", "1,000,000,000,000,000,000"),
        ("-9223372036854775809", "-9,223,372,036,854,775,809"),
        ("-9223372036854775808", "-9,223,372,036,854,775,808"),
        ("-9223372036854775807", "minus 9,223,372,036,854,775,807"),
        ("-9223372036854775806", "minus 9,223,372,036,854,775,806"),
        ("9223372036854774111", "9,223,372,036,854,774,111"),
        ("9223372036854774999", "9,223,372,036,854,774,999"),
        ("9223372036854775000", "9,223,372,036,854,775,000"),
        ("9223372036854775806", "9,223,372,036,854,775,806"),
        ("9223372036854775807", "9,223,372,036,854,775,807"),
        ("9223372036854775808", "9,223,372,036,854,775,808"),
    ])
}

/// A formatter of rule text as ICU4C's RuleBasedNumberFormat(rules, locale): the locale's symbols and plural rules,
/// ICU4C's default set.
private func callerRules(_ rules: String, _ locale: String) throws -> SpelledOutNumberFormatter {
    try full.spelledOutNumberData.formatter(rules: rules, set: nil, capitalization: .none, inLocaleIdentifier: locale)
}

/// A number of a test as doTest reads it ("1,000", ".25"): an Int when it is whole, else a Double.
private func written(_ formatter: SpelledOutNumberFormatter, _ number: String) -> String {
    let plain = number.filter { $0 != "," }
    if let whole = Int(plain) { return formatter.format(whole) }
    return formatter.format(Double(plain)!)
}

@Suite struct RuleBasedNumberFormatCallerRuleTests {
    /// itrbnf.cpp testOmissionReplacementWithPluralRules: rules without bases, "[a|b]" with plural texts.
    @Test func testOmissionReplacementWithPluralRules() throws {
        let formatter = try callerRules(CallerRuleData.omission.rules, "en")
        let ordinal = try full.spelledOutNumberData.formatter(rules: CallerRuleData.omission.rules, set: "%ordinal", capitalization: .none, inLocaleIdentifier: "en")
        _ = formatter
        for (number, text) in CallerRuleData.omission.cases {
            #expect(written(ordinal, number) == text, "\(number)")
        }
    }

    /// itrbnf.cpp TestMultiplePluralRules: plural texts in 2 sets and in a fraction set (the format half).
    @Test func TestMultiplePluralRules() throws {
        let rules = CallerRuleData.multiplePlurals.rules
        #expect(written(try callerRules(rules, "ru"), "1000") == "one thousand")
        let genitive = try full.spelledOutNumberData.formatter(rules: rules, set: "%spellout-cardinal-feminine-genitive", capitalization: .none, inLocaleIdentifier: "ru")
        #expect(written(genitive, "1000") == "ono thousand")
        let feminine = try full.spelledOutNumberData.formatter(rules: rules, set: "%spellout-cardinal-feminine", capitalization: .none, inLocaleIdentifier: "ru")
        #expect(written(feminine, "1000") == "one thousand")
        let formatter = try callerRules(rules, "ru")
        for (number, text) in CallerRuleData.multiplePlurals.cases {
            #expect(written(formatter, number) == text, "\(number)")
        }
    }

    /// itrbnf.cpp TestFractionalRuleSet: a fraction rule set ("1/3"), the rules indented with U+200E (pattern white space).
    @Test func TestFractionalRuleSet() throws {
        let formatter = try callerRules(CallerRuleData.fractional.rules, "en")
        for (number, text) in CallerRuleData.fractional.cases {
            #expect(written(formatter, number) == text, "\(number)")
        }
    }

    /// itrbnf.cpp TestMultiplierSubstitution: a multiplier into a decimal pattern of a Double.
    @Test func TestMultiplierSubstitution() throws {
        let formatter = try callerRules("=#,##0=;1,000,000: <##0.###< million;", "en")
        #expect(formatter.format(1_234_000.0) == "1.234 million")
    }

    /// itrbnf.cpp TestLargeNumbers: en's spell-out near and beyond 64 bits (DecimalNumber, as ICU4C's decimal quantity).
    @Test func TestLargeNumbers() throws {
        let formatter = try #require(full.spelledOutNumberData.formatter(.numbering, gender: nil, grammaticalCase: nil, capitalization: .none, inLocaleIdentifier: "en"))
        for (number, text) in CallerRuleData.largeNumbers.cases {
            #expect(formatter.format(DecimalNumber(number)!) == text, "\(number)")
        }
    }

    /// itrbnf.cpp TestHebrewFraction: he's spell-out of 123.45 and 123.0045 (the format half).
    @Test func TestHebrewFraction() throws {
        let formatter = try #require(full.spelledOutNumberData.formatter(.numbering, gender: nil, grammaticalCase: nil, capitalization: .none, inLocaleIdentifier: "he-IL"))
        let text1 = "\u{05DE}\u{05D0}\u{05D4} \u{05E2}\u{05E9}\u{05E8}\u{05D9}\u{05DD} \u{05D5}\u{05E9}\u{05DC}\u{05D5}\u{05E9} \u{05E0}\u{05E7}\u{05D5}\u{05D3}\u{05D4} \u{05D0}\u{05E8}\u{05D1}\u{05E2} \u{05D7}\u{05DE}\u{05E9}"
        let text2 = "\u{05DE}\u{05D0}\u{05D4} \u{05E2}\u{05E9}\u{05E8}\u{05D9}\u{05DD} \u{05D5}\u{05E9}\u{05DC}\u{05D5}\u{05E9} \u{05E0}\u{05E7}\u{05D5}\u{05D3}\u{05D4} \u{05D0}\u{05E4}\u{05E1} \u{05D0}\u{05E4}\u{05E1} \u{05D0}\u{05E8}\u{05D1}\u{05E2} \u{05D7}\u{05DE}\u{05E9}"
        #expect(formatter.format(123.45).unicodeScalars.elementsEqual(text1.unicodeScalars), "\(formatter.format(123.45))")
        #expect(formatter.format(123.0045).unicodeScalars.elementsEqual(text2.unicodeScalars), "\(formatter.format(123.0045))")
    }

    /// itrbnf.cpp's regressions of malformed rules (TestInfiniteRecursion, TestNullDereferenceWRITE23149,
    /// TestNullDereferenceREAD23184, TestUnparseableConflictingSubstitutions, TestDividedByZero,
    /// TestNumeratorSubstitutionOverflow, TestParseRuleDescriptorOverflow23002, TestMemoryLeak22899): each is read or
    /// refused, and formats without a crash or a hang. ICU4C's own status codes are not compared (their parse halves
    /// are not built, decision 220).
    @Test func malformedRuleRegressions() {
        let texts = [">>", "<<", "<<<", ">>>", "%foo: x=%foo=", "%one: x>%two>; %two: y>%one>;", "x00:><>",
                     "x00:>%>>;%:;<0<<", "x00:>%>>;%;<0<<", "<<\u{2727}<<" + String(repeating: "\u{2727}", count: 31),
                     "7060920374060940374/4:[]",
                     "> \u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{0}\u{1}a;x0x:>%a>a;%a:a;>;\u{2}4<;<<<a\u{89};\u{10}a\u{0}\u{300}<<<\u{3}>;\u{0};\u{1F}az>;a;>;\u{2}4<;<<<Ya",
                     "0110110/300113001103000113001103000110i/3013033:", "0,31,01,30,01,0,01,01,30,01,30,31,01,30,01,30,30,00,01,0:"]
        let clock = ContinuousClock()
        for text in texts {
            guard let formatter = try? callerRules(text, "en") else { continue }
            let start = clock.now
            for number in [5, 0, -1, 1234] { _ = formatter.format(number) }
            _ = formatter.format(2.5)
            #expect(clock.now - start < .seconds(2), "\(text)")
        }
        // TestNullDereferenceREAD23184 and TestParseRuleDescriptorOverflow23002: errors in ICU4C, errors here.
        for text in ["x00:>%>>;%:;<0<<", "0110110/300113001103000113001103000110i/3013033:"] {
            #expect(throws: SpelledOutNumberFormatter.RuleError.self, "\(text)") { try callerRules(text, "en") }
        }
    }
}

// ICU4C's LocaleBuilder tests (intltest/localebuildertest.cpp, and the same cases in cintltst/ulocbuildertst.c), ported
// as cases of `Locale`'s validating initializer from parts and of its reading (question 25, decision 215: no builder
// object). What a test sets with a builder is a part of the initializer, or an extension of the identifier read; a
// well-formed input must make a locale, an ill-formed one must throw. Not ported: the steps of a builder object (clear,
// remove, the default locale, setLocale with ICU's form): not applicable by design (decisions 214, 215).
// Where ICU4C differs on purpose: its builder also takes a language of 4 letters ("ICUTC decided also support
// alpha{4}"), which UTS #35 and ICU4X do not; and ICU's form ("_" between variants), not BCP 47 (decision 214).

import Testing
import Locales

struct LocaleBuilderTests {
    /// The cases of ICU4C that differ on purpose: a language of 4 letters, "_" between variants.
    static func notBCP47(_ text: String) -> Bool { text.utf8.contains(UInt8(ascii: "_")) }

    @Test func TestSetLanguageWellFormed() throws {
        // "": ICU4C's builder then has no language ("und"); here the language "und".
        for language in ["", "en", "NE", "eN", "Ne", "aNe", "zzz", "AAA", "ABCD", "abcd", "efgij", "AbCAD", "ZAASD", "efgijk", "AADGFE", "AkDfFz", "asdfads", "ADSFADF", "piSFkDk", "oieradfz", "IADSFJKR", "kkDSFJkR"] {
            if language.isEmpty { #expect(try Locale(language: "und").identifier == "und"); continue }
            if language.utf8.count == 4 { #expect(throws: LocaleParseError.invalidLanguage) { try Locale(language: language) }; continue }
            #expect(try Locale(language: language).language == language.lowercased(), "\(language)")
        }
    }

    @Test func TestSetLanguageIllFormed() {
        for language in ["a", "z", "A", "F", "2", "0", "9", "{", ".", "[", "]", "\\", "e1", "N2", "3N", "4e", "e:", "43", "a9", "aN0", "z1z", "2zz", "3A3", "456", "af)", "e)gij", "Ab3AD", "ZAAS8", "efgi[]", "AA9GFE", "7kD3Fz", "as8fads", "0DSFADF", "'iSFkDk", "oieradf+", "IADSFJK-", "kkDSFJk0", "oieradfab", "IADSFJKDE", "kkDSFJkzf"] {
            #expect(throws: LocaleParseError.self, "\(language)") { try Locale(language: language) }
        }
    }

    @Test func TestSetScriptWellFormed() throws {
        for script in ["", "Latn", "latn", "lATN", "laTN", "arBN", "ARbn", "adsf", "aADF", "BSVS", "LATn"] where !script.isEmpty {
            let expected = script.prefix(1).uppercased() + script.dropFirst().lowercased()
            #expect(try Locale(language: "und", script: script).script == expected, "\(script)")
        }
    }

    @Test func TestSetScriptIllFormed() {
        for script in ["a", "z", "A", "F", "2", "0", "9", "{", ".", "[", "]", "\\", "e1", "N2", "3N", "4e", "e:", "43", "a9", "aN0", "z1z", "2zz", "3A3", "456", "af)", "0atn", "l1tn", "lA2N", "la4N", "arB5", "1234", "e)gij", "Ab3AD", "ZAAS8", "efgi[]", "AA9GFE", "7kD3Fz", "as8fads", "0DSFADF", "'iSFkDk", "oieradf+", "IADSFJK-", "kkDSFJk0", "oieradfab", "IADSFJKDE", "kkDSFJkzf"] {
            #expect(throws: LocaleParseError.self, "\(script)") { try Locale(language: "und", script: script) }
        }
    }

    @Test func TestSetRegionWellFormed() throws {
        for region in ["", "en", "NE", "eN", "Ne", "000", "999", "123", "987"] where !region.isEmpty {
            #expect(try Locale(language: "und", region: region).region == region.uppercased(), "\(region)")
        }
    }

    @Test func TestSetRegionIllFormed() {
        for region in ["a", "z", "A", "F", "2", "0", "9", "{", ".", "[", "]", "\\", "e1", "N2", "3N", "4e", "e:", "43", "a9", "aN0", "z1z", "2zz", "3A3", "4.6", "af)", "0atn", "l1tn", "lA2N", "la4N", "arB5", "1234", "e)gij", "Ab3AD", "ZAAS8", "efgi[]", "AA9GFE", "7kD3Fz", "as8fads", "0DSFADF", "'iSFkDk", "oieradf+", "IADSFJK-", "kkDSFJk0", "oieradfab", "IADSFJKDE", "kkDSFJkzf"] {
            #expect(throws: LocaleParseError.self, "\(region)") { try Locale(language: "und", region: region) }
        }
    }

    @Test func TestSetVariantWellFormed() throws {
        // ICU4C's builder takes several variants in one string, between "-" (BCP 47) or "_" (ICU's form).
        for text in ["", "efgij", "AbCAD", "ZAASD", "0AASD", "A1CAD", "ef2ij", "ads3X", "owqF4", "efgijk", "AADGFE", "AkDfFz", "0ADGFE", "A9DfFz", "AADG7E", "asdfads", "ADSFADF", "piSFkDk", "a0dfads", "ADSF3DF", "piSFkD9", "oieradfz", "IADSFJKR", "kkDSFJkR", "0ADSFJKR", "12345679", "0123", "1abc", "20EF", "30EF", "8A03", "3Ax3", "9Axy", "0123-4567", "0ab3-ABCDE", "9ax3-xByD9", "9ax3-xByD9-adfk934a", "0123_4567", "0ab3_ABCDE", "9ax3_xByD9", "9ax3_xByD9_adfk934a", "9ax3-xByD9_adfk934a", "9ax3_xByD9-adfk934a"] where !text.isEmpty {
            let variants = text.split(separator: "-").map(String.init)
            if LocaleBuilderTests.notBCP47(text) {
                #expect(throws: LocaleParseError.invalidSubtag, "\(text)") { try Locale(language: "und", variants: variants) }
                continue
            }
            #expect(try Locale(language: "und", variants: variants).variants == variants.map { $0.lowercased() }.sorted(), "\(text)")
        }
    }

    @Test func TestSetVariantIllFormed() {
        for text in ["a", "z", "A", "F", "2", "0", "9", "{", ".", "[", "]", "\\", "e1", "N2", "3N", "4e", "e:", "43", "a9", "en", "NE", "eN", "Ne", "aNe", "zzz", "AAA", "aN0", "z1z", "2zz", "3A3", "4.6", "af)", "345", "923", "Latn", "latn", "lATN", "laTN", "arBN", "ARbn", "adsf", "aADF", "BSVS", "LATn", "l1tn", "lA2N", "la4N", "arB5", "abc3", "A3BC", "e)gij", "A+3AD", "ZAA=8", "efgi[]", "AA9]FE", "7k[3Fz", "as8f/ds", "0DSFAD{", "'iSFkDk", "oieradf+", "IADSFJK-", "k}DSFJk0", "oieradfab", "IADSFJKDE", "kkDSFJkzf", "123456789", "-0123", "-0123-4567", "0123-4567-", "-123-4567", "_0123", "_0123_4567", "0123_4567_", "_123_4567", "-abcde-figjk", "abcde-figjk-", "-abcde-figjk-", "_abcde_figjk", "abcde_figjk_", "_abcde_figjk_"] {
            let variants = text.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            #expect(throws: LocaleParseError.self, "\(text)") { try Locale(language: "und", variants: variants) }
        }
    }

    @Test func TestSetUnicodeLocaleKeywordWellFormed() throws {
        for (key, value) in [("aa", "123"), ("3b", "zyzbcdef"), ("0Z", "1ZB30zk9-abc"), ("cZ", "2ck30zfZ-adsf023-234kcZ"), ("ZZ", "Lant"), ("ko", "")] {
            let locale = try Locale(language: "und", keywords: [key: value])
            #expect(locale.keyword(key.lowercased()) == (value.isEmpty ? "true" : value.lowercased()) && locale.keywords.count == 1, "\(key) \(value)")
        }
    }

    @Test func TestSetUnicodeLocaleKeywordIllFormedKey() {
        for key in ["34", "ab-cde", "123", "b3", "zyzabcdef", "Z0"] {
            #expect(throws: LocaleParseError.self, "\(key)") { try Locale(language: "und", keywords: [key: "abc"]) }
        }
    }

    @Test func TestSetUnicodeLocaleKeywordIllFormedValue() {
        for value in ["34", "ab-", "-cd", "-ef-", "zyzabcdef", "ab-abc", "1ZB30zfk9-abc", "2ck30zfk9-adsf023-234kcZ"] {
            #expect(throws: LocaleParseError.self, "\(value)") { try Locale(language: "und", keywords: ["ab": value]) }
        }
    }

    @Test func TestAddRemoveUnicodeLocaleAttributeWellFormed() throws {
        // An attribute is a part of the Unicode extension read: "und-u-<attribute>".
        for attribute in ["AbC", "ZAA", "0AA", "x3A", "xa8", "AbCA", "ZASD", "0ASD", "A3a4", "zK90", "efgij", "AbCAD", "ZAASD", "0AASD", "A1CAD", "ef2ij", "ads3X", "owqF4", "efgijk", "AADGFE", "AkDfFz", "0ADGFE", "A9DfFz", "AADG7E", "asdfads", "ADSFADF", "piSFkDk", "a0dfads", "ADSF3DF", "piSFkD9", "oieradfz", "IADSFJKR", "kkDSFJkR"] {
            #expect(try Locale("und-u-" + attribute).attributes == [attribute.lowercased()], "\(attribute)")
        }
    }

    @Test func TestAddUnicodeLocaleAttributeIllFormed() {
        // An attribute of 2 characters reads as a key; one of 1 character as a singleton: neither is an attribute.
        for attribute in ["aa", "34", "ab-", "-cd", "-ef-", "zyzabcdef", "123456789", "ab-abc", "1ZB30zfk9-abc", "2ck30zfk9-adsf023-234kcZ"] {
            let attributes = (try? Locale("und-u-" + attribute))?.attributes ?? []
            #expect(attributes != [attribute.lowercased()], "\(attribute)")
        }
    }

    @Test func TestAddRemoveUnicodeLocaleAttribute() throws {
        // The attributes that ICU4C's test adds (each once, by small letters, sorted); its removals are steps of a
        // builder object.
        #expect(try Locale("fr-u-abc-aBc-EFG-efghi-efgh-efGhi-EFg-hijk-EFG-HiJK").identifier == "fr-u-abc-efg-efgh-efghi-hijk")
    }

    @Test func TestLocaleBuilderBasic() throws {
        // Each step of ICU4C's builder, as the parts of a locale.
        #expect(try Locale(language: "zh").identifier == "zh")
        #expect(try Locale(language: "zh", script: "Hant").identifier == "zh-Hant")
        #expect(try Locale(language: "zh", script: "Hant", region: "SG").identifier == "zh-Hant-SG")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK").identifier == "zh-Hans-HK")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"]).identifier == "zh-Hans-HK-revised")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"], keywords: ["nu": "thai"]).identifier == "zh-Hans-HK-revised-u-nu-thai")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"], keywords: ["nu": "thai", "co": "pinyin"]).identifier == "zh-Hans-HK-revised-u-co-pinyin-nu-thai")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"], keywords: ["nu": "latn", "co": "pinyin"]).identifier == "zh-Hans-HK-revised-u-co-pinyin-nu-latn")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"], keywords: ["co": "pinyin"]).identifier == "zh-Hans-HK-revised-u-co-pinyin")
        #expect(try Locale(language: "zh", script: "Hans", region: "HK", variants: ["revised"]).identifier == "zh-Hans-HK-revised")
        #expect(try Locale(language: "zh", region: "HK", variants: ["revised"]).identifier == "zh-HK-revised")
        #expect(try Locale(language: "zh", region: "HK").identifier == "zh-HK")
    }

    @Test func TestSetExtensionU() throws {
        for (input, expected) in [("zh-u-co-stroke", "zh-u-co-stroke"), ("zh-U-ca-islamic", "zh-u-ca-islamic"), ("zh-u-ca-chinese", "zh-u-ca-chinese"),
                                  ("zh-TW-U-co-pinyin", "zh-TW-u-co-pinyin"), ("zh-TW-u-abc-defg-kr-face", "zh-TW-u-abc-defg-kr-face"),
                                  ("zh-TW-U-ca-japanese", "zh-TW-u-ca-japanese")] {
            #expect(try Locale(input).identifier == expected, "\(input)")
        }
    }

    @Test func TestSetExtensionT() throws {
        for (input, expected) in [("fr-T-zh", "fr-t-zh"), ("fr-t-zh-Hant-TW-1234-A9-123-456ABCDE", "fr-t-zh-hant-tw-1234-a9-123-456abcde"),
                                  ("fr-T-a9-123", "fr-t-a9-123"), ("fr-MX-t-a9-123", "fr-MX-t-a9-123"), ("fr-Hans-MX-t-a9-123", "fr-Hans-MX-t-a9-123"),
                                  ("fr-Hans-MX-9abc-abcde-T-a9-123", "fr-Hans-MX-9abc-abcde-t-a9-123")] {
            #expect(try Locale(input).identifier == expected, "\(input)")
        }
    }

    @Test func TestSetExtensionPU() throws {
        for (input, expected) in [("ar-X-a-b-c-d-e", "ar-x-a-b-c-d-e"), ("ar-x-0-1-2-3", "ar-x-0-1-2-3"), ("ar-X-0-12345678-x-x", "ar-x-0-12345678-x-x"),
                                  ("ar-TH-x-0-12345678-x-x", "ar-TH-x-0-12345678-x-x")] {
            #expect(try Locale(input).identifier == expected, "\(input)")
        }
    }

    @Test func TestSetExtensionOthers() throws {
        for (input, expected) in [("fr-Z-ab", "fr-z-ab"), ("fr-z-ab-0-xyz12345-abcdefg", "fr-0-xyz12345-abcdefg-z-ab"),
                                  ("fr-z-ab-0-xyz12345-abcdefg-a-01-12345678-ABcdef", "fr-0-xyz12345-abcdefg-a-01-12345678-abcdef-z-ab"),
                                  ("fr-TH-z-ab-0-xyz12345-abcdefg-a-01-12345678-ABcdef", "fr-TH-0-xyz12345-abcdefg-a-01-12345678-abcdef-z-ab"),
                                  ("fr-Arab-TH-z-ab-0-xyz12345-abcdefg-A-97", "fr-Arab-TH-0-xyz12345-abcdefg-a-97-z-ab"),
                                  ("fr-Arab-TH-z-ab-0-xyz12345-abcdefg", "fr-Arab-TH-0-xyz12345-abcdefg-z-ab"), ("fr-Arab-TH-z-ab", "fr-Arab-TH-z-ab")] {
            #expect(try Locale(input).identifier == expected, "\(input)")
        }
    }

    @Test func TestSetExtensionValidateUWellFormed() throws {
        // The extension's value after "und-u-".
        for value in ["3A", "ZA", "az-abc", "zz-123", "7z-12345678", "kb-A234567Z", "1z-ZZ", "2z-ZZ-123", "3z-ZZ-123-cd", "0z-ZZ-123-cd-efghijkl", "abc", "456", "87654321", "ZABADFSD", "abc-ZABADFSD", "123-ZABADFSD", "K2K-12345678", "K2K-12345678-zzz", "K2K-12345678-zz", "K2K-12345678-zz-0z", "K2K-12345678-9z-AZ-abc", "K2K-12345678-zz-9A-234", "K2K-12345678-zk0-abc-efg-zz-9k-234"] {
            #expect(throws: Never.self, "\(value)") { try Locale("und-u-" + value) }
        }
    }

    @Test func TestSetExtensionValidateUIllFormed() {
        for value in ["-", "-ab", "ab-", "abc-", "-abc", "0", "a", "A0", "z9", "09", "90", "AB-A0", "AB-efg-A0", "xy-123456789", "AB-Aa-", "AB-Aac-", "abcdefghi", "abcdefgh-", "abcdefgh-abcdefghi", "abcdefgh-1", "abcdefgh-a", "abcdefgh-a2345678z"] {
            #expect(throws: LocaleParseError.self, "\(value)") { try Locale("und-u-" + value) }
        }
    }

    @Test func TestSetExtensionValidateTWellFormed() throws {
        // The extension's value after "und-t-".
        for value in ["en", "abc", "abcde", "ABCDEFGH", "en-latn", "abc-arab", "ABCDEFGH-Thai", "en-latn-ME", "abc-arab-RU", "ABCDEFGH-Thai-TH", "en-latn-409", "abc-arab-123", "ABCDEFGH-Thai-456", "en-ME", "abc-RU", "ABCDEFGH-TH", "en-409", "abc-123", "ABCDEFGH-456", "en-latn-ME-abcde", "abc-arab-RU-3abc-abcdef", "ABCDEFGH-Thai-TH-ADSFS-9xyz-abcdef", "en-latn-409-xafsa", "abc-arab-123-ADASDF", "ABCDEFGH-Thai-456-9sdf-ADASFAS", "A0-abcde", "z9-abcde123", "z9-abcde123-a1-abcde", "fr-A0-abcde", "fr-FR-A0-abcde", "fr-123-z9-abcde123-a1-abcde", "fr-Latn-FR-z9-abcde123-a1-abcde", "gab-Thai-TH-abcde-z9-abcde123-a1-abcde", "gab-Thai-TH-0bde-z9-abcde123-a1-abcde"] {
            #expect(throws: Never.self, "\(value)") { try Locale("und-t-" + value) }
        }
    }

    @Test func TestSetExtensionValidateTIllFormed() {
        for value in ["a", "a-", "0", "9-", "-9", "-z", "Latn", "Latn-", "en-", "nob-", "-z9", "a3", "a3-", "3a", "0z-", "en-123-a1", "en-TH-a1", "gab-TH-a1", "gab-Thai-a1", "gab-Thai-TH-a1", "gab-Thai-TH-0bde-a1", "gab-Thai-TH-0bde-3b", "gab-Thai-TH-0bde-z9-a1", "gab-Thai-TH-0bde-z9-3b", "gab-Thai-TH-0bde-z9-abcde123-3b", "gab-Thai-TH-0bde-z9-abcde123-ab", "gab-Thai-TH-0bde-z9-abcde123-ab", "gab-Thai-TH-0bde-z9-abcde123-a1", "gab-Thai-TH-0bde-z9-abcde123-a1-", "gab-Thai-TH-0bde-z9-abcde123-a1-a", "gab-Thai-TH-0bde-z9-abcde123-a1-ab", "root"] {
            #expect(throws: LocaleParseError.self, "\(value)") { try Locale("und-t-" + value) }
        }
    }

    @Test func TestSetExtensionValidatePUWellFormed() throws {
        // The extension's value after "und-x-".
        for value in ["a", "z", "0", "9", "a-0", "9-z", "ab", "abc", "abcefghi", "87654321", "01", "234", "0a-ab-87654321", "87654321-ab-00-3A", "a-9-87654321", "87654321-ab-0-3A"] {
            #expect(throws: Never.self, "\(value)") { try Locale("und-x-" + value) }
        }
    }

    @Test func TestSetExtensionValidatePUIllFormed() {
        for value in ["123456789", "abcdefghi", "ab-123456789", "abcdefghi-12", "a-ab-987654321", "987654321-a-0-3"] {
            #expect(throws: LocaleParseError.self, "\(value)") { try Locale("und-x-" + value) }
        }
    }

    @Test func TestSetExtensionValidateOthersWellFormed() throws {
        // The extension's value after "und-a-" (the singleton a stands for any other extension).
        for value in ["ab", "abc", "abcefghi", "01", "234", "87654321", "0a-ab-87654321", "87654321-ab-00-3A"] {
            #expect(throws: Never.self, "\(value)") { try Locale("und-a-" + value) }
        }
    }

    @Test func TestSetExtensionValidateOthersIllFormed() {
        for value in ["0", "a", "123456789", "abcdefghi", "ab-123456789", "abcdefghi-12", "a-ab-87654321", "87654321-a-0-3"] {
            #expect(throws: LocaleParseError.self, "\(value)") { try Locale("und-a-" + value) }
        }
    }
}

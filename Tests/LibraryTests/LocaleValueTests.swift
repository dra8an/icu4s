// The locale value (question 25, decisions 214–216): ICU4X's own test cases of icu_locale_core
// (components/locale_core/tests/fixtures: langid.json, locale.json, canonicalize.json, invalid.json,
// invalid-extensions.json, as of 2026-11-16), read as `Locale`, and the validating initializer from parts.

import Testing
import Locales

enum Expected {
    case identifier(String)
    case parts(language: String, script: String?, region: String?, variants: [String], attributes: [String], keywords: [String: String],
               transformLanguage: String?, transformFields: [String: String], privateUse: [String], otherExtensions: [String: [String]])
}

struct LocaleValueTests {
    static let invalid: [(String, LocaleParseError)] = [
        ("-", .invalidLanguage),  // invalid.json
        ("--", .invalidLanguage),  // invalid.json
        ("en-", .invalidSubtag),  // invalid.json
        ("-en", .invalidLanguage),  // invalid.json
        ("en-us-", .invalidSubtag),  // invalid.json
        ("en_us", .invalidLanguage),  // invalid.json
        ("en--US", .invalidSubtag),  // invalid.json
        ("-e-", .invalidLanguage),  // invalid.json
        ("a1a", .invalidLanguage),  // invalid.json
        ("Arab-US", .invalidLanguage),  // invalid.json
        ("", .invalidLanguage),  // invalid.json
        ("pl-DSDAFAFDF", .invalidSubtag),  // invalid.json
        ("pl-Latn-$1231", .invalidSubtag),  // invalid.json
        ("pl-Latn-US-$1231", .invalidSubtag),  // invalid.json
        ("pl-Latn-12", .invalidSubtag),  // invalid.json
        ("pl-Latn-a12", .invalidSubtag),  // invalid.json
        // ("pl-Latn-US-3-dd": invalid as ICU4X's LanguageIdentifier, which has no extensions; as a Locale it is "pl-Latn-US-3-dd", see below.)
        ("pl-Latn-US-variant-h0-hybrid", .invalidSubtag),  // invalid.json
        ("en-variant-emodeng-emodeng", .invalidSubtag),  // invalid.json
        ("cmn-hans-cn-t-ca-u-ca-x_t-u", .invalidExtension),  // invalid-extensions.json
        ("pl-US-x-waytoolongkey", .invalidExtension),  // invalid-extensions.json
        ("pl-US-x-@A-3", .invalidExtension),  // invalid-extensions.json
        ("pl-US-t-h0", .invalidExtension),  // invalid-extensions.json
        ("pl-US-t-h0-x-foo", .invalidExtension),  // invalid-extensions.json
        ("pl-US-t-h0", .invalidExtension),  // invalid-extensions.json
        ("und-t-m0", .invalidExtension),  // invalid-extensions.json
        ("und-t-m0-n0-mixed", .invalidExtension),  // invalid-extensions.json
        ("da-u", .invalidExtension),  // invalid-extensions.json
        ("da-u--", .invalidExtension),  // invalid-extensions.json
        ("da-u-t-latn", .invalidExtension),  // invalid-extensions.json
        ("cmn-hans-cn-u-u", .invalidExtension),  // invalid-extensions.json
        ("de-u-ca-", .invalidExtension),  // invalid-extensions.json
        ("de-u-ca-gregory-", .invalidExtension),  // invalid-extensions.json
        ("de-u-ca-gregory-u-hc-hc24", .duplicatedExtension),  // invalid-extensions.json
        ("de-l-foo-l-bar", .duplicatedExtension),  // invalid-extensions.json
    ]
    static let valid: [(String, Expected)] = [
        ("en", .parts(language: "en", script: nil, region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("lij", .parts(language: "lij", script: nil, region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("en-Latn", .parts(language: "en", script: "Latn", region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("lij-Arab", .parts(language: "lij", script: "Arab", region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("en-Latn-US", .parts(language: "en", script: "Latn", region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("lij-Arab-FA", .parts(language: "lij", script: "Arab", region: "FA", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("en-Latn-US-windows", .parts(language: "en", script: "Latn", region: "US", variants: ["windows"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("lij-Arab-FA-linux", .parts(language: "lij", script: "Arab", region: "FA", variants: ["linux"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("lij-Arab-FA-linux-nedis", .parts(language: "lij", script: "Arab", region: "FA", variants: ["linux", "nedis"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("EN-latn-us", .parts(language: "en", script: "Latn", region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("sl-nedis", .parts(language: "sl", script: nil, region: nil, variants: ["nedis"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("de-CH-1996", .parts(language: "de", script: nil, region: "CH", variants: ["1996"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("sr-Latn", .parts(language: "sr", script: "Latn", region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("es-419", .parts(language: "es", script: nil, region: "419", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("und-Latn-US", .parts(language: "und", script: "Latn", region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("und", .parts(language: "und", script: nil, region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("und-Latn", .parts(language: "und", script: "Latn", region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("pl-macos-Windows-nedis-aRabic", .parts(language: "pl", script: nil, region: nil, variants: ["arabic", "macos", "nedis", "windows"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("und-Latn-macos", .parts(language: "und", script: "Latn", region: nil, variants: ["macos"], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("und-Latn-312", .parts(language: "und", script: "Latn", region: "312", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // langid.json
        ("en-u-hc-h12", .parts(language: "en", script: nil, region: nil, variants: [], attributes: [], keywords: ["hc": "h12"], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-u-hc-h23", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: ["hc": "h23"], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-u-foo", .parts(language: "en", script: nil, region: "US", variants: [], attributes: ["foo"], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-u-hc-h23-ca-islamic-civil-ss-true", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: ["hc": "h23", "ca": "islamic-civil", "ss": "true"], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-t-pl-latn-de", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: "pl-latn-de", transformFields: [:], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-x-private-foobar", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: ["private", "foobar"], otherExtensions: [:])),  // locale.json
        ("en-US-t-h0-hybrid-k0-platform-s0-true", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: ["h0": "hybrid", "k0": "platform", "s0": "true"], privateUse: [], otherExtensions: [:])),  // locale.json
        ("en-US-t-es-ar-x-foo", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: [:], transformLanguage: "es-ar", transformFields: [:], privateUse: ["foo"], otherExtensions: [:])),  // locale.json
        ("en-US-u-ca-buddhist-hc-h12-t-es-ar-h0-hybrid-x-private-foobar", .parts(language: "en", script: nil, region: "US", variants: [], attributes: [], keywords: ["ca": "buddhist", "hc": "h12"], transformLanguage: "es-ar", transformFields: ["h0": "hybrid"], privateUse: ["private", "foobar"], otherExtensions: [:])),  // locale.json
        ("und-u-kn", .identifier("und-u-kn")),  // locale.json
        ("und-u-kn-ca-calendar", .identifier("und-u-ca-calendar-kn")),  // locale.json
        ("und-u-kn-nu-arab", .identifier("und-u-kn-nu-arab")),  // locale.json
        ("und-t-m0-true", .identifier("und-t-m0-true")),  // locale.json
        ("und-t-m0-true-n0-mixed", .identifier("und-t-m0-true-n0-mixed")),  // locale.json
        ("und-t-m0-true-c0-mixed", .identifier("und-t-c0-mixed-m0-true")),  // locale.json
        ("da-u-ca-gregory-ca-buddhist", .identifier("da-u-ca-gregory")),  // locale.json
        ("pt-u-attr2-attr1-ca-gregory", .identifier("pt-u-attr1-attr2-ca-gregory")),  // locale.json
        ("pt-u-attr1-attr2-attr1-ca-gregory", .identifier("pt-u-attr1-attr2-ca-gregory")),  // locale.json
        ("en-a-not-assigned", .identifier("en-a-not-assigned")),  // locale.json
        ("en-w-bar-u-foo-a-bar-x-u-foo", .identifier("en-a-bar-u-foo-w-bar-x-u-foo")),  // locale.json
        ("en-1-ext-value", .parts(language: "en", script: nil, region: nil, variants: [], attributes: [], keywords: [:], transformLanguage: nil, transformFields: [:], privateUse: [], otherExtensions: ["1": ["ext", "value"]])),  // locale.json
        ("en-w-bar-1-foo", .identifier("en-1-foo-w-bar")),  // locale.json
        ("en-w-bar-1-foo-u-baz", .identifier("en-1-foo-u-baz-w-bar")),  // locale.json
        ("Pl", .identifier("pl")),  // canonicalize.json
        ("eN-uS", .identifier("en-US")),  // canonicalize.json
        ("ZH-hans-hK", .identifier("zh-Hans-HK")),  // canonicalize.json
        ("en-scouse-fonipa", .identifier("en-fonipa-scouse")),  // canonicalize.json
        ("en-US-t-es-AR-x-foo", .identifier("en-US-t-es-ar-x-foo")),  // canonicalize.json
        ("en-t-en-Latn-CA-emodeng", .identifier("en-t-en-latn-ca-emodeng")),  // canonicalize.json
        ("EN-US-T-ES-AR-X-FOO", .identifier("en-US-t-es-ar-x-foo")),  // canonicalize.json
        ("EN-T-EN-LATN-CA-EMODENG", .identifier("en-t-en-latn-ca-emodeng")),  // canonicalize.json
        ("UND-CYRL-T-ES-LATN-M0-UNGEGN", .identifier("und-Cyrl-t-es-latn-m0-ungegn")),  // canonicalize.json
    ]

    @Test func icu4xFixtures() throws {
        for (input, error) in Self.invalid {
            #expect(throws: error, "\(input)") { _ = try Locale(input) }
        }
        for (input, expected) in Self.valid {
            let locale = try Locale(input)
            switch expected {
            case .identifier(let identifier):
                #expect(locale.identifier == identifier, "\(input)")
            case let .parts(language, script, region, variants, attributes, keywords, transformLanguage, transformFields, privateUse, otherExtensions):
                #expect(locale.language == language && locale.script == script && locale.region == region && locale.variants == variants, "\(input)")
                #expect(locale.attributes == attributes && Dictionary(uniqueKeysWithValues: locale.keywords.map { ($0.key, $0.value) }) == keywords, "\(input)")
                #expect(locale.keywords.map(\.key) == locale.keywords.map(\.key).sorted(), "\(input)")
                #expect(locale.transformLanguage == transformLanguage, "\(input)")
                #expect(Dictionary(uniqueKeysWithValues: locale.transformFields.map { ($0.key, $0.value) }) == transformFields, "\(input)")
                #expect(locale.privateUse == privateUse, "\(input)")
                #expect(Dictionary(uniqueKeysWithValues: locale.otherExtensions.map { ($0.singleton, $0.subtags) }) == otherExtensions, "\(input)")
                // The identifier reads back as the same locale.
                #expect(try Locale(locale.identifier) == locale, "\(input)")
            }
        }
        // As a Locale, a subtag of 1 character after the language starts an extension (ICU4X's LanguageIdentifier
        // takes none).
        #expect(try Locale("pl-Latn-US-3-dd").otherExtensions.map { "\($0.singleton) \($0.subtags)" } == ["3 [\"dd\"]"])
        // ICU4X's "es-MX-u-ca-islamic-co-search-nu-roman" case, given by parts there.
        #expect(try Locale("es-MX-u-nu-roman-ca-islamic-co-search").identifier == "es-MX-u-ca-islamic-co-search-nu-roman")
    }

    @Test func theCanonicalSyntax() throws {
        #expect(try Locale("EN-us-u-CA-gregory-KN-true").identifier == "en-US-u-ca-gregory-kn")
        #expect(try Locale("en-u-kn").keyword("kn") == "true")
        #expect(try Locale("en-u-ca-gregory").keyword("ca") == "gregory" && Locale("en-u-ca-gregory").keyword("nu") == nil)
        // A singleton digit and a letter that share their low bits are 2 extensions ("0" and "p").
        #expect(try Locale("en-0-abc-p-def").identifier == "en-0-abc-p-def")
        #expect(try Locale("sr-Latn-RS-u-ca-gregory").languageIdentifier == "sr-Latn-RS")
        #expect(try Locale("und").identifier == "und")
        // ICU's form is not BCP 47 (decision 214).
        #expect(throws: LocaleParseError.invalidLanguage) { try Locale("en_US") }
        #expect(throws: LocaleParseError.invalidSubtag) { try Locale("sr-Latn_RS") }
        #expect(throws: LocaleParseError.invalidLanguage) { try Locale("en@calendar=gregorian") }
        #expect(throws: LocaleParseError.invalidLanguage) { try Locale("root") }
    }

    @Test func fromParts() throws {
        let locale = try Locale(language: "SR", script: "latn", region: "rs", variants: ["Ekavsk"], keywords: ["ca": "islamic-civil", "kn": ""])
        #expect(locale.identifier == "sr-Latn-RS-ekavsk-u-ca-islamic-civil-kn")
        #expect(try Locale(language: "es", region: "419").identifier == "es-419")
        // Each part must be one of its kind, and only one subtag.
        #expect(throws: LocaleParseError.invalidLanguage) { try Locale(language: "en-US") }
        #expect(throws: LocaleParseError.invalidLanguage) { try Locale(language: "e") }
        #expect(throws: LocaleParseError.invalidSubtag) { try Locale(language: "en", script: "US") }
        #expect(throws: LocaleParseError.invalidSubtag) { try Locale(language: "en", region: "Latn") }
        #expect(throws: LocaleParseError.invalidSubtag) { try Locale(language: "en", variants: ["ab"]) }
        #expect(throws: LocaleParseError.invalidSubtag) { try Locale(language: "en", variants: ["fonipa", "fonipa"]) }
        #expect(throws: LocaleParseError.invalidExtension) { try Locale(language: "en", keywords: ["c": "gregory"]) }
        #expect(throws: LocaleParseError.invalidExtension) { try Locale(language: "en", keywords: ["ca": "gr"]) }
        #expect(throws: LocaleParseError.invalidExtension) { try Locale(language: "en", keywords: ["ca": "gregory-"]) }
    }
}

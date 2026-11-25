// ICU4X's display name tests (components/experimental/tests/displaynames/tests.rs, ICU4X at d39c574): the locales of
// test_concatenate in English, with dialect names ("Dialect", "Any") and without ("Menu"). icu4s gives ICU4X's texts
// for the dialect names of a locale with a script and a region ("Mexican Spanish (Cyrillic)"; ICU4C 80: "Spanish
// (Cyrillic, Mexico)", its buffer bug that icu4s does not copy, decision D50b). Not ported: the 3 cases of CLDR's menu
// names ("Chinese, Mandarin", "Kurdish (Kurmanji)", "Kurdish (Kurmanji, Iraq)"), which ICU4C has no setting for.
// Changed: en-qzzzz is "English (QZZZZ)" as in ICU4C (ICU4X keeps the variant's small letters).

import Testing
import Core
import DisplayNames
@testable import LocaleNames
import TestSupport

@Suite struct ICU4XDisplayNamesTests {
    @Test func concatenate() {
        let cases: [(String, Bool, String)] = [
            ("de-CH", true, "Swiss High German"),
            ("de-CH", false, "German (Switzerland)"),
            ("zh", true, "Chinese"),
            ("zh-Hans", true, "Simplified Chinese"),
            ("es-419", true, "Latin American Spanish"),
            ("es-419", false, "Spanish (Latin America)"),
            ("es-Cyrl-MX", true, "Mexican Spanish (Cyrillic)"),
            ("es-Cyrl-MX", false, "Spanish (Cyrillic, Mexico)"),
            ("de-Latn-CH", true, "Swiss High German (Latin)"),
            ("de-Latn-CH", false, "German (Latin, Switzerland)"),
            ("zh-Hans-CN", true, "Simplified Chinese (China)"),
            ("es-419-fonipa", true, "Latin American Spanish (IPA Phonetics)"),
            ("es-419-fonipa", false, "Spanish (Latin America, IPA Phonetics)"),
            ("es-Latn-419", true, "Latin American Spanish (Latin)"),
            ("es-Latn-419", false, "Spanish (Latin, Latin America)"),
            ("xx", true, "xx"),
            ("xx-YY", true, "xx (YY)"),
            ("en-Qzzz", true, "English (Qzzz)"),
            ("en-QZ", true, "English (QZ)"),
            ("en-qzzzz", true, "English (QZZZZ)"),
            ("nl-BE", true, "Flemish"),
            ("nl-BE", false, "Dutch (Belgium)"),
            ("nl-Latn-BE", true, "Flemish (Latin)"),
            ("nl-Latn-BE", false, "Dutch (Latin, Belgium)"),
            ("hi-Latn", true, "Hindi (Latin)"),
            ("zh-Hant-HK", true, "Traditional Chinese (Hong Kong SAR China)"),
            ("ku", true, "Kurdish"),
            ("ku-IQ", true, "Kurdish (Iraq)"),
        ]
        #expect(cases.count == 28)
        for (locale, dialect, expected) in cases {
            var options = DisplayNameOptions()
            options.dialectNames = dialect
            #expect(full.localeDisplayNames.names(options, inLocaleIdentifier: "en").localeDisplayName(locale) == expected, "\(locale)")
        }
    }
}

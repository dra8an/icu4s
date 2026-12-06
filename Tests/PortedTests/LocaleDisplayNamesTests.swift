// ICU4C's tests of display names, in Swift: intltest/locnmtst.cpp (LocaleDisplayNames), the display name tests of
// intltest/loctest.cpp (Locale::getDisplayName and its parts) and of cintltst/cloctst.c (uloc_getDisplayName and
// its parts). A test has the name of the C++ test. The expected texts are those of the C and C++ files: the tables
// are taken out of them by Verification/locale_display_test_cases.py (Tests/Golden/locale-display-tests.tsv).

import Foundation
import Testing
@testable import Core
@testable import DisplayNames
@testable import LocaleNames
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
import DataKit
import TestSupport

/// The display names in a locale that a test of ICU4C names ("en_US"), with the names of currencies.
private func displayNames(_ locale: String, _ change: (inout DisplayNameOptions) -> Void = { _ in }) -> LocaleNamesFormatter {
    var options = DisplayNameOptions()
    change(&options)
    let identifier = LocaleForm.bcp47(locale)    // ICU4C's identifiers are in ICU's form (decision 214)
    var names = full.localeDisplayNames.names(options, inLocaleIdentifier: identifier)
    names.currencyName = { full.currencyFormat.displayName(ofCurrencyCode: $0, inLocaleIdentifier: identifier) }
    return names
}

extension LocaleNamesFormatter {
    /// The name of an identifier that ICU4C's test writes in ICU's form, read as BCP 47 (decision 214).
    func localeDisplayName(icu identifier: String) -> String? { localeDisplayName(LocaleForm.bcp47(identifier)) }
}

/// The cases of one test: the display locale, the function, the argument, the expected text.
private func cases(_ test: String) -> [(display: String, function: String, argument: String, expected: String)] {
    golden("locale-display-tests.tsv").compactMap { line in
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return fields.count == 5 && fields[0] == test && !fields[2].hasPrefix("u") ? (fields[1], fields[2], fields[3], fields[4]) : nil
    }
}

/// One function of LocaleDisplayNames, as a case names it. The cases of ICU4C's older functions (uloc_getDisplayName and
/// its parts: "uname", "ulanguage", ...) are left out: icu4s does not have them (decision 52; the user, 2026-11-24).
private func function(_ names: LocaleNamesFormatter, _ function: String, _ argument: String) -> String? {
    switch function {
    case "region": return names.regionDisplayName(argument)
    case "locale": return names.localeDisplayName(LocaleForm.bcp47(argument))
    default: preconditionFailure("not a function of LocaleDisplayNames: \(function)")
    }
}

/// The cases of a test that are not as ICU4C's file says: "display function argument: text".
private func wrong(_ test: String) -> [String] {
    cases(test).compactMap { one in
        let text = function(displayNames(one.display), one.function, one.argument)
        return text == one.expected ? nil : "\(one.display) \(one.function) \(one.argument): \(text ?? "nil"), expected \(one.expected)"
    }
}

/// intltest/locnmtst.cpp
@Suite struct LocaleDisplayNamesTests {
    @Test func TestCreate() {
        #expect(displayNames("de_DE").localeDisplayName(icu: "de_DE") == "Deutsch (Deutschland)")
    }

    @Test func TestCreateDialect() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName(icu: "en_GB") == "British English")
    }

    /// Also TestUldnWithKeywordsAndEverything: the same case through the C functions.
    @Test func TestWithKeywordsAndEverything() {
        #expect(displayNames("en_US").localeDisplayName(icu: "en_Hant_US_VALLEY@calendar=gregorian;collation=phonebook")
                == "English (Traditional, United States, VALLEY, Gregorian Calendar, Phonebook Sort Order)")
    }

    @Test func TestCurrencyKeyword() {
        #expect(displayNames("en_US").localeDisplayName(icu: "ja@currency=JPY") == "Japanese (Japanese Yen)")
    }

    @Test func TestUnknownCurrencyKeyword() {
        // ICU4C's case is ICU's form ("de@currency=XYZ": "German (Currency: XYZ)"); in BCP 47 the value is in small
        // letters, and ICU4C 80 gives "German (Currency: xyz)" for "de-u-cu-xyz" (checked 2026-12-06, decision 214).
        #expect(displayNames("en_US").localeDisplayName("de-u-cu-xyz") == "German (Currency: xyz)")
    }

    @Test func TestUntranslatedKeywords() {
        // Not applicable (decision 214): a keyword of ICU's form that BCP 47 cannot hold ("foo", a key of 3 letters;
        // ICU4C: "German (foo=bar)"). ICU's form gives no name.
        #expect(displayNames("en_US").localeDisplayName("de@foo=bar") == nil)
    }

    @Test func TestPrivateUse() {
        #expect(displayNames("en_US").localeDisplayName(icu: "de@x=foobar") == "German (Private-Use: foobar)")
    }

    /// The C functions give the same names. (Not here: the default locale of a process, which this library does not have.)
    @Test func TestUldnOpen() {
        #expect(displayNames("de_DE").localeDisplayName(icu: "de_DE") == "Deutsch (Deutschland)")
    }

    @Test func TestUldnOpenDialect() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName(icu: "en_GB") == "British English")
    }

    /// An identifier that is not one has no name.
    @Test func TestUldnWithGarbage() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName(icu: "english (United States) [w") == nil)
    }

    @Test func TestUldnComponents() {
        let names = displayNames("de_DE")
        #expect(names.languageDisplayName("en") == "Englisch" && names.scriptDisplayName("Hant") == "Traditionell")
        #expect(names.regionDisplayName("US") == "Vereinigte Staaten" && names.variantDisplayName("PRE_EURO") == "PRE_EURO")
        #expect(names.keyDisplayName("calendar") == "Kalender" && names.keyValueDisplayName(key: "calendar", value: "gregorian") == "Gregorianischer Kalender")
    }

    /// 40 cases: a display locale, the dialect setting, the capitalization and the length, an identifier.
    @Test func TestUldnDisplayContext() {
        var different: [String] = []
        let all = cases("locnmtst.cpp TestUldnDisplayContext")
        for one in all {
            let settings = one.function.split(separator: " ").map(String.init)
            let names = displayNames(one.display) {
                $0.dialectNames = settings[1] == "DIALECT_NAMES"
                $0.shortNames = settings[3] == "SHORT"
                $0.capitalization = ["MIDDLE_OF_SENTENCE": .middleOfSentence, "BEGINNING_OF_SENTENCE": .beginningOfSentence,
                                     "UI_LIST_OR_MENU": .uiListOrMenu, "STANDALONE": .standalone][settings[2]]!
            }
            // uldn_getContext gives the settings back.
            #expect(names.options.dialectNames == (settings[1] == "DIALECT_NAMES") && names.options.shortNames == (settings[3] == "SHORT"))
            let text = names.localeDisplayName(LocaleForm.bcp47(one.argument))
            if text != one.expected { different.append("\(one.display) \(one.function) \(one.argument): \(text ?? "nil"), expected \(one.expected)") }
        }
        #expect(different == [] && all.count == 40)
    }

    @Test func TestRootEtc() {
        let names = displayNames("en_US")
        #expect(names.localeDisplayName(icu: "@collation=phonebook") == "root (Phonebook Sort Order)")
        #expect(names.languageDisplayName("root") == "root" && names.languageDisplayName("en_GB") == "en_GB")
    }

    @Test func TestNumericRegionID() {
        #expect(displayNames("es_MX").regionDisplayName("019") == "América" && displayNames("en_AU").regionDisplayName("002") == "Africa")
    }

    /// VerifySubstitute of the C++ file: a code with no name is the code.
    func verifySubstitute(_ names: LocaleNamesFormatter) {
        #expect(names.options.substitute)
        #expect(names.regionDisplayName("wx") == "wx" && names.languageDisplayName("xy") == "xy" && names.scriptDisplayName("wxyz") == "wxyz")
        #expect(names.variantDisplayName("abc") == "abc" && names.keyDisplayName("efg") == "efg" && names.keyValueDisplayName(key: "ca", value: "ijk") == "ijk")
        let expected = ["xy": "xy", "en-wxyz": "Englisch (Wxyz)", "xy-wxyz": "xy (Wxyz)", "xy-Latn": "xy (Lateinisch)", "xy-wx": "xy (WX)", "en-wx": "Englisch (WX)",
                        "xy-US": "xy (Vereinigte Staaten)", "xy-wxyz-wx": "xy (Wxyz, WX)", "en-wxyz-wx": "Englisch (Wxyz, WX)", "xy-Latn-wx": "xy (Lateinisch, WX)",
                        "xy-wxyz-US": "xy (Wxyz, Vereinigte Staaten)", "en": "Englisch", "en-Latn": "Englisch (Lateinisch)", "en-US": "Englisch (Vereinigte Staaten)",
                        "en-Latn-US": "Englisch (Lateinisch, Vereinigte Staaten)"]
        for (identifier, name) in expected { #expect(names.localeDisplayName(identifier) == name) }
    }

    /// VerifyNoSubstitute of the C++ file: a code with no name has no name, and so has a locale with such a part.
    func verifyNoSubstitute(_ names: LocaleNamesFormatter) {
        #expect(!names.options.substitute)
        #expect(names.regionDisplayName("wx") == nil && names.languageDisplayName("xy") == nil && names.scriptDisplayName("wxyz") == nil)
        #expect(names.variantDisplayName("abc") == nil && names.keyDisplayName("efg") == nil && names.keyValueDisplayName(key: "ca", value: "ijk") == nil)
        for identifier in ["xy", "en-wxyz", "xy-wxyz", "xy-Latn", "xy-wx", "en-wx", "xy-US", "xy-wxyz-wx", "en-wxyz-wx", "xy-Latn-wx", "xy-wxyz-US"] {
            #expect(names.localeDisplayName(identifier) == nil)
        }
        let expected = ["en": "Englisch", "en-Latn": "Englisch (Lateinisch)", "en-US": "Englisch (Vereinigte Staaten)", "en-Latn-US": "Englisch (Lateinisch, Vereinigte Staaten)"]
        for (identifier, name) in expected { #expect(names.localeDisplayName(identifier) == name) }
    }

    @Test func TestSubstituteHandling() {
        verifySubstitute(displayNames("de_DE"))
        verifySubstitute(displayNames("de_DE") { $0.substitute = true })
        verifySubstitute(displayNames("de_DE") { $0.substitute = true; $0.dialectNames = true })
        verifyNoSubstitute(displayNames("de_DE") { $0.substitute = false })
        verifyNoSubstitute(displayNames("de_DE") { $0.substitute = false; $0.dialectNames = true })
    }
}

/// The display name tests of cintltst/cloctst.c.
@Suite struct LocaleCTestDisplayNames {


    /// The name of a region with brackets, alone and in the name of a locale (the cases of LocaleDisplayNames; those of
    /// the older functions uloc_getDisplay* are not applicable: icu4s does not have them, decision 52).
    @Test func TestDisplayNameBrackets() {
        #expect(wrong("cloctst.c TestDisplayNameBrackets") == [] && cases("cloctst.c TestDisplayNameBrackets").count == 10)
    }

    @Test func TestIllegalArgumentWhenNoDataWithNoSubstitute() {
        let names = displayNames("en") { $0.substitute = false }
        #expect(names.localeDisplayName(icu: "efg") == nil && names.languageDisplayName("zz") == nil && names.scriptDisplayName("Aaaa") == nil)
        #expect(names.regionDisplayName("KK") == nil && names.variantDisplayName("ZZ") == nil && names.keyDisplayName("zz") == nil)
        #expect(names.keyValueDisplayName(key: "ca", value: "zz") == nil)
    }





}

/// cloctst.c: display name tests found by the audit of 2026-11-19.
@Suite struct LocaleCTestDisplayNamesMore {



    /// LocaleDisplayNames with dialect names and short names, for old and new codes.
    @Test func TestUldnNameVariants() {
        enum Kind { case uldnLocale, uldnLanguage, ulocLocale, ulocLanguage }
        typealias Item = (String, Kind, String)
        let enStdLong: [Item] = [
            ("en_US", .uldnLocale, "English (United States)"), ("en", .uldnLanguage, "English"),
            ("en_US", .ulocLocale, "English (United States)"), ("en_US", .ulocLanguage, "English"), ("en", .ulocLanguage, "English"),
            ("fa_AF", .uldnLocale, "Persian (Afghanistan)"), ("prs", .uldnLocale, "Dari"), ("prs_AF", .uldnLocale, "Dari (Afghanistan)"),
            ("prs_TJ", .uldnLocale, "Dari (Tajikistan)"), ("prs", .uldnLanguage, "Dari"), ("prs", .ulocLanguage, "Dari"),
            ("ji", .uldnLocale, "Yiddish"), ("ji_US", .uldnLocale, "Yiddish (United States)"), ("ji", .uldnLanguage, "Yiddish"),
            ("ji_US", .ulocLocale, "Yiddish (United States)"), ("ji", .ulocLanguage, "Yiddish"),
            ("mo", .uldnLocale, "Romanian"), ("mo_MD", .uldnLocale, "Romanian (Moldova)"), ("mo", .uldnLanguage, "Romanian"),
            ("mo_MD", .ulocLocale, "Romanian (Moldova)"), ("mo", .ulocLanguage, "Romanian"),
        ]
        let enStdShort: [Item] = [("en_US", .uldnLocale, "English (US)"), ("en", .uldnLanguage, "English")]
        let enDiaLong: [Item] = [
            ("en_US", .uldnLocale, "American English"), ("fa_AF", .uldnLocale, "Dari"), ("prs", .uldnLocale, "Dari"),
            ("prs_AF", .uldnLocale, "Dari (Afghanistan)"), ("prs_TJ", .uldnLocale, "Dari (Tajikistan)"), ("prs", .uldnLanguage, "Dari"),
            ("mo", .uldnLocale, "Romanian"), ("mo", .uldnLanguage, "Romanian"),
        ]
        let enDiaShort: [Item] = [("en_US", .uldnLocale, "US English")]
        let roStdLong: [Item] = [
            ("mo", .uldnLocale, "română"), ("mo_MD", .uldnLocale, "română (Republica Moldova)"), ("mo", .uldnLanguage, "română"),
            ("mo_MD", .ulocLocale, "română (Republica Moldova)"), ("mo", .ulocLanguage, "română"),
        ]
        let yiStdLong: [Item] = [
            ("ji", .uldnLocale, "ייִדיש"), ("ji_US", .uldnLocale, "ייִדיש (פֿאַראייניגטע שטאַטן)"), ("ji", .uldnLanguage, "ייִדיש"),
            ("ji_US", .ulocLocale, "ייִדיש (פֿאַראייניגטע שטאַטן)"), ("ji", .ulocLanguage, "ייִדיש"),
        ]
        let zhDiaLong: [Item] = [
            ("ar_001", .uldnLocale, "现代标准阿拉伯语"), ("nl_BE", .uldnLocale, "弗拉芒语"), ("ro_MD", .uldnLocale, "摩尔多瓦语"),
            ("en_AU", .uldnLocale, "澳大利亚英语"), ("en_CA", .uldnLocale, "加拿大英语"), ("en_GB", .uldnLocale, "英国英语"),
            ("en_US", .uldnLocale, "美国英语"), ("es_419", .uldnLocale, "拉丁美洲西班牙语"), ("es_ES", .uldnLocale, "欧洲西班牙语"),
            ("es_MX", .uldnLocale, "墨西哥西班牙语"), ("fr_CA", .uldnLocale, "加拿大法语"), ("fr_CH", .uldnLocale, "瑞士法语"),
        ]
        let zhHantDiaLong: [Item] = [
            ("ar_001", .uldnLocale, "現代標準阿拉伯文"), ("nl_BE", .uldnLocale, "法蘭德斯文"), ("ro_MD", .uldnLocale, "摩爾多瓦文"),
            ("en_AU", .uldnLocale, "英文（澳洲）"), ("en_CA", .uldnLocale, "英文（加拿大）"), ("en_GB", .uldnLocale, "英文（英國）"),
            ("en_US", .uldnLocale, "英文（美國）"), ("es_419", .uldnLocale, "西班牙文（拉丁美洲）"), ("es_ES", .uldnLocale, "西班牙文（西班牙）"),
            ("es_MX", .uldnLocale, "西班牙文（墨西哥）"), ("fr_CA", .uldnLocale, "法文（加拿大）"), ("fr_CH", .uldnLocale, "法文（瑞士）"),
        ]
        let runs: [(String, Bool, Bool, [Item])] = [
            ("en", false, false, enStdLong), ("en", false, true, enStdShort), ("en", true, false, enDiaLong), ("en", true, true, enDiaShort),
            ("ro", false, false, roStdLong), ("yi", false, false, yiStdLong), ("zh", true, false, zhDiaLong), ("zh_Hant", true, false, zhHantDiaLong),
        ]
        var count = 0
        for (locale, dialect, short, items) in runs {
            let names = displayNames(locale) { $0.dialectNames = dialect; $0.shortNames = short }
            // The items of the older functions (uloc_getDisplayName, uloc_getDisplayLanguage) are not applicable: icu4s
            // does not have them (decision 52).
            for (code, kind, expected) in items where kind == .uldnLocale || kind == .uldnLanguage {
                let got: String?
                switch kind {
                case .uldnLocale: got = names.localeDisplayName(code.replacing("_", with: "-"))
                case .uldnLanguage: got = names.languageDisplayName(code)
                case .ulocLocale, .ulocLanguage: continue
                }
                #expect(got == expected, "\(locale) dialect \(dialect) short \(short) \(code) \(kind)")
                count += 1
            }
        }
        #expect(count == 54)
    }
}

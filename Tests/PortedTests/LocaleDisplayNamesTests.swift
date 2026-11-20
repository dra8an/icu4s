// ICU4C's tests of display names, in Swift: intltest/locnmtst.cpp (LocaleDisplayNames), the display name tests of
// intltest/loctest.cpp (Locale::getDisplayName and its parts) and of cintltst/cloctst.c (uloc_getDisplayName and
// its parts). A test has the name of the C++ test. The expected texts are those of the C and C++ files: the tables
// are taken out of them by Verification/locale_display_test_cases.py (Tests/Golden/locale-display-tests.tsv).

import Foundation
import Testing
@testable import ICU4S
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
    let identifier = locale.replacing("_", with: "-")
    var names = full.localeDisplayNames.names(options, inLocaleIdentifier: identifier)
    names.currencyName = { full.currencyFormat.displayName(ofCurrencyCode: $0, inLocaleIdentifier: identifier) }
    return names
}

/// The cases of one test: the display locale, the function, the argument, the expected text.
private func cases(_ test: String) -> [(display: String, function: String, argument: String, expected: String)] {
    golden("locale-display-tests.tsv").compactMap { line in
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return fields.count == 5 && fields[0] == test ? (fields[1], fields[2], fields[3], fields[4]) : nil
    }
}

/// One function of the older set, as a case names it.
private func older(_ names: LocaleNamesFormatter, _ function: String, _ argument: String) -> String? {
    switch function {
    case "uname": return names.displayName(ofLocaleIdentifier: argument)
    case "ulanguage": return names.displayLanguage(ofLocaleIdentifier: argument)
    case "uscript": return names.displayScript(ofLocaleIdentifier: argument)
    case "ucountry": return names.displayRegion(ofLocaleIdentifier: argument)
    case "uvariant": return names.displayVariant(ofLocaleIdentifier: argument)
    case "ukeyword": return names.displayKeyword(argument)
    case "region": return names.regionDisplayName(argument)
    case "locale": return names.localeDisplayName(argument)
    default:
        precondition(function.hasPrefix("uvalue "))
        return names.displayKeywordValue(ofLocaleIdentifier: argument, keyword: String(function.dropFirst(7)))
    }
}

/// The cases of a test that are not as ICU4C's file says: "display function argument: text".
private func wrong(_ test: String) -> [String] {
    cases(test).compactMap { one in
        let text = older(displayNames(one.display), one.function, one.argument)
        return text == one.expected ? nil : "\(one.display) \(one.function) \(one.argument): \(text ?? "nil"), expected \(one.expected)"
    }
}

/// intltest/locnmtst.cpp
@Suite struct LocaleDisplayNamesTests {
    @Test func TestCreate() {
        #expect(displayNames("de_DE").localeDisplayName("de_DE") == "Deutsch (Deutschland)")
    }

    @Test func TestCreateDialect() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName("en_GB") == "British English")
    }

    /// Also TestUldnWithKeywordsAndEverything: the same case through the C functions.
    @Test func TestWithKeywordsAndEverything() {
        #expect(displayNames("en_US").localeDisplayName("en_Hant_US_VALLEY@calendar=gregorian;collation=phonebook")
                == "English (Traditional, United States, VALLEY, Gregorian Calendar, Phonebook Sort Order)")
    }

    @Test func TestCurrencyKeyword() {
        #expect(displayNames("en_US").localeDisplayName("ja@currency=JPY") == "Japanese (Japanese Yen)")
    }

    @Test func TestUnknownCurrencyKeyword() {
        #expect(displayNames("en_US").localeDisplayName("de@currency=XYZ") == "German (Currency: XYZ)")
    }

    @Test func TestUntranslatedKeywords() {
        #expect(displayNames("en_US").localeDisplayName("de@foo=bar") == "German (foo=bar)")
    }

    @Test func TestPrivateUse() {
        #expect(displayNames("en_US").localeDisplayName("de@x=foobar") == "German (Private-Use: foobar)")
    }

    /// The C functions give the same names. (Not here: the default locale of a process, which this library does not have.)
    @Test func TestUldnOpen() {
        #expect(displayNames("de_DE").localeDisplayName("de_DE") == "Deutsch (Deutschland)")
    }

    @Test func TestUldnOpenDialect() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName("en_GB") == "British English")
    }

    /// An identifier that is not one has no name.
    @Test func TestUldnWithGarbage() {
        #expect(displayNames("en_US") { $0.dialectNames = true }.localeDisplayName("english (United States) [w") == nil)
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
            let text = names.localeDisplayName(one.argument)
            if text != one.expected { different.append("\(one.display) \(one.function) \(one.argument): \(text ?? "nil"), expected \(one.expected)") }
        }
        #expect(different == [] && all.count == 40)
    }

    @Test func TestRootEtc() {
        let names = displayNames("en_US")
        #expect(names.localeDisplayName("@collation=phonebook") == "root (Phonebook Sort Order)")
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

/// The display name tests of intltest/loctest.cpp.
@Suite struct LocaleTestDisplayNames {
    /// 8 locales in English, French, Catalan and Greek: the names of the language, the script, the region, the
    /// variant and the locale. (Not here: the names in the default locale of the process.)
    @Test func TestDisplayNames() {
        #expect(wrong("loctest.cpp TestDisplayNames") == [] && cases("loctest.cpp TestDisplayNames").count == 160)
        #expect(displayNames("en_US").displayRegion(ofLocaleIdentifier: "fr_FR") != "" && displayNames("en_US").displayScript(ofLocaleIdentifier: "zh_Hant") != "")
    }

    @Test func TestSimpleDisplayNames() {
        let names = displayNames("en_US")
        for (code, name) in zip(["he", "id", "iu", "ug", "yi", "za"], ["Hebrew", "Indonesian", "Inuktitut", "Uyghur", "Yiddish", "Zhuang"]) {
            #expect(names.displayLanguage(ofLocaleIdentifier: code) == name)
        }
    }
}

/// The display name tests of cintltst/cloctst.c.
@Suite struct LocaleCTestDisplayNames {
    /// 9 locales in 4 languages; a language with no name; a locale with 2 keywords; a pattern that is not the
    /// default one. (Not here: the sizes of the buffers of the C functions.)
    @Test func TestDisplayNames() {
        #expect(wrong("cloctst.c TestDisplayNames") == [] && cases("cloctst.c TestDisplayNames").count == 185)
        // An unknown language is its code; a name with one unknown part is still a name.
        #expect(displayNames("rr").displayLanguage(ofLocaleIdentifier: "qq") == "qq")
        #expect(displayNames("en_US").displayName(ofLocaleIdentifier: "qq_US_POSIX") == "qq (United States, Computer)")
    }

    @Test func TestGetDisplayScriptPreFlighting21160() {
        #expect(displayNames("de").displayScript(ofLocaleIdentifier: "und-Latn") == "Lateinisch")
    }

    /// The name of a region with brackets, alone and in the name of a locale, with both sets of functions.
    @Test func TestDisplayNameBrackets() {
        #expect(wrong("cloctst.c TestDisplayNameBrackets") == [] && cases("cloctst.c TestDisplayNameBrackets").count == 20)
    }

    @Test func TestIllegalArgumentWhenNoDataWithNoSubstitute() {
        let names = displayNames("en") { $0.substitute = false }
        #expect(names.localeDisplayName("efg") == nil && names.languageDisplayName("zz") == nil && names.scriptDisplayName("Aaaa") == nil)
        #expect(names.regionDisplayName("KK") == nil && names.variantDisplayName("ZZ") == nil && names.keyDisplayName("zz") == nil)
        #expect(names.keyValueDisplayName(key: "ca", value: "zz") == nil)
    }

    @Test func TestSimpleDisplayNames() {
        let codes = ["he", "id", "iu", "ug", "yi", "za", "419"], expected = ["Hebrew", "Indonesian", "Inuktitut", "Uyghur", "Yiddish", "Zhuang", "419"]
        for index in 0..<7 {
            #expect(displayNames(index == 6 ? "zh_Hant" : "en_US").displayLanguage(ofLocaleIdentifier: codes[index]) == expected[index])
        }
    }

    @Test func TestDisplayKeywords() {
        #expect(wrong("cloctst.c TestDisplayKeywords") == [] && cases("cloctst.c TestDisplayKeywords").count == 3)
    }

    @Test func TestDisplayKeywordValues() {
        #expect(wrong("cloctst.c TestDisplayKeywordValues") == [] && cases("cloctst.c TestDisplayKeywordValues").count == 12)
    }

    /// A language with no name is its code. (ICU4C also says so with a warning; here the caller compares.)
    @Test func TestDisplayNameWarning() {
        #expect(displayNames("kl").displayLanguage(ofLocaleIdentifier: "qqq") == "qqq")
    }

    /// An old identifier ("iw_IL", "en_BU") has the names of the new one, in every locale.
    @Test func TestDisplayName() {
        let pairs = cases("cloctst.c TestDisplayName")
        var different: [String] = []
        for locale in full.data.locales.locales {
            let names = full.localeDisplayNames.names(inLocaleIdentifier: locale)
            for pair in pairs {
                let old = String(pair.function.dropFirst(5)), new = pair.argument
                guard let parts = LocaleParts(new) else { continue }
                // As the C test: where the locale has a name for the new code.
                if let newRegion = names.displayRegion(ofLocaleIdentifier: new), newRegion.unicodeScalars.count != parts.region.unicodeScalars.count,
                   names.displayRegion(ofLocaleIdentifier: old) != newRegion {
                    different.append("\(locale) region \(old)")
                }
                if let newLanguage = names.displayLanguage(ofLocaleIdentifier: new), newLanguage.unicodeScalars.count != parts.language.unicodeScalars.count,
                   names.displayLanguage(ofLocaleIdentifier: old) != newLanguage {
                    different.append("\(locale) language \(old)")
                }
            }
        }
        #expect(different == [] && pairs.count == 12)
    }
}

/// cloctst.c: display name tests found by the audit of 2026-11-19.
@Suite struct LocaleCTestDisplayNamesMore {
    /// Variants of any length and with empty parts, in the name of a locale and alone.
    @Test func TestVariantParsing() {
        let custom = "en_US_De Anza_Cupertino_California_United States_Earth"
        #expect(displayNames("en_US").displayVariant(ofLocaleIdentifier: custom) == "DE ANZA_CUPERTINO_CALIFORNIA_UNITED STATES_EARTH")
        #expect(displayNames("en_US").displayName(ofLocaleIdentifier: custom) == "English (United States, DE ANZA_CUPERTINO_CALIFORNIA_UNITED STATES_EARTH)")
        // The display locale NULL of the C test is the default locale of ICU4C's test run, en_US.
        let names = displayNames("en_US")
        #expect(names.displayVariant(ofLocaleIdentifier: "fr_FR_foo") == "FOO")
        #expect(names.displayVariant(ofLocaleIdentifier: "fr_FR__foo") == "_FOO")
        #expect(names.displayVariant(ofLocaleIdentifier: "fr_FR_foo_") == "FOO_")
        #expect(names.displayVariant(ofLocaleIdentifier: "fr_FR__foo_") == "_FOO_")
    }

    @Test func TestBadLocaleIDs() {
        #expect(displayNames("en").displayName(ofLocaleIdentifier: "-9223372036854775808") == "Unknown language (9223372036854775808)")
    }

    /// ICU-21449: the name of the language of "/" in the locale "/" ends.
    @Test func TestBug21449InfiniteLoop() {
        _ = displayNames("/").displayLanguage(ofLocaleIdentifier: "/")
    }

    /// LocaleDisplayNames with dialect names and short names, and the older functions, for old and new codes.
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
            for (code, kind, expected) in items {
                let got: String?
                switch kind {
                case .uldnLocale: got = names.localeDisplayName(code.replacing("_", with: "-"))
                case .uldnLanguage: got = names.languageDisplayName(code)
                case .ulocLocale: got = displayNames(locale).displayName(ofLocaleIdentifier: code)
                case .ulocLanguage: got = displayNames(locale).displayLanguage(ofLocaleIdentifier: code)
                }
                #expect(got == expected, "\(locale) dialect \(dialect) short \(short) \(code) \(kind)")
                count += 1
            }
        }
        #expect(count == 66)
    }
}

// The display names of locales, languages, scripts and regions (the product DisplayNames).
// The values are those of ICU4C 80.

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
@testable import NumberingSystems

@Suite struct LocaleDisplayNamesTests {
    func names(_ locale: String = "en", _ change: (inout DisplayNameOptions) -> Void = { _ in }) -> LocaleNamesFormatter {
        var options = DisplayNameOptions()
        change(&options)
        return full.localeDisplayNames.names(options, inLocaleIdentifier: locale)
    }

    @Test func theNameOfALocale() {
        let english = names()
        #expect(english.localeDisplayName("zh-Hant-TW") == "Chinese (Traditional, Taiwan)" && english.localeDisplayName("sr-Latn-BA") == "Serbian (Latin, Bosnia & Herzegovina)")
        #expect(english.localeDisplayName("ca-ES-valencia") == "Catalan (Spain, Valencian)" && english.localeDisplayName("de") == "German")
        // ICU4C's form of an identifier is read too.
        #expect(english.localeDisplayName("zh_Hant_TW") == "Chinese (Traditional, Taiwan)")
        #expect(names("ja").localeDisplayName("zh-Hant-TW") == "中国語 (繁体字、台湾)" && names("de").localeDisplayName("en-US") == "Englisch (Vereinigte Staaten)")
    }

    @Test func dialectNamesAndShortNames() {
        let dialect = names { $0.dialectNames = true }
        #expect(dialect.localeDisplayName("en-GB") == "British English" && dialect.localeDisplayName("es-419") == "Latin American Spanish")
        // As CLDR and ICU4J, not ICU4C 80 (the user, 2026-11-24, group D point 50b): with a script and a region, the name
        // of language and script counts when there is none of all 3 parts.
        #expect(dialect.localeDisplayName("zh-Hant-TW") == "Traditional Chinese (Taiwan)")
        let short = names { $0.shortNames = true }
        #expect(short.localeDisplayName("en-GB") == "English (UK)" && short.localeDisplayName("en-US") == "English (US)")
        #expect(short.regionDisplayName("US") == "US" && names().regionDisplayName("US") == "United States")
    }

    @Test func theKeywordsOfALocale() {
        let english = names()
        #expect(english.localeDisplayName("en-u-ca-japanese-nu-arab") == "English (Japanese Calendar, Arabic-Indic Digits)")
        #expect(english.localeDisplayName("en@calendar=japanese;numbers=arab") == "English (Japanese Calendar, Arabic-Indic Digits)")
        #expect(english.localeDisplayName("ja-JP-x-private") == "Japanese (Japan, Private-Use: private)")
        // The name of a currency comes from the caller: the data of currencies is another kind.
        #expect(english.localeDisplayName("en_US@currency=EUR") == "English (United States, Currency: EUR)")
        var withCurrencies = english
        withCurrencies.currencyName = { full.currencyFormat.displayName(ofCurrencyCode: $0, inLocaleIdentifier: "en") }
        #expect(withCurrencies.localeDisplayName("en_US@currency=EUR") == "English (United States, Euro)" && withCurrencies.localeDisplayName("en-u-cu-usd") == "English (US Dollar)")
    }

    @Test func theNamesOfTheParts() {
        let german = names("de")
        #expect(german.languageDisplayName("fr") == "Französisch" && german.languageDisplayName("sh") == "Serbo-Kroatisch")
        #expect(german.scriptDisplayName("Latn") == "Lateinisch" && german.regionDisplayName("419") == "Lateinamerika" && german.regionDisplayName("JP") == "Japan")
        #expect(german.variantDisplayName("VALENCIA") == "Valencianisch" && german.keyDisplayName("calendar") == "Kalender")
        #expect(german.keyValueDisplayName(key: "calendar", value: "gregorian") == "Gregorianischer Kalender")
        // As in ICU4C, a code has one form: "us" and "latn" have no name.
        #expect(german.regionDisplayName("us") == "us" && german.scriptDisplayName("latn") == "latn")
    }

    @Test func oldCodes() {
        let english = names()
        // An old code of a language or a region has the name of the code in its place.
        #expect(english.languageDisplayName("iw") == "Hebrew" && english.languageDisplayName("in") == "Indonesian")
        #expect(english.localeDisplayName("sr-YU") == "Serbian (Serbia)" && english.localeDisplayName("en-RH") == "English (Zimbabwe)")
    }

    @Test func aCodeWithNoName() {
        #expect(names().languageDisplayName("zz") == "zz" && names().regionDisplayName("QQ") == "QQ" && names().localeDisplayName("zz-QQ") == "zz (QQ)")
        let strict = names { $0.substitute = false }
        #expect(strict.languageDisplayName("zz") == nil && strict.regionDisplayName("QQ") == nil && strict.localeDisplayName("zz-QQ") == nil)
        #expect(strict.localeDisplayName("de-DE") == "German (Germany)")
    }

    @Test func aCapitalLetterForTheContext() {
        // Czech names of languages have a small letter; in a menu and at the start of a sentence a capital.
        #expect(names("cs").languageDisplayName("de") == "němčina")
        #expect(names("cs") { $0.capitalization = .uiListOrMenu }.languageDisplayName("de") == "Němčina")
        #expect(names("cs") { $0.capitalization = .beginningOfSentence }.languageDisplayName("de") == "Němčina")
        #expect(names("cs") { $0.capitalization = .middleOfSentence }.languageDisplayName("de") == "němčina")
    }

    /// The parts of an identifier, as ICU4C's Locale has them (the same identifiers are compared with ICU4C in againstICU4C).
    @Test func thePartsOfAnIdentifier() {
        func parts(_ identifier: String) -> [String]? {
            let names = ["7/ca": "calendar", "8/ca/gregory": "gregorian", "7/kn": "colNumeric", "9/eng": "en", "10/USA": "US"]
            guard let found = LocaleParts(identifier, legacy: { group, name in names["\(group)/\(name)"] }) else { return nil }
            return [found.language, found.script, found.region, found.variant] + found.keywords.map { "\($0.key)=\($0.value)" }
        }
        #expect(parts("zh-hant-tw") == ["zh", "Hant", "TW", ""] && parts("de_DE_1901") == ["de", "", "DE", "1901"] && parts("es-419") == ["es", "", "419", ""])
        #expect(parts("root") == ["", "", "", ""] && parts("und-Latn") == ["", "Latn", "", ""] && parts("sl-rozaj-biske") == ["sl", "", "", "ROZAJ_BISKE"])
        #expect(parts("de__PHONEBOOK") == ["de", "", "", "PHONEBOOK"] && parts("eng-USA") == ["en", "", "US", ""] && parts("en-wx") == ["en", "", "WX", ""])
        // A language tag with extensions; ICU4C's own form of keywords.
        #expect(parts("en-u-nu-thai-ca-gregory") == ["en", "", "", "", "calendar=gregorian", "nu=thai"])
        #expect(parts("en-u-kn") == ["en", "", "", "", "colnumeric=yes"] && parts("en-u-va-posix") == ["en", "", "", "POSIX"])
        #expect(parts("en-t-hi-x-a-b") == ["en", "", "", "", "t=hi", "x=a-b"] && parts("en-u-foo-bar-ca-gregory") == ["en", "", "", "", "attribute=bar-foo", "calendar=gregorian"])
        #expect(parts("en_US@Numbers=thai;calendar = buddhist") == ["en", "", "US", "", "calendar=buddhist", "numbers=thai"])
        // Old forms.
        #expect(parts("x-private") == ["", "", "", "", "x=private"] && parts("x_private") == ["x-private", "", "", ""] && parts("i-klingon") == ["tlh", "", "", ""])
        #expect(parts("en_US.UTF-8") == ["en", "", "US", ""] && parts("en_US.UTF_8") == ["en", "", "", "US.UTF_8"] && parts("en@FOO") == ["en", "", "", ""])
        // What ICU4C does not take.
        #expect(parts("en@=b") == nil && parts("abcdefghijkl") == nil && parts("english (United States) [w") == nil)
    }

    /// The values for one kind of names: the same names as the value for all 4 kinds gives.
    @Test func oneKindOfNames() {
        var short = DisplayNameOptions()
        short.shortNames = true
        for locale in ["en", "de", "cs", "ja", "pt-PT"] {
            for options in [DisplayNameOptions(), short] {
                let all = full.localeDisplayNames.names(options, inLocaleIdentifier: locale)
                let languages = full.languageNames.names(options, inLocaleIdentifier: locale), scripts = full.scriptNames.names(options, inLocaleIdentifier: locale)
                let regions = full.regions.regionNames(options, inLocaleIdentifier: locale)
                for code in ["de", "en", "zh", "iw", "zz"] { #expect(languages[code] == all.languageDisplayName(code)) }
                for code in ["Latn", "Hant", "Cyrl", "Xxxx"] { #expect(scripts[code] == all.scriptDisplayName(code)) }
                for code in ["US", "GB", "HK", "419", "YU", "QQ"] { #expect(regions[code] == all.regionDisplayName(code)) }
                #expect(languages.isComplete && scripts.isComplete && regions.isComplete && all.isComplete)
            }
        }
        var menu = DisplayNameOptions()
        menu.capitalization = .uiListOrMenu
        #expect(full.languageNames.names(menu, inLocaleIdentifier: "cs")["de"] == "Němčina")
    }

    /// Data for 2 locales: their names are those of the full data; another locale has the names of root, and says so.
    @Test func cutData() throws {
        let two = ["de", "ja"]
        let request = CutRequest(locales: two)
        let cut = try LoadedData(full.data.cut(["names/languages": request, "names/scripts": request, "names/regions": request, "names/locales": request]).data)
        for locale in two {
            let all = full.localeDisplayNames.names(inLocaleIdentifier: locale), some = cut.localeDisplayNames.names(inLocaleIdentifier: locale)
            #expect(some.isComplete)
            for identifier in ["en-US", "zh-Hant-TW", "sr-Latn-BA", "ca-ES-valencia", "en-u-ca-japanese", "fr-CA"] {
                #expect(some.localeDisplayName(identifier) == all.localeDisplayName(identifier))
            }
        }
        let other = cut.localeDisplayNames.names(inLocaleIdentifier: "fr")
        #expect(!other.isComplete && other.localeDisplayName("en-US") == "en (US)")
    }

    /// ICU4C 80: each 6th of 2,726 items and the identifiers with special parts, with 8 settings, and the older
    /// functions (uloc_getDisplayName and its parts) for these identifiers, in 5 locales.
    @Test func againstICU4C() {
        var sets: [String: LocaleNamesFormatter] = [:]
        var same = 0, different: [String] = []
        var dialectDiffers = 0
        for line in golden("locale-names-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = fields[0] + "\t" + fields[1]
            if sets[key] == nil {
                var options = DisplayNameOptions()
                switch fields[1] {
                case "dialect": options.dialectNames = true
                case "short": options.shortNames = true
                case "dialect-short": (options.dialectNames, options.shortNames) = (true, true)
                case "nosub": options.substitute = false
                case "menu": options.capitalization = .uiListOrMenu
                case "alone": options.capitalization = .standalone
                case "sentence": options.capitalization = .beginningOfSentence
                default: break
                }
                var names = full.localeDisplayNames.names(options, inLocaleIdentifier: fields[0])
                let locale = fields[0]
                names.currencyName = { full.currencyFormat.displayName(ofCurrencyCode: $0, inLocaleIdentifier: locale) }
                sets[key] = names
            }
            let names = sets[key]!
            let item = fields[2].split(separator: " ", maxSplits: fields[2].hasPrefix("keyvalue ") || fields[2].hasPrefix("uvalue ") ? 2 : 1,
                                       omittingEmptySubsequences: false).map(String.init)
            let text: String?
            switch item[0] {
            case "uname": text = names.displayName(ofLocaleIdentifier: item[1])
            case "ulanguage": text = names.displayLanguage(ofLocaleIdentifier: item[1])
            case "uscript": text = names.displayScript(ofLocaleIdentifier: item[1])
            case "ucountry": text = names.displayRegion(ofLocaleIdentifier: item[1])
            case "uvariant": text = names.displayVariant(ofLocaleIdentifier: item[1])
            case "ukeyword": text = names.displayKeyword(item[1])
            case "uvalue": text = names.displayKeywordValue(ofLocaleIdentifier: item[2], keyword: item[1])
            case "locale": text = names.localeDisplayName(item[1])
            case "language": text = names.languageDisplayName(item[1])
            case "script": text = names.scriptDisplayName(item[1])
            case "region": text = names.regionDisplayName(item[1])
            case "variant": text = names.variantDisplayName(item[1])
            case "key": text = names.keyDisplayName(item[1])
            default: text = names.keyValueDisplayName(key: item[1], value: item[2])
            }
            // The known difference (group D point 50b): ICU4C's dialect name of a locale with a script and a region
            // ("Chinese (Traditional, Taiwan)"; icu4s: "Traditional Chinese (Taiwan)").
            let subtags = item.count > 1 ? item[1].split(whereSeparator: { $0 == "_" || $0 == "-" }) : []
            let dialectWithScriptAndRegion = fields[1].hasPrefix("dialect") && item[0] == "locale" && subtags.count >= 3
                && subtags[1].count == 4 && subtags[1].allSatisfy(\.isLetter)
            if (text ?? "NULL") == fields[3] { same += 1 }
            else if dialectWithScriptAndRegion { dialectDiffers += 1 }
            else if different.count < 5 { different.append("\(line): \(text ?? "NULL")") }
        }
        #expect(different == [])
        #expect(same + dialectDiffers == 45_795, "\(same) + \(dialectDiffers)")
    }
}

/// The older functions of ICU4C (uloc_getDisplayName and its parts).
@Suite struct OlderLocaleDisplayNamesTests {
    @Test func theOlderFunctions() {
        let english = full.localeDisplayNames.names(inLocaleIdentifier: "en")
        #expect(english.displayName(ofLocaleIdentifier: "zh-Hans-CN") == "Chinese (Simplified, China)")
        // A script alone has its stand-alone name.
        #expect(english.displayScript(ofLocaleIdentifier: "zh-Hans-CN") == "Simplified Han" && english.displayLanguage(ofLocaleIdentifier: "zh-Hans-CN") == "Chinese")
        #expect(english.displayRegion(ofLocaleIdentifier: "zh-Hans-CN") == "China" && english.displayVariant(ofLocaleIdentifier: "no_NO_NY") == "NY")
        #expect(english.displayRegion(ofLocaleIdentifier: "it") == "" && english.displayScript(ofLocaleIdentifier: "it") == "")
        // A keyword is "key=value" here.
        #expect(english.displayName(ofLocaleIdentifier: "en@calendar=gregorian") == "English (Calendar=Gregorian Calendar)")
        #expect(english.displayKeyword("calendar") == "Calendar" && english.displayKeywordValue(ofLocaleIdentifier: "en@calendar=gregorian", keyword: "calendar") == "Gregorian Calendar")
        #expect(english.displayKeywordValue(ofLocaleIdentifier: "en", keyword: "calendar") == "")
        // A code with no name is the code; what ICU4C does not take has no name.
        #expect(english.displayName(ofLocaleIdentifier: "xx_YY") == "xx (YY)" && english.displayName(ofLocaleIdentifier: "en@=b") == nil)
    }
}

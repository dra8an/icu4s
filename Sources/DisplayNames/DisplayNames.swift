// The display names of languages, of scripts and of regions: "German", "Latin", "Japan". As the functions for one
// code of ICU4C's LocaleDisplayNames (common/locdspnm.cpp). The names are data of the kinds names/languages,
// names/scripts and names/regions (DataBuild/kind_display_names.py, kind_regions.py).
//
// An app that shows a list of languages has this product and the names of languages in its data, and no more.
// The name of a whole locale ("Chinese (Traditional, Taiwan)") is the product LocaleNames.

import CData
import Core

/// Where a name is shown: it decides whether its first letter becomes a capital. The names are those of ICU4C.
public enum DisplayNameCapitalization: Sendable {
    /// As the data has the name. The default.
    case none
    /// At the start of a sentence: with a capital letter.
    case beginningOfSentence
    /// Inside a sentence: as the locale writes the name there (lowercase in many languages).
    case middleOfSentence
    /// In a list or a menu: a capital where the locale wants one there.
    case uiListOrMenu
    /// Alone, as a label: a capital where the locale wants one there.
    case standalone
}

/// The settings of display names. The defaults are those of ICU4C.
public struct DisplayNameOptions: Sendable {
    /// A name of its own for a language with a script or a region, where the locale has one: "British English"
    /// for en-GB, and not "English (United Kingdom)". For the name of a locale (the product LocaleNames).
    public var dialectNames = false
    /// The short form of a name, where the locale has one: "US" for the United States.
    public var shortNames = false
    /// Where the name is shown, for its first letter; as the data has it by default.
    public var capitalization = DisplayNameCapitalization.none
    /// For a code with no name: the code itself (true), or no name (false).
    public var substitute = true

    /// The defaults of ICU4C.
    public init() {}
}

/// The names of one kind in one locale.
package final class NameSource: Sendable {
    package let table: TableReader, start: Int?, requested: String, isComplete: Bool

    package init(_ table: TableReader, kind: String, locale: String) {
        let place = LocaleStart(table: table, kind: kind, identifier: locale)
        (self.table, start, requested, isComplete) = (table, place.start, place.requested, place.isComplete)
    }

    package func text(_ key: Int) -> String? { table.find(from: start, key: key).map { table.string($0.reference) } }

    /// A context transform: true when the locale or one of its parents asks for a capital letter (ICU4C reads
    /// every level, and a level that says "no change" does not take it back).
    package func capital(_ key: Int) -> Bool {
        var step = start
        while let level = step {
            if let reference = table.reference(locale: level, key: key), table.string(reference) == "titlecase-firstword" { return true }
            step = table.parent(level)
        }
        return false
    }
}

/// The names of languages, scripts and regions in one locale, with settings: what the public values are made of.
/// Read-only state in a final class with lets, so that the public values are one reference and have no copy code of
/// their own (as a struct of 9 fields it cost every app with DisplayNames 2,784 bytes of copy code; 2026-12-10).
package final class CodeNameLookup: Sendable {
    package let options: DisplayNameOptions
    /// The kinds of names that the value has.
    package let languages: NameSource?, scripts: NameSource?, regions: NameSource?
    /// A capital in the context of the settings: for languages, for scripts, for regions.
    package let capitalize: (languages: Bool, scripts: Bool, regions: Bool)
    /// The language of the locale of the names, for its rules of capital letters.
    package let language: String
    /// Another form of a code of a language that has no name ("en-GB" as "en_GB"). The product LocaleNames
    /// gives the one of ICU4C; without it, a simple one.
    package let canonical: (@Sendable (String) -> String?)?

    package init(languages: TableReader? = nil, scripts: TableReader? = nil, regions: TableReader? = nil, locale: String, options: DisplayNameOptions,
                 canonical: (@Sendable (String) -> String?)? = nil) {
        self.options = options
        self.canonical = canonical
        let languages = languages.map { NameSource($0, kind: "names/languages", locale: locale) }
        let scripts = scripts.map { NameSource($0, kind: "names/scripts", locale: locale) }
        let regions = regions.map { NameSource($0, kind: "names/regions", locale: locale) }
        (self.languages, self.scripts, self.regions) = (languages, scripts, regions)
        language = String(locale.prefix(while: { $0 != "-" && $0 != "_" && $0 != "@" })).lowercased()
        // The context transforms. Each is in the kind of the names that it is for.
        let place = options.capitalization == .uiListOrMenu ? 0 : options.capitalization == .standalone ? 1 : nil
        capitalize = place.map { place in
            (languages?.capital(14 << 28 | place) ?? false, scripts?.capital(14 << 28 | place) ?? false, regions?.capital(15 << 11 | place) ?? false)
        } ?? (false, false, false)
    }

    /// The number of a code in a key (the same as name_number28 of DataBuild/tables.py).
    package static func number(_ name: String) -> Int {
        let value = TableReader.fnv1a(name)
        return Int((value ^ (value >> 28)) & 0xFFF_FFFF)
    }

    package func languageName(_ code: String, form: Int) -> String? {
        languages?.text(form << 28 | CodeNameLookup.number(code))
    }

    /// adjustForUsageAndContext of ICU4C: a capital first letter, for the context. `capital`: the locale wants one
    /// for names of this kind in the context of the settings.
    package func adjusted(_ text: String, capital: Bool) -> String {
        guard let first = text.unicodeScalars.first, first.properties.isLowercase,
              options.capitalization == .beginningOfSentence || capital else { return text }
        // When the first letter is lowercase, ICU4C titlecases the start of each sentence (u_strToTitle with a sentence
        // break iterator): also the letter after a sentence terminal that is not a full stop ("?", "!", the Myanmar "၊"
        // that shn writes between the parts) and spaces ("sh (…၊ measure=metric)" is "Sh (…၊ Measure=metric)"). A full
        // stop ends a sentence only before a capital letter (Unicode's rules SB6-8), so it never starts one here. Closing
        // marks after the terminal are not looked at: no name of CLDR has them there. Found 2026-11-25 by the name
        // monkey in every display locale.
        var result = String.UnicodeScalarView()
        var atStart = true, afterTerminal = false, dutchI = false
        for scalar in text.unicodeScalars {
            let properties = scalar.properties
            if afterTerminal && !properties.isWhitespace { (atStart, afterTerminal) = (true, false) }
            if dutchI && scalar == "j" {
                result.append("J")
            } else if atStart && properties.isLowercase {
                // The rules of the locale: the Turkish and Azerbaijani i, the Dutch ij.
                if scalar == "i" && (language == "tr" || language == "az") {
                    result.append("\u{130}")
                } else {
                    result.append(contentsOf: properties.titlecaseMapping.unicodeScalars)
                }
                (atStart, dutchI) = (false, scalar == "i" && language == "nl")
                continue
            } else {
                result.append(scalar)
            }
            (atStart, dutchI) = (false, false)
            if properties.isSentenceTerminal && scalar != "." { afterTerminal = true }
        }
        return String(result)
    }

    /// "en-GB" as "en_GB", "zh-hant" as "zh_Hant": the usual form of a code with more parts.
    static func usualForm(_ code: String) -> String? {
        let parts = code.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count > 1, parts.allSatisfy({ !$0.isEmpty && $0.utf8.count <= 8 }) else { return nil }
        return parts.enumerated().map { index, part in
            index == 0 ? part.lowercased() : part.utf8.count == 4 ? part.prefix(1).uppercased() + part.dropFirst().lowercased() : part.uppercased()
        }.joined(separator: "_")
    }

    /// localeIdName of ICU4C: the name of a language code, or of a code with more parts ("en_GB") as a dialect.
    package func localeIdName(_ code: String, substitute: Bool) -> String? {
        if options.shortNames, let found = languageName(code, form: 1) { return found }
        if let found = languageName(code, form: 0) { return found }
        // An old code that ICU4C's code knows (uloc_getCurrentLanguageID): the name of the code in its place.
        if let current = CodeNameLookup.current(code, CodeNameLookup.oldLanguages), let found = languageName(current, form: 0) { return found }
        // (Locale::createCanonical of ICU4C. Of what it does, 2 things are here: the old codes of CLDR, and the
        // form of the identifier, "en-GB" as "en_GB".)
        if !code.contains("_"), let other = languageName(code, form: 15) ?? (canonical ?? CodeNameLookup.usualForm)(code), other != code {
            if options.shortNames, let found = languageName(other, form: 1) { return found }
            if let found = languageName(other, form: 0) { return found }
        }
        return substitute ? code : nil
    }

    package func languageDisplayName(_ code: String) -> String? {
        if code == "root" || code.contains("_") { return code }
        return localeIdName(code, substitute: options.substitute).map { adjusted($0, capital: capitalize.languages) }
    }

    /// The key of a script. "Latn": a capital and 3 small letters. As in ICU4C, a code in another form has no name.
    package static func scriptKey(_ code: String) -> Int? {
        let bytes = Array(code.utf8)
        guard bytes.count == 4, bytes[0] >= 65 && bytes[0] <= 90, bytes.dropFirst().allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return nil }
        return bytes.reduce(0) { $0 * 26 + Int($1 & 0xDF) - 65 }
    }

    /// The key of a region: 2 capital letters or 3 digits. As in ICU4C, a code in small letters has no name.
    package static func regionKey(_ code: String) -> Int? {
        let bytes = Array(code.utf8)
        if bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) { return (Int(bytes[0]) - 65) * 26 + Int(bytes[1]) - 65 }
        if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) { return 676 + bytes.reduce(0) { $0 * 10 + Int($1) - 48 } }
        return nil
    }

    package func scriptName(_ code: String) -> String? {
        let key = CodeNameLookup.scriptKey(code)
        func find(_ form: Int) -> String? { key.flatMap { scripts?.text(form << 28 | $0) } }
        if options.shortNames, let found = find(1) { return found }
        return find(0) ?? (options.substitute ? code : nil)
    }

    package func scriptDisplayName(_ code: String) -> String? {
        scriptName(code).map { adjusted($0, capital: capitalize.scripts) }
    }

    package func regionName(_ code: String) -> String? {
        let key = CodeNameLookup.regionKey(code)
        func find(_ form: Int, _ key: Int?) -> String? { key.flatMap { regions?.text(form << 11 | $0) } }
        if options.shortNames, let found = find(1, key) { return found }
        if let found = find(0, key) { return found }
        // An old code that ICU4C's code knows (uloc_getCurrentCountryID): the name of the code in its place.
        if let current = CodeNameLookup.current(code, CodeNameLookup.oldRegions), let found = find(0, CodeNameLookup.regionKey(current)) { return found }
        return options.substitute ? code : nil
    }

    package func regionDisplayName(_ code: String) -> String? {
        regionName(code).map { adjusted($0, capital: capitalize.regions) }
    }

    /// The old codes that ICU4C has in its code (uloc.cpp), each followed by the code in its place: "in" is "id", "AN"
    /// is "CW". As text, not a dictionary: a dictionary cost about 1.9 KB of code and data (2026-12-10).
    package static let oldLanguages: StaticString = "inidiwhejiyijwjvmoro"
    package static let oldRegions: StaticString = "ANCWBUMMCSRSDDDEDYBJFXFRHVBFNHVURHZWSURUTPTLUKGBVDVNYDYEYURSZRCD"

    /// The code in place of an old code of 2 letters, from `oldLanguages` or `oldRegions`; nil when the code is not old.
    package static func current(_ code: String, _ pairs: StaticString) -> String? {
        let utf8 = code.utf8
        guard utf8.count == 2, let first = utf8.first, let second = utf8.last else { return nil }
        let table = UnsafeBufferPointer(start: pairs.utf8Start, count: pairs.utf8CodeUnitCount)
        var index = 0
        while index + 4 <= table.count {
            if table[index] == first && table[index + 1] == second { return String(decoding: table[index + 2 ..< index + 4], as: UTF8.self) }
            index += 4
        }
        return nil
    }
}

// The public values: one type for each kind of code, as ICU4X's LanguageDisplayNames, ScriptDisplayNames and
// RegionDisplayNames (the user, 2026-12-10: the names in place of `CodeNames(languages:)`, `(scripts:)`, `(regions:)`).
// RegionDisplayNames is the one API for the names of regions: Core's `LocalizedNames` was deleted (the user, 2026-12-10).

/// The names of languages in one locale: "German" for "de", "British English" for "en-GB" with dialect names.
public struct LanguageDisplayNames: Sendable {
    let lookup: CodeNameLookup

    /// The settings of the names.
    public var options: DisplayNameOptions { lookup.options }
    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { lookup.languages!.requested }
    /// True when the data has all that the full data has for the locale.
    package var isComplete: Bool { lookup.languages!.isComplete }

    /// The name of a language code, or of a code with more parts ("en_GB"); for a code with no name: the code, or
    /// nil when the settings ask for that.
    public func name(for code: String) -> String? { lookup.languageDisplayName(code) }
    /// The name of a code, as `name(for:)`: `names["de"]` is "German".
    public subscript(code: String) -> String? { lookup.languageDisplayName(code) }
}

/// The names of scripts in one locale: "Latin" for "Latn".
public struct ScriptDisplayNames: Sendable {
    let lookup: CodeNameLookup

    /// The settings of the names.
    public var options: DisplayNameOptions { lookup.options }
    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { lookup.scripts!.requested }
    /// True when the data has all that the full data has for the locale.
    package var isComplete: Bool { lookup.scripts!.isComplete }

    /// The name of a script code ("Latn"); for a code with no name: the code, or nil when the settings ask for that.
    public func name(for code: String) -> String? { lookup.scriptDisplayName(code) }
    /// The name of a code, as `name(for:)`: `names["Cyrl"]` is "Cyrillic".
    public subscript(code: String) -> String? { lookup.scriptDisplayName(code) }
}

/// The names of regions in one locale: "Japan" for "JP", "US" for "US" with short names.
public struct RegionDisplayNames: Sendable {
    let lookup: CodeNameLookup

    /// The settings of the names.
    public var options: DisplayNameOptions { lookup.options }
    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { lookup.regions!.requested }
    /// True when the data has all that the full data has for the locale.
    package var isComplete: Bool { lookup.regions!.isComplete }

    /// The name of a region code ("JP", "001"); for a code with no name: the code, or nil when the settings ask for
    /// that.
    public func name(for code: String) -> String? { lookup.regionDisplayName(code) }
    /// The name of a code, as `name(for:)`: `names["JP"]` is "Japan".
    public subscript(code: String) -> String? { lookup.regionDisplayName(code) }
}

extension LanguageNames: @unchecked @retroactive Sendable {}
extension ScriptNames: @unchecked @retroactive Sendable {}
extension RegionNames: @unchecked @retroactive Sendable {}

extension LanguageNames {
    /// The names of languages in a locale that the code names.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), in locale: LocaleIdentifier) -> LanguageDisplayNames {
        resolve(options, String(cString: locale.identifier))
    }

    /// The names of languages in a locale that is known only at run time.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), inLocaleIdentifier identifier: String) -> LanguageDisplayNames {
        resolve(options, identifier)
    }

    func resolve(_ options: DisplayNameOptions, _ locale: String) -> LanguageDisplayNames {
        LanguageDisplayNames(lookup: CodeNameLookup(languages: TableReader(table: self.table, locales: self.locales, kind: 12, name: "names/languages"), locale: locale, options: options))
    }
}

extension ScriptNames {
    /// The names of scripts in a locale that the code names.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), in locale: LocaleIdentifier) -> ScriptDisplayNames {
        resolve(options, String(cString: locale.identifier))
    }

    /// The names of scripts in a locale that is known only at run time.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), inLocaleIdentifier identifier: String) -> ScriptDisplayNames {
        resolve(options, identifier)
    }

    func resolve(_ options: DisplayNameOptions, _ locale: String) -> ScriptDisplayNames {
        ScriptDisplayNames(lookup: CodeNameLookup(scripts: TableReader(table: self.table, locales: self.locales, kind: 13, name: "names/scripts"), locale: locale, options: options))
    }
}

extension RegionNames {
    /// The names of regions, with settings (the short names, a capital letter for a menu), in a locale that the code names.
    @usableFromInline
    package func regionNames(_ options: DisplayNameOptions, in locale: LocaleIdentifier) -> RegionDisplayNames {
        resolveRegions(options, String(cString: locale.identifier))
    }

    /// The names of regions, with settings, in a locale that is known only at run time.
    @usableFromInline
    package func regionNames(_ options: DisplayNameOptions, inLocaleIdentifier identifier: String) -> RegionDisplayNames {
        resolveRegions(options, identifier)
    }

    func resolveRegions(_ options: DisplayNameOptions, _ locale: String) -> RegionDisplayNames {
        RegionDisplayNames(lookup: CodeNameLookup(regions: TableReader(table: self.table, locales: self.locales, kind: 1, name: "names/regions"), locale: locale, options: options))
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension LanguageDisplayNames {
    /// The names of languages in a locale that the code names; the settings are ICU4C's defaults when not given.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, options: DisplayNameOptions = DisplayNameOptions()) {
        self = LanguageNames.table.names(options, in: locale)
    }

    /// The names of languages in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(locale: String, options: DisplayNameOptions = DisplayNameOptions()) {
        self = LanguageNames.table.names(options, inLocaleIdentifier: locale)
    }
}

extension ScriptDisplayNames {
    /// The names of scripts in a locale that the code names; the settings are ICU4C's defaults when not given.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, options: DisplayNameOptions = DisplayNameOptions()) {
        self = ScriptNames.table.names(options, in: locale)
    }

    /// The names of scripts in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(locale: String, options: DisplayNameOptions = DisplayNameOptions()) {
        self = ScriptNames.table.names(options, inLocaleIdentifier: locale)
    }
}

extension RegionDisplayNames {
    /// The names of regions in a locale that the code names; the settings are ICU4C's defaults when not given.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, options: DisplayNameOptions = DisplayNameOptions()) {
        self = RegionNames.regions.regionNames(options, in: locale)
    }

    /// The names of regions in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(locale: String, options: DisplayNameOptions = DisplayNameOptions()) {
        self = RegionNames.regions.regionNames(options, inLocaleIdentifier: locale)
    }
}

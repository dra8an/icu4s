// The display name of a locale and of its parts: "English (United States)", "Chinese (Traditional, Taiwan)".
// As ICU4C's LocaleDisplayNames (common/locdspnm.cpp). The names are data of the kinds names/languages,
// names/scripts, names/regions and names/locales (DataBuild/kind_display_names.py, kind_regions.py).
// The names of languages, scripts and regions alone are the product DisplayNames, which this one is built on.

import CData
import Core
import DisplayNames

/// The display names of one locale, with settings.
public struct LocaleNamesFormatter: Sendable {
    /// The settings of the names.
    public let options: DisplayNameOptions
    /// The locale that the caller asked for, in canonical form.
    package let requestedLocale: String
    /// True when the data has all that the full data has for the locale, in each of its 4 kinds.
    package let isComplete: Bool

    /// The names of languages, scripts and regions; the names of the other parts of an identifier.
    let codes: CodeNameLookup
    let names: NameSource?
    let pattern: String, separator: String, keyTypePattern: String
    /// The parentheses of the pattern, and what takes their place inside of a name.
    let open: String, close: String, replaceOpen: String, replaceClose: String
    /// For each usage (languages, script, territory, variant, key, keyValue): a capital in the context.
    let capitalize: [Bool]
    /// For the value of the keyword "currency": the name of a currency ("US Dollar" for "USD") in the locale, or nil for
    /// a currency without a name (then the name of the locale has "Currency: xyz"). When this is not set: the code in
    /// capital letters. (The names of currencies are data of another kind; an app that wants them here gives them.)
    public var currencyName: (@Sendable (String) -> String?)?

    static let usages = (language: 0, script: 1, territory: 2, variant: 3, key: 4, keyValue: 5)

    var languages: NameSource? { codes.languages }
    var scripts: NameSource? { codes.scripts }
    var regions: NameSource? { codes.regions }

    init(languages: TableReader, scripts: TableReader, regions: TableReader, names: TableReader, locale: String, options: DisplayNameOptions) {
        self.options = options
        var codes = CodeNameLookup(languages: languages, scripts: scripts, regions: regions, locale: locale, options: options)
        // Another form of a code of a language, as ICU4C's Locale gives it.
        codes.canonical = { LocaleParts($0)?.name }
        self.codes = codes
        let source = NameSource(names, kind: "names/locales", locale: locale)
        self.names = source
        requestedLocale = codes.languages!.requested
        isComplete = codes.languages!.isComplete && codes.scripts!.isComplete && codes.regions!.isComplete && source.isComplete
        pattern = source.text(5 << 28 | 0) ?? "{0} ({1})"
        separator = source.text(5 << 28 | 1) ?? "{0}, {1}"
        keyTypePattern = source.text(5 << 28 | 2) ?? "{0}={1}"
        if pattern.unicodeScalars.contains("\u{FF08}") {
            (open, replaceOpen, close, replaceClose) = ("\u{FF08}", "\u{FF3B}", "\u{FF09}", "\u{FF3D}")
        } else {
            (open, replaceOpen, close, replaceClose) = ("(", "[", ")", "]")
        }
        // The context transforms of variants, keys and key values.
        var flags = codes.capitalize + [false, false, false]
        if options.capitalization == .uiListOrMenu || options.capitalization == .standalone {
            let place = options.capitalization == .uiListOrMenu ? 0 : 1
            for usage in 3..<6 { flags[usage] = source.capital(6 << 28 | 2 * usage + place) }
        }
        capitalize = flags
    }

    static func number(_ name: String) -> Int { CodeNameLookup.number(name) }
    static func scriptKey(_ code: String) -> Int? { CodeNameLookup.scriptKey(code) }
    static func regionKey(_ code: String) -> Int? { CodeNameLookup.regionKey(code) }
    static var currentRegions: [String: String] { CodeNameLookup.currentRegions }

    func languageName(_ code: String, form: Int) -> String? { codes.languageName(code, form: form) }
    func adjusted(_ text: String, usage: Int) -> String { codes.adjusted(text, capital: capitalize[usage]) }
    func localeIdName(_ code: String, substitute: Bool) -> String? { codes.localeIdName(code, substitute: substitute) }
    func scriptName(_ code: String) -> String? { codes.scriptName(code) }
    func regionName(_ code: String) -> String? { codes.regionName(code) }

    /// The name of a language: "German" for "de". nil for a code with no name, when the settings ask for that.
    public func languageDisplayName(_ code: String) -> String? { codes.languageDisplayName(code) }

    /// The name of a script: "Latin" for "Latn".
    public func scriptDisplayName(_ code: String) -> String? { codes.scriptDisplayName(code) }

    /// The name of a region: "Japan" for "JP", "Latin America" for "419".
    public func regionDisplayName(_ code: String) -> String? { codes.regionDisplayName(code) }

    func name(group: Int, _ code: String) -> String? {
        names?.text(group << 28 | LocaleNamesFormatter.number(code))
    }

    func variantName(_ code: String) -> String? { name(group: 0, code) ?? (options.substitute ? code : nil) }

    /// The name of a variant: "Valencian" for "VALENCIA".
    public func variantDisplayName(_ code: String) -> String? {
        variantName(code).map { adjusted($0, usage: LocaleNamesFormatter.usages.variant) }
    }

    func keyName(_ key: String) -> String? { name(group: 1, key) ?? (options.substitute ? key : nil) }

    /// The name of a key of a locale: "Calendar" for "calendar".
    public func keyDisplayName(_ key: String) -> String? {
        keyName(key).map { adjusted($0, usage: LocaleNamesFormatter.usages.key) }
    }

    func keyValueName(key: String, value: String) -> String? {
        if key == "currency" {
            // The name of the currency, from the caller (the data of currencies is not a part of the display names).
            // Without the names of currencies: the code in capital letters. A currency that the names do not have
            // (not even root): the value as it is given, which the name of the locale then writes as "Currency: xyz",
            // as ICU4C (ucurr_getName gives back its input; found 2026-11-25 by the name monkey).
            guard let currencyName else { return value.uppercased() }
            return currencyName(value) ?? value
        }
        if options.shortNames, let found = name(group: 3, key + "/" + value) { return found }
        return name(group: 2, key + "/" + value) ?? (options.substitute ? value : nil)
    }

    /// The name of a value of a key: "Gregorian Calendar" for "calendar" and "gregorian".
    public func keyValueDisplayName(key: String, value: String) -> String? {
        keyValueName(key: key, value: value).map { adjusted($0, usage: LocaleNamesFormatter.usages.keyValue) }
    }

    /// The name of a locale: "English (United States)", "Chinese (Traditional, Taiwan)". nil for an identifier
    /// with a part that has no name, when the settings ask for that.
    public func localeDisplayName(_ identifier: String) -> String? {
        // An identifier that ICU4C does not take has no name; nor has ICU's form ("zh_Hant_TW", "en@calendar=..."):
        // BCP 47 only (decision 214).
        guard !identifier.utf8.contains(UInt8(ascii: "_")), !identifier.utf8.contains(UInt8(ascii: "@")) else { return nil }
        guard let parts = LocaleParts(identifier, legacy: { group, name in self.name(group: group, name) }) else { return nil }
        let language = parts.language.isEmpty ? "root" : parts.language
        var hasScript = !parts.script.isEmpty, hasRegion = !parts.region.isEmpty
        var result: String?
        if options.dialectNames {
            // The name of language, script and region; else of language and script; else of language and region:
            // the first that has one, as CLDR and ICU4J ("zh-Hant-TW": "Traditional Chinese (Taiwan)"). Not as ICU4C 80,
            // which for a locale with a script and a region looks only for the name of all 3 parts (its code does not
            // empty the text of the first key before it makes the next ones): the user, 2026-11-24, group D point 50b,
            // "yes, fix it in icu4s overnight" (Docs/ICU4C-bugs/display-names/Dialect-names-buffer-not-cleared.md).
            if hasScript && hasRegion, let found = localeIdName(language + "_" + parts.script + "_" + parts.region, substitute: false) {
                result = found
                (hasScript, hasRegion) = (false, false)
            } else if hasScript, let found = localeIdName(language + "_" + parts.script, substitute: false) {
                result = found
                hasScript = false
            } else if hasRegion, let found = localeIdName(language + "_" + parts.region, substitute: false) {
                result = found
                hasRegion = false
            }
        }
        if result == nil || result!.isEmpty {
            guard let found = localeIdName(language, substitute: options.substitute) else { return nil }
            result = found
        }
        var remainder = ""
        func append(_ text: String) {
            remainder = remainder.isEmpty ? text : icuSimpleFormat(separator, [remainder, text])
        }
        if hasScript {
            guard let found = scriptName(parts.script) else { return nil }
            append(found)
        }
        if hasRegion {
            guard let found = regionName(parts.region) else { return nil }
            append(found)
        }
        if !parts.variant.isEmpty {
            guard let found = variantName(parts.variant) else { return nil }
            append(found)
        }
        // A text without the first scalar of either bracket cannot match them, also by characters: most names have none,
        // and the generic search is slow (S2, 2026-11-24).
        let (openFirst, closeFirst) = (open.unicodeScalars.first, close.unicodeScalars.first)
        func plain(_ text: String) -> String {
            guard text.unicodeScalars.contains(where: { $0 == openFirst || $0 == closeFirst }) else { return text }
            return text.replacing(open, with: replaceOpen).replacing(close, with: replaceClose)
        }
        remainder = plain(remainder)
        for (key, value) in parts.keywords {
            let keyText = plain(keyName(key) ?? ""), valueText = plain(keyValueName(key: key, value: value) ?? "")
            if valueText != value {
                append(valueText)
            } else if keyText != key {
                append(icuSimpleFormat(keyTypePattern, [keyText, valueText]))
            } else {
                append(keyText)
                remainder += "=" + valueText
            }
        }
        // As ICU4C 80: an identifier with "@" and no keyword after it ("en_US@FOO") and more than a language has
        // an empty name (the list of its keywords is an error, and the error stops the pattern).
        if !remainder.isEmpty, parts.keywords.isEmpty, parts.name.contains("@") { return adjusted("", usage: LocaleNamesFormatter.usages.language) }
        let whole = remainder.isEmpty ? result! : icuSimpleFormat(pattern, [result!, remainder])
        return adjusted(whole, usage: LocaleNamesFormatter.usages.language)
    }
}

extension LocaleDisplayNames: @unchecked @retroactive Sendable {}

extension LocaleDisplayNames {
    /// The display names in a locale that the code names.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), in locale: LocaleIdentifier) -> LocaleNamesFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// The display names in a locale that is known only at run time.
    @usableFromInline
    package func names(_ options: DisplayNameOptions = DisplayNameOptions(), inLocaleIdentifier identifier: String) -> LocaleNamesFormatter {
        resolve(options, identifier)
    }

    func resolve(_ options: DisplayNameOptions, _ locale: String) -> LocaleNamesFormatter {
        LocaleNamesFormatter(languages: TableReader(table: self.languages, locales: self.locales, kind: 12, name: "names/languages"),
                       scripts: TableReader(table: self.scripts, locales: self.locales, kind: 13, name: "names/scripts"),
                       regions: TableReader(table: self.regions, locales: self.locales, kind: 1, name: "names/regions"),
                       names: TableReader(table: self.names, locales: self.locales, kind: 14, name: "names/locales"),
                       locale: locale, options: options)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension LocaleNamesFormatter {
    /// The display names in a locale that the code names.
    @_alwaysEmitIntoClient
    public init(_ options: DisplayNameOptions = DisplayNameOptions(), locale: LocaleIdentifier) {
        self = LocaleDisplayNames.tables.names(options, in: locale)
    }

    /// The display names in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(_ options: DisplayNameOptions = DisplayNameOptions(), locale: String) {
        self = LocaleDisplayNames.tables.names(options, inLocaleIdentifier: locale)
    }
}

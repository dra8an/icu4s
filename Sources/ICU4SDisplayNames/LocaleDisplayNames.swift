// The display name of a locale and of its parts: "English (United States)", "German", "Latin", "Japan".
// As ICU4C's LocaleDisplayNames (common/locdspnm.cpp). The names are data of the kinds names/languages,
// names/scripts, names/regions and names/locales (DataBuild/kind_display_names.py, kind_regions.py).

import CICU4SData
import ICU4S

/// Where a name is shown: it decides whether its first letter becomes a capital. The names are those of ICU4C.
public enum ICUDisplayNameCapitalization: Sendable {
    /// As the data has the name. The default.
    case none
    case beginningOfSentence
    case middleOfSentence
    /// In a list or a menu: a capital where the locale wants one there.
    case uiListOrMenu
    /// Alone, as a label: a capital where the locale wants one there.
    case standalone
}

/// The settings of display names. The defaults are those of ICU4C.
public struct ICUDisplayNameOptions: Sendable {
    /// A name of its own for a language with a script or a region, where the locale has one: "British English"
    /// for en-GB, and not "English (United Kingdom)".
    public var dialectNames = false
    /// The short form of a name, where the locale has one: "US" for the United States.
    public var shortNames = false
    public var capitalization = ICUDisplayNameCapitalization.none
    /// For a code with no name: the code itself (true), or no name (false).
    public var substitute = true

    public init() {}
}

/// The parts of a locale identifier, as ICU4C's Locale has them: "zh-Hant-TW" is zh, Hant, TW; "ca-ES-valencia" has
/// the variant VALENCIA; "en-u-ca-gregory" and "en@calendar=gregorian" have the keyword calendar with the value
/// gregorian. (uloc.cpp and, for an identifier with an extension, uloc_tag.cpp of ICU4C.)
struct LocaleParts {
    var language = "", script = "", region = "", variant = ""
    /// The keywords, in the order of their keys.
    var keywords: [(key: String, value: String)] = []

    /// `legacy`: for the key of a Unicode extension (group 7, "ca") or a key and a value (group 8, "ca/gregory"),
    /// the name that ICU4C's keywords have ("calendar", "gregorian"), from the data. nil: the same.
    init(_ identifier: String, legacy: (Int, String) -> String? = { _, _ in nil }) {
        let halves = identifier.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let subtags = (halves.first ?? "").split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        var parts = subtags[...]
        func letters(_ text: String) -> Bool { text.utf8.allSatisfy { ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 } }
        func digits(_ text: String) -> Bool { text.utf8.allSatisfy { $0 >= 48 && $0 <= 57 } }
        // An identifier with a part of one letter and no "@" is a language tag with extensions.
        let isTag = halves.count == 1 && subtags.contains { $0.utf8.count == 1 }
        if let first = parts.first, letters(first), first.utf8.count != 1 {
            language = first.lowercased()
            parts = parts.dropFirst()
        } else if let first = parts.first?.lowercased(), first == "x" || first == "i", parts.count > 1 {
            // An old form of a language of one's own: "x-private", "i-klingon".
            language = first + "-" + parts.dropFirst().first!.lowercased()
            parts = parts.dropFirst(2)
        }
        if language == "root" || language == "und" { language = "" }
        if let next = parts.first, next.utf8.count == 4, letters(next) {
            script = next.prefix(1).uppercased() + next.dropFirst().lowercased()
            parts = parts.dropFirst()
        }
        if let next = parts.first, (next.utf8.count == 2 && letters(next)) || (next.utf8.count == 3 && digits(next)) {
            region = next.uppercased()
            parts = parts.dropFirst()
        }
        var variants: [String] = []
        while let part = parts.first, part.utf8.count != 1 {
            variants.append(part.uppercased())
            parts = parts.dropFirst()
        }
        var found: [String: String] = [:]
        if isTag {
            // The extensions: a letter, and the parts up to the next letter. After "x": all that follows.
            while let letter = parts.first?.lowercased() {
                parts = parts.dropFirst()
                var values: [String] = []
                while let part = parts.first, letter == "x" || part.utf8.count != 1 {
                    values.append(part.lowercased())
                    parts = parts.dropFirst()
                }
                if letter != "u" {
                    if found[letter] == nil { found[letter] = values.joined(separator: "-") }
                    continue
                }
                // The Unicode extension: attributes, then keys (2 characters), each with its value.
                var attributes: [String] = [], key: String?, type: [String] = []
                func emit() {
                    guard let bcp = key else { return }
                    let name = (legacy(7, bcp) ?? bcp).lowercased()
                    let value = type.isEmpty ? "yes" : legacy(8, bcp + "/" + type.joined(separator: "-")) ?? type.joined(separator: "-")
                    if name == "va" && value == "posix" && variants.isEmpty {
                        variants.append("POSIX")
                    } else if found[name] == nil {
                        found[name] = value
                    }
                }
                for value in values {
                    if value.utf8.count == 2 {
                        emit()
                        (key, type) = (value, [])
                    } else if key == nil {
                        attributes.append(value)
                    } else {
                        type.append(value)
                    }
                }
                emit()
                if !attributes.isEmpty, found["attribute"] == nil { found["attribute"] = attributes.sorted().joined(separator: "-") }
            }
        } else if halves.count == 2 {
            // ICU4C's own form: "@calendar=gregorian;collation=phonebook".
            for pair in halves[1].split(separator: ";") {
                let sides = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map { $0.filter { $0 != " " } }
                if sides.count == 2, !sides[0].isEmpty, !sides[1].isEmpty, found[sides[0].lowercased()] == nil { found[sides[0].lowercased()] = sides[1] }
            }
        }
        variant = variants.joined(separator: "_")
        keywords = found.sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }.map { (key: $0.key, value: $0.value) }
    }
}

/// The names of one kind in one locale.
struct NameSource: Sendable {
    let table: TableReader, start: Int?, requested: String, isComplete: Bool

    init(_ table: TableReader, kind: String, locale: String) {
        let place = LocaleStart(table: table, kind: kind, identifier: locale)
        (self.table, start, requested, isComplete) = (table, place.start, place.requested, place.isComplete)
    }

    func text(_ key: Int) -> String? { table.find(from: start, key: key).map { table.string($0.reference) } }

    /// A context transform: true when the locale or one of its parents asks for a capital letter (ICU4C reads
    /// every level, and a level that says "no change" does not take it back).
    func capital(_ key: Int) -> Bool {
        var step = start
        while let level = step {
            if let reference = table.reference(locale: level, key: key), table.string(reference) == "titlecase-firstword" { return true }
            step = table.parent(level)
        }
        return false
    }
}

/// The display names of one locale, with settings.
public struct ICULocaleNames: Sendable {
    public let options: ICUDisplayNameOptions
    /// The locale that the caller asked for, in canonical form.
    public let requestedLocale: String
    /// True when the data has all that the full data has for the locale, in each of its kinds.
    public let isComplete: Bool

    /// The 4 kinds of names. A value for one kind of names (`ICULanguageNames`) has only its own.
    let languages: NameSource?, scripts: NameSource?, regions: NameSource?, names: NameSource?
    let pattern: String, separator: String, keyTypePattern: String
    /// The parentheses of the pattern, and what takes their place inside of a name.
    let open: String, close: String, replaceOpen: String, replaceClose: String
    /// For each usage (languages, script, territory, variant, key, keyValue): a capital in the context.
    let capitalize: [Bool]
    let language: String
    /// For the value of the keyword "currency": the name of a currency ("US Dollar" for "USD") in the locale.
    /// nil: the code. (The names of currencies are data of another kind; an app that wants them here gives them.)
    public var currencyName: (@Sendable (String) -> String?)?

    static let usages = (language: 0, script: 1, territory: 2, variant: 3, key: 4, keyValue: 5)

    init(languages: TableReader? = nil, scripts: TableReader? = nil, regions: TableReader? = nil, names: TableReader? = nil, locale: String, options: ICUDisplayNameOptions) {
        self.options = options
        self.languages = languages.map { NameSource($0, kind: "names/languages", locale: locale) }
        self.scripts = scripts.map { NameSource($0, kind: "names/scripts", locale: locale) }
        self.regions = regions.map { NameSource($0, kind: "names/regions", locale: locale) }
        self.names = names.map { NameSource($0, kind: "names/locales", locale: locale) }
        let sources = [self.languages, self.scripts, self.regions, self.names].compactMap { $0 }
        requestedLocale = sources.first?.requested ?? locale
        isComplete = sources.allSatisfy(\.isComplete)
        language = LocaleParts(locale).language
        pattern = self.names?.text(5 << 28 | 0) ?? "{0} ({1})"
        separator = self.names?.text(5 << 28 | 1) ?? "{0}, {1}"
        keyTypePattern = self.names?.text(5 << 28 | 2) ?? "{0}={1}"
        if pattern.unicodeScalars.contains("\u{FF08}") {
            (open, replaceOpen, close, replaceClose) = ("\u{FF08}", "\u{FF3B}", "\u{FF09}", "\u{FF3D}")
        } else {
            (open, replaceOpen, close, replaceClose) = ("(", "[", ")", "]")
        }
        // The context transforms. Each is in the kind of the names that it is for.
        var flags = [Bool](repeating: false, count: 6)
        if options.capitalization == .uiListOrMenu || options.capitalization == .standalone {
            let place = options.capitalization == .uiListOrMenu ? 0 : 1
            flags[0] = self.languages?.capital(14 << 28 | place) ?? false
            flags[1] = self.scripts?.capital(14 << 28 | place) ?? false
            flags[2] = self.regions?.capital(15 << 11 | place) ?? false
            for usage in 3..<6 { flags[usage] = self.names?.capital(6 << 28 | 2 * usage + place) ?? false }
        }
        capitalize = flags
    }

    static func number(_ name: String) -> Int {
        var value: UInt32 = 0x811C9DC5
        for byte in name.utf8 { value = (value ^ UInt32(byte)) &* 0x01000193 }
        return Int((value ^ (value >> 28)) & 0xFFF_FFFF)
    }

    func languageName(_ code: String, form: Int) -> String? {
        languages?.text(form << 28 | ICULocaleNames.number(code))
    }

    /// adjustForUsageAndContext of ICU4C: a capital first letter, for the context.
    func adjusted(_ text: String, usage: Int) -> String {
        guard let first = text.unicodeScalars.first, first.properties.isLowercase,
              options.capitalization == .beginningOfSentence || capitalize[usage] else { return text }
        var scalars = text.unicodeScalars
        scalars.removeFirst()
        // The rules of the locale: the Turkish and Azerbaijani i, the Dutch ij.
        if first == "i" && (language == "tr" || language == "az") { return "\u{130}" + String(scalars) }
        if language == "nl", first == "i", scalars.first == "j" {
            scalars.removeFirst()
            return "IJ" + String(scalars)
        }
        return first.properties.titlecaseMapping + String(scalars)
    }

    /// localeIdName of ICU4C: the name of a language code, or of a code with more parts ("en_GB") as a dialect.
    func localeIdName(_ code: String, substitute: Bool) -> String? {
        if options.shortNames, let found = languageName(code, form: 1) { return found }
        if let found = languageName(code, form: 0) { return found }
        // An old code that ICU4C's code knows (uloc_getCurrentLanguageID): the name of the code in its place.
        if let current = ["in": "id", "iw": "he", "ji": "yi", "jw": "jv", "mo": "ro"][code], let found = languageName(current, form: 0) { return found }
        if !code.contains("_"), let canonical = languageName(code, form: 15) {
            // An old code: the name of the code that took its place.
            if options.shortNames, let found = languageName(canonical, form: 1) { return found }
            if let found = languageName(canonical, form: 0) { return found }
        }
        return substitute ? code : nil
    }

    /// The name of a language: "German" for "de". nil for a code with no name, when the settings ask for that.
    public func languageDisplayName(_ code: String) -> String? {
        if code == "root" || code.contains("_") { return code }
        return localeIdName(code, substitute: options.substitute).map { adjusted($0, usage: ICULocaleNames.usages.language) }
    }

    func scriptName(_ code: String) -> String? {
        let bytes = Array(code.utf8)
        var key: Int?
        // "Latn": a capital and 3 small letters. As in ICU4C, a code in another form has no name.
        if bytes.count == 4, bytes[0] >= 65 && bytes[0] <= 90, bytes.dropFirst().allSatisfy({ $0 >= 97 && $0 <= 122 }) {
            key = bytes.reduce(0) { $0 * 26 + Int($1 & 0xDF) - 65 }
        }
        func find(_ form: Int) -> String? { key.flatMap { scripts?.text(form << 28 | $0) } }
        if options.shortNames, let found = find(1) { return found }
        return find(0) ?? (options.substitute ? code : nil)
    }

    /// The name of a script: "Latin" for "Latn".
    public func scriptDisplayName(_ code: String) -> String? {
        scriptName(code).map { adjusted($0, usage: ICULocaleNames.usages.script) }
    }

    func regionName(_ code: String) -> String? {
        let bytes = Array(code.utf8)
        var key: Int?
        // Capital letters. As in ICU4C, a code in small letters has no name.
        if bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) {
            key = (Int(bytes[0]) - 65) * 26 + Int(bytes[1]) - 65
        } else if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) {
            key = 676 + bytes.reduce(0) { $0 * 10 + Int($1) - 48 }
        }
        func find(_ form: Int, _ key: Int?) -> String? { key.flatMap { regions?.text(form << 11 | $0) } }
        if options.shortNames, let found = find(1, key) { return found }
        if let found = find(0, key) { return found }
        // An old code that ICU4C's code knows (uloc_getCurrentCountryID): the name of the code in its place.
        if let current = ICULocaleNames.currentRegions[code], let found = find(0, (Int(current.utf8.first!) - 65) * 26 + Int(current.utf8.last!) - 65) { return found }
        return options.substitute ? code : nil
    }

    /// The name of a region: "Japan" for "JP", "Latin America" for "419".
    public func regionDisplayName(_ code: String) -> String? {
        regionName(code).map { adjusted($0, usage: ICULocaleNames.usages.territory) }
    }

    func name(group: Int, _ code: String) -> String? {
        names?.text(group << 28 | ICULocaleNames.number(code))
    }

    static let currentRegions = ["AN": "CW", "BU": "MM", "CS": "RS", "DD": "DE", "DY": "BJ", "FX": "FR", "HV": "BF", "NH": "VU", "RH": "ZW", "SU": "RU",
                                 "TP": "TL", "UK": "GB", "VD": "VN", "YD": "YE", "YU": "RS", "ZR": "CD"]

    func variantName(_ code: String) -> String? { name(group: 0, code) ?? (options.substitute ? code : nil) }

    /// The name of a variant: "Valencian" for "VALENCIA".
    public func variantDisplayName(_ code: String) -> String? {
        variantName(code).map { adjusted($0, usage: ICULocaleNames.usages.variant) }
    }

    func keyName(_ key: String) -> String? { name(group: 1, key) ?? (options.substitute ? key : nil) }

    /// The name of a key of a locale: "Calendar" for "calendar".
    public func keyDisplayName(_ key: String) -> String? {
        keyName(key).map { adjusted($0, usage: ICULocaleNames.usages.key) }
    }

    func keyValueName(key: String, value: String) -> String? {
        if key == "currency" {
            // The name of the currency, from the caller (the data of currencies is not a part of the display names).
            // A currency with no name: its code in capital letters, as ICU4C.
            return currencyName?(value) ?? value.uppercased()
        }
        if options.shortNames, let found = name(group: 3, key + "/" + value) { return found }
        return name(group: 2, key + "/" + value) ?? (options.substitute ? value : nil)
    }

    /// The name of a value of a key: "Gregorian Calendar" for "calendar" and "gregorian".
    public func keyValueDisplayName(key: String, value: String) -> String? {
        keyValueName(key: key, value: value).map { adjusted($0, usage: ICULocaleNames.usages.keyValue) }
    }

    /// The name of a locale: "English (United States)", "Chinese (Traditional, Taiwan)". nil for an identifier
    /// with a part that has no name, when the settings ask for that.
    public func localeDisplayName(_ identifier: String) -> String? {
        let parts = LocaleParts(identifier) { group, name in self.name(group: group, name) }
        let language = parts.language.isEmpty ? "root" : parts.language
        var hasScript = !parts.script.isEmpty, hasRegion = !parts.region.isEmpty
        var result: String?
        if options.dialectNames {
            // As ICU4C 80: for a locale with a script and a region, only the name of all 3 parts is looked for
            // (its code does not empty the text of the first key before it makes the next ones).
            if hasScript && hasRegion {
                if let found = localeIdName(language + "_" + parts.script + "_" + parts.region, substitute: false) {
                    result = found
                    (hasScript, hasRegion) = (false, false)
                }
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
        func plain(_ text: String) -> String { text.replacing(open, with: replaceOpen).replacing(close, with: replaceClose) }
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
        let whole = remainder.isEmpty ? result! : icuSimpleFormat(pattern, [result!, remainder])
        return adjusted(whole, usage: ICULocaleNames.usages.language)
    }
}

extension ICULocaleDisplayNames: @unchecked @retroactive Sendable {}
extension ICULanguageNames: @unchecked @retroactive Sendable {}
extension ICUScriptNames: @unchecked @retroactive Sendable {}

extension ICULocaleDisplayNames {
    /// The display names in a locale that the code names.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), in locale: ICULocale) -> ICULocaleNames {
        resolve(options, String(cString: locale.identifier))
    }

    /// The display names in a locale that is known only at run time.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), inLocaleIdentifier identifier: String) -> ICULocaleNames {
        resolve(options, identifier)
    }

    func resolve(_ options: ICUDisplayNameOptions, _ locale: String) -> ICULocaleNames {
        ICULocaleNames(languages: TableReader(table: self.languages, locales: self.locales, kind: 12, name: "names/languages"),
                       scripts: TableReader(table: self.scripts, locales: self.locales, kind: 13, name: "names/scripts"),
                       regions: TableReader(table: self.regions, locales: self.locales, kind: 1, name: "names/regions"),
                       names: TableReader(table: self.names, locales: self.locales, kind: 14, name: "names/locales"),
                       locale: locale, options: options)
    }
}

/// The names of the codes of one kind (languages, scripts or regions) in one locale, with settings.
/// An app that shows only a list of languages has only the names of languages in its data.
public struct ICUCodeNames: Sendable {
    let all: ICULocaleNames
    let find: @Sendable (ICULocaleNames, String) -> String?

    public var options: ICUDisplayNameOptions { all.options }
    public var requestedLocale: String { all.requestedLocale }
    public var isComplete: Bool { all.isComplete }

    /// The name of a code: "German" for "de", "Latin" for "Latn", "Japan" for "JP". For a code with no name:
    /// the code, or nil when the settings ask for that.
    public func name(for code: String) -> String? { find(all, code) }
    public subscript(code: String) -> String? { find(all, code) }
}

extension ICULanguageNames {
    /// The names of languages in a locale that the code names.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), in locale: ICULocale) -> ICUCodeNames {
        resolve(options, String(cString: locale.identifier))
    }

    /// The names of languages in a locale that is known only at run time.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), inLocaleIdentifier identifier: String) -> ICUCodeNames {
        resolve(options, identifier)
    }

    func resolve(_ options: ICUDisplayNameOptions, _ locale: String) -> ICUCodeNames {
        ICUCodeNames(all: ICULocaleNames(languages: TableReader(table: self.table, locales: self.locales, kind: 12, name: "names/languages"), locale: locale, options: options),
                     find: { $0.languageDisplayName($1) })
    }
}

extension ICUScriptNames {
    /// The names of scripts in a locale that the code names.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), in locale: ICULocale) -> ICUCodeNames {
        resolve(options, String(cString: locale.identifier))
    }

    /// The names of scripts in a locale that is known only at run time.
    public func names(_ options: ICUDisplayNameOptions = ICUDisplayNameOptions(), inLocaleIdentifier identifier: String) -> ICUCodeNames {
        resolve(options, identifier)
    }

    func resolve(_ options: ICUDisplayNameOptions, _ locale: String) -> ICUCodeNames {
        ICUCodeNames(all: ICULocaleNames(scripts: TableReader(table: self.table, locales: self.locales, kind: 13, name: "names/scripts"), locale: locale, options: options),
                     find: { $0.scriptDisplayName($1) })
    }
}

extension ICUDisplayNames {
    /// The names of regions, with settings (the short names, a capital letter for a menu), in a locale that the code names.
    public func regionNames(_ options: ICUDisplayNameOptions, in locale: ICULocale) -> ICUCodeNames {
        resolveRegions(options, String(cString: locale.identifier))
    }

    /// The names of regions, with settings, in a locale that is known only at run time.
    public func regionNames(_ options: ICUDisplayNameOptions, inLocaleIdentifier identifier: String) -> ICUCodeNames {
        resolveRegions(options, identifier)
    }

    func resolveRegions(_ options: ICUDisplayNameOptions, _ locale: String) -> ICUCodeNames {
        ICUCodeNames(all: ICULocaleNames(regions: TableReader(table: self.table, locales: self.locales, kind: 1, name: "names/regions"), locale: locale, options: options),
                     find: { $0.regionDisplayName($1) })
    }
}

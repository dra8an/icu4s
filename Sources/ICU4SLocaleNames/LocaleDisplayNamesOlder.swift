// The older display names of ICU4C: uloc_getDisplayName and its parts (common/locdispnames.cpp), which are also
// behind Locale::getDisplayName of C++. They have no settings. They differ from LocaleDisplayNames in details:
// a script alone has its stand-alone name ("Simplified Han", not "Simplified"), a keyword is "key=value", a
// locale with no language is "Unknown language", and the parts of the identifier are read one by one.

import ICU4S
import ICU4SDisplayNames

extension LocaleNamesFormatter {
    /// The language, script, region and variant of an identifier, as ulocimp_getLanguage and the others of ICU4C
    /// read them: from the text as it is. nil: an error (a language of 12 letters).
    func rawParts(_ identifier: String) -> (language: String, script: String, region: String, variant: String)? {
        let bytes = Array(identifier.utf8)
        guard let parts = LocaleParts.subtags(bytes[...], { group, name in self.name(group: group, name) }) else { return nil }
        return (LocaleParts.text(parts.language), LocaleParts.text(parts.script), LocaleParts.text(parts.region), LocaleParts.text(parts.variant))
    }

    /// The keywords of an identifier, as uloc_openKeywords of ICU4C. nil: an error.
    func rawKeywords(_ identifier: String) -> [(key: String, value: String)]? {
        var bytes = Array(identifier.utf8)
        let legacy: (Int, String) -> String? = { group, name in self.name(group: group, name) }
        if LocaleParts.hasExtension(bytes), let converted = LocaleParts.forLanguageTag(bytes, legacy), !converted.isEmpty { bytes = converted }
        guard let parts = LocaleParts.subtags(bytes[...], legacy) else { return nil }
        guard let at = bytes[parts.end...].firstIndex(of: 64) else { return [] }
        guard let list = LocaleParts.keywords(bytes[(at + 1)...]) else { return nil }
        var result: [(key: String, value: String)] = []
        for pair in list.split(separator: 59) {
            guard let equals = pair.firstIndex(of: 61) else { continue }
            result.append((LocaleParts.text(pair[..<equals]), LocaleParts.text(pair[(equals + 1)...])))
        }
        return result
    }

    /// uloc_getDisplayLanguage: the name of the language of an identifier. "en-US" gives "English"; an identifier
    /// with no language gives the name of "und" ("Unknown language"). A language with no name gives its code.
    public func displayLanguage(ofLocaleIdentifier identifier: String) -> String? {
        guard let parts = rawParts(identifier) else { return nil }
        let code = parts.language.isEmpty ? "und" : parts.language
        // A language that is a number has no name (as ICU4C: strtol of the code is not 0).
        let digits = code.drop(while: { $0 == " " || $0 == "+" || $0 == "-" }).prefix(while: { $0.isASCII && $0.isNumber })
        if digits.contains(where: { $0 != "0" }) { return code }
        if let found = languageName(code, form: 0) { return found }
        if let current = CodeNameLookup.currentLanguages[code], let found = languageName(current, form: 0) { return found }
        // Locale::createCanonical: an old code, or another form of the code.
        if let canonical = languageName(code, form: 15) ?? LocaleParts(code)?.name, let found = languageName(canonical, form: 0) { return found }
        return code
    }

    /// uloc_getDisplayScript: the name of the script of an identifier, alone: "zh-Hans" gives "Simplified Han".
    /// An identifier with no script gives "".
    public func displayScript(ofLocaleIdentifier identifier: String) -> String? {
        guard let parts = rawParts(identifier) else { return nil }
        if parts.script.isEmpty { return "" }
        let key = LocaleNamesFormatter.scriptKey(parts.script)
        return key.flatMap { scripts?.text(7 << 28 | $0) ?? scripts?.text($0) } ?? parts.script
    }

    /// The name of the script as a part of the name of a locale: "Simplified".
    func displayScriptInContext(_ script: String) -> String {
        if script.isEmpty { return "" }
        return LocaleNamesFormatter.scriptKey(script).flatMap { scripts?.text($0) } ?? script
    }

    func displayRegion(_ region: String) -> String {
        if region.isEmpty { return "" }
        if let found = LocaleNamesFormatter.regionKey(region).flatMap({ regions?.text($0) }) { return found }
        if let current = LocaleNamesFormatter.currentRegions[region], let found = LocaleNamesFormatter.regionKey(current).flatMap({ regions?.text($0) }) { return found }
        return region
    }

    /// uloc_getDisplayCountry: the name of the region of an identifier. "en-US" gives "United States"; no region gives "".
    public func displayRegion(ofLocaleIdentifier identifier: String) -> String? {
        rawParts(identifier).map { displayRegion($0.region) }
    }

    /// uloc_getDisplayVariant: the name of the variant of an identifier, or the variant in capital letters.
    public func displayVariant(ofLocaleIdentifier identifier: String) -> String? {
        rawParts(identifier).map { $0.variant.isEmpty ? "" : name(group: 0, $0.variant) ?? $0.variant }
    }

    /// uloc_getDisplayKeyword: the name of a keyword ("calendar" gives "Calendar"), or the keyword.
    public func displayKeyword(_ keyword: String) -> String {
        name(group: 1, keyword) ?? keyword
    }

    /// ulocimp_getKeywordValue of ICU4C: the value of a keyword in an identifier. "": the identifier does not have
    /// the keyword. nil: an error (a keyword with no "=", a character that a keyword or a value cannot have).
    func rawKeywordValue(_ identifier: String, _ keyword: String) -> String? {
        if keyword.isEmpty { return "" }
        guard keyword.utf8.allSatisfy({ LocaleParts.isLetter($0) || LocaleParts.isDigit($0) }) else { return nil }
        let wanted = Array(keyword.utf8).map(LocaleParts.lower)
        var bytes = Array(identifier.utf8)
        if LocaleParts.hasExtension(bytes), let converted = LocaleParts.forLanguageTag(bytes, { group, name in self.name(group: group, name) }), !converted.isEmpty {
            bytes = converted
        }
        var search = bytes.firstIndex(of: 64)
        while var start = search {
            start += 1
            guard let equals = bytes[start...].firstIndex(of: 61) else { return nil }
            while start < bytes.count && bytes[start] == 32 { start += 1 }
            var tail = equals
            while tail > start && bytes[tail - 1] == 32 { tail -= 1 }
            if start >= tail { return nil }
            guard bytes[start..<tail].allSatisfy({ LocaleParts.isLetter($0) || LocaleParts.isDigit($0) }) else { return nil }
            let name = bytes[start..<tail].map(LocaleParts.lower)
            search = bytes[equals...].firstIndex(of: 59)
            if name == wanted {
                var from = equals + 1
                while from < bytes.count && bytes[from] == 32 { from += 1 }
                var to = search ?? bytes.count
                while to > from && bytes[to - 1] == 32 { to -= 1 }
                if from >= to { return nil }
                guard bytes[from..<to].allSatisfy({ LocaleParts.isLetter($0) || LocaleParts.isDigit($0) || [95, 45, 43, 47].contains($0) }) else { return nil }
                return LocaleParts.text(bytes[from..<to])
            }
        }
        return ""
    }

    /// uloc_getDisplayKeywordValue: the name of the value that an identifier has for a keyword:
    /// "en@calendar=gregorian" and "calendar" give "Gregorian Calendar". No such keyword gives "".
    public func displayKeywordValue(ofLocaleIdentifier identifier: String, keyword: String) -> String? {
        guard let value = rawKeywordValue(identifier, keyword) else { return nil }
        if keyword.lowercased() == "currency" {
            // The name of the currency, from the caller. ICU4C finds a currency only by its code in capital letters.
            return (value == value.uppercased() ? currencyName?(value) : nil) ?? value
        }
        return value.isEmpty ? "" : name(group: 2, keyword + "/" + value) ?? value
    }

    /// uloc_getDisplayName: the name of a locale. "zh-Hans-CN" gives "Chinese (Simplified, China)",
    /// "en@calendar=gregorian" gives "English (Calendar=Gregorian Calendar)". nil: ICU4C does not take the identifier.
    public func displayName(ofLocaleIdentifier identifier: String) -> String? {
        // The text between "{0}" and "{1}" of the separator; the pattern of the locale.
        guard let first = separator.firstRange(of: "{0}"), let second = separator.firstRange(of: "{1}"), first.upperBound <= second.lowerBound else { return nil }
        let between = String(separator[first.upperBound..<second.lowerBound])
        guard let zero = pattern.firstRange(of: "{0}"), let one = pattern.firstRange(of: "{1}") else { return nil }
        let languageFirst = zero.lowerBound < one.lowerBound
        guard let parts = rawParts(identifier), let language = displayLanguage(ofLocaleIdentifier: identifier), let keywords = rawKeywords(identifier) else { return nil }
        func plain(_ text: String) -> String { text.replacing(open, with: replaceOpen).replacing(close, with: replaceClose) }
        var rest: [String] = []
        for text in [displayScriptInContext(parts.script), displayRegion(parts.region), parts.variant.isEmpty ? "" : name(group: 0, parts.variant) ?? parts.variant] where !text.isEmpty {
            rest.append(plain(text))
        }
        for (key, _) in keywords {
            let keyText = displayKeyword(key)
            guard let valueText = displayKeywordValue(ofLocaleIdentifier: identifier, keyword: key) else { return nil }
            let text = keyText.isEmpty ? valueText : valueText.isEmpty ? keyText : keyText + "=" + valueText
            if !text.isEmpty { rest.append(plain(text)) }
        }
        let remainder = rest.joined(separator: between)
        if language.isEmpty || remainder.isEmpty { return language + remainder }
        let (low, high) = languageFirst ? (zero, one) : (one, zero)
        return String(pattern[..<low.lowerBound]) + (languageFirst ? language : remainder) + String(pattern[low.upperBound..<high.lowerBound])
            + (languageFirst ? remainder : language) + String(pattern[high.upperBound...])
    }
}

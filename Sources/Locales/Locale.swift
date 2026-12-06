// A locale identifier read into its parts (question 25, decisions 214–216): BCP 47 only, as ICU4X's `Locale`
// (icu_locale_core): the syntax of UTS #35's unicode_locale_id, written back in its canonical syntax (the case of each
// subtag, variants, attributes, keywords and extensions sorted, a keyword's "true" left out). No data: likely subtags
// and canonical forms (aliases) are the product LocaleTransforms. A building block of its own: the formatters take a
// `String` or a `LocaleIdentifier`, and an app that has read a `Locale` passes its `identifier` (decision 216).
// Size: the parts are kept as sorted lists of strings with one small sort of its own, not dictionaries and sets, whose
// specialized code was 23.5 KB of the module's 55 KB (measured 2026-12-06, Scripts/app-size.py locale-parse).

/// Why an identifier is not a locale identifier of BCP 47 (ICU4X's ParseError).
public enum LocaleParseError: Error, Sendable, Equatable {
    /// The first subtag is not a language: 2–3 or 5–8 letters ("en_US", "Arab-US", "").
    case invalidLanguage
    /// A subtag of the language identifier is not a script, a region or a variant, or a variant repeats ("en-US-",
    /// "pl-Latn-12", "en-fonipa-fonipa").
    case invalidSubtag
    /// An extension is empty or has a subtag that it cannot have ("da-u", "und-t-m0", "en-x-waytoolongkey").
    case invalidExtension
    /// An extension's singleton repeats ("de-u-ca-gregory-u-hc-h12").
    case duplicatedExtension
}

/// A locale identifier of BCP 47 read into its parts, as UTS #35 defines them: "sr-Latn-RS-u-ca-gregory" is the
/// language sr, the script Latn, the region RS and the keyword ca with the value gregory. Reading checks the syntax
/// (not whether CLDR knows the subtags) and gives the parts in their canonical case; `identifier` is the canonical
/// form ("EN-us-u-ca-gregory" gives "en-US-u-ca-gregory"). Not ICU4C's form: "sr_Latn_RS@calendar=gregorian" is not a
/// locale identifier here.
///
/// ```swift
/// let locale = try Locale("sr-Latn-RS-u-ca-gregory")
/// locale.language        // "sr"
/// locale.region          // "RS"
/// locale.keyword("ca")   // "gregory"
/// DateTimeFormatter(.yearMonthDay(.long), locale: locale.identifier)
/// ```
public final class Locale: Sendable, Hashable, CustomStringConvertible {
    /// The language subtag in small letters: "en", "lij"; "und" when the identifier names none ("und-Latn").
    public let language: String
    /// The script subtag in title case ("Latn"), or nil.
    public let script: String?
    /// The region subtag in capitals ("US") or 3 digits ("419"), or nil.
    public let region: String?
    /// The variant subtags in small letters, sorted ("en-scouse-fonipa" has fonipa and scouse).
    public let variants: [String]
    /// The attributes of the Unicode extension (-u-), sorted, each once.
    public let attributes: [String]
    /// The keywords of the Unicode extension (-u-), sorted by key: ("ca", "gregory"), ("ca", "islamic-civil"); a key
    /// written without a value has the value "true" ("en-u-kn" has ("kn", "true")). A key that repeats keeps its first value.
    public let keywords: [(key: String, value: String)]
    /// The language of the transformed-content extension (-t-) in its canonical form, all in small letters ("es-ar"),
    /// or nil.
    public let transformLanguage: String?
    /// The fields of the transformed-content extension (-t-), sorted by key: ("h0", "hybrid"), ("m0", "true").
    public let transformFields: [(key: String, value: String)]
    /// The other extensions (not -u-, -t- or -x-), sorted by their singleton: "en-a-bar" has ("a", ["bar"]).
    public let otherExtensions: [(singleton: String, subtags: [String])]
    /// The private-use subtags (-x-) in small letters: "en-x-private-foobar" has private and foobar.
    public let privateUse: [String]
    /// The identifier in BCP 47's canonical syntax: "en-US-u-ca-gregory".
    public let identifier: String

    /// Reads a locale identifier of BCP 47 ("sr-Latn-RS", "de-CH-1996", "es-419", "en-US-u-ca-buddhist-x-foo");
    /// throws for one that is not ("en_US", "en-US-", "Arab-US").
    public convenience init(_ identifier: String) throws(LocaleParseError) {
        self.init(try LocaleSyntax(Array(identifier.utf8)))
    }

    /// A locale of parts that are already checked and in canonical case (LocaleTransforms' results).
    package init(_ parsed: LocaleSyntax) {
        /// "key-value" as (key, value); a key alone has the value "true".
        func pair(_ entry: String) -> (String, String) {
            guard let dash = entry.utf8.firstIndex(of: UInt8(ascii: "-")) else { return (entry, "true") }
            return (String(entry[..<dash]), String(entry[entry.utf8.index(after: dash)...]))
        }
        language = parsed.language
        script = parsed.script
        region = parsed.region
        variants = parsed.variants
        attributes = parsed.attributes
        keywords = parsed.keywords.map(pair)
        transformLanguage = parsed.transformLanguage
        transformFields = parsed.transformFields.map(pair)
        otherExtensions = parsed.others.map { entry in
            let subtags = LocaleSyntax.subtags(Array(entry.utf8)).map(LocaleSyntax.text)
            return (subtags[0], Array(subtags.dropFirst()))
        }
        privateUse = parsed.privateUse
        identifier = parsed.canonical
    }

    /// A locale from its parts, each checked (ICU4C's LocaleBuilder, as validating initializers): `language` 2–3 or 5–8
    /// letters ("und": none), `script` 4 letters, `region` 2 letters or 3 digits, each variant 5–8 letters and digits
    /// or a digit and 3 more, each keyword a key of a digit or letter and a letter with a value of subtags of 3–8
    /// letters and digits ("islamic-civil"; "true" or "": the key alone). Throws for a part that is not one.
    public convenience init(language: String, script: String? = nil, region: String? = nil, variants: [String] = [],
                            keywords: KeyValuePairs<String, String> = [:]) throws(LocaleParseError) {
        /// One subtag of the form `isForm` checks, or `error`.
        func part(_ subtag: String, _ isForm: ([UInt8]) -> Bool, _ error: LocaleParseError) throws(LocaleParseError) -> String {
            guard isForm(Array(subtag.utf8)) else { throw error }
            return "-" + subtag
        }
        var text = String(try part(language, LocaleSyntax.isLanguage, .invalidLanguage).dropFirst())
        if let script { text += try part(script, LocaleSyntax.isScript, .invalidSubtag) }
        if let region { text += try part(region, LocaleSyntax.isRegion, .invalidSubtag) }
        for variant in variants { text += try part(variant, LocaleSyntax.isVariant, .invalidSubtag) }
        if !keywords.isEmpty { text += "-u" }
        for (key, value) in keywords {
            text += try part(key, LocaleSyntax.isKey, .invalidExtension)
            if !value.isEmpty {
                for subtag in LocaleSyntax.subtags(Array(value.utf8)) {
                    text += try part(LocaleSyntax.text(subtag), LocaleSyntax.isType, .invalidExtension)
                }
            }
        }
        try self.init(text as String)
    }

    /// The value of a keyword of the Unicode extension ("ca" gives "gregory"), or nil.
    public func keyword(_ key: String) -> String? { keywords.first { $0.key == key }?.value }

    /// The language identifier: the language, script, region and variants, without extensions ("sr-Latn-RS").
    public var languageIdentifier: String {
        ([language] + [script, region].compactMap { $0 } + variants).joined(separator: "-")
    }

    public var description: String { identifier }

    public static func == (left: Locale, right: Locale) -> Bool { left.identifier == right.identifier }

    public func hash(into hasher: inout Hasher) { hasher.combine(identifier) }
}

/// The reading of an identifier (UTS #35 unicode_locale_id, BCP 47 syntax): the parts in canonical case and order.
/// Package-wide: LocaleTransforms changes its parts (likely subtags, aliases) and writes the result with the same code.
/// A final class (the project's copy rule: no value witnesses for its strings). The keywords, transform fields and
/// other extensions are entries "key-value", "h0-hybrid", "a-bar-baz": sorted as strings, they are sorted by key.
package final class LocaleSyntax {
    package var language = "und", script: String? = nil, region: String? = nil, variants: [String] = []
    package var attributes: [String] = [], keywords: [String] = []
    package var transformLanguage: String? = nil, transformFields: [String] = []
    package var others: [String] = [], privateUse: [String] = []

    package init() {}

    package init(_ bytes: [UInt8]) throws(LocaleParseError) {
        let subtags = LocaleSyntax.subtags(bytes)
        var at = 0
        try readLanguageIdentifier(subtags, &at)
        var seen: UInt64 = 0
        while at < subtags.count {
            // Each part ends before a subtag of 1 character, or at the end: this is a singleton.
            let letter = LocaleSyntax.lower(subtags[at][0])
            guard LocaleSyntax.isAlphanumeric(letter) else { throw .invalidExtension }
            let bit = UInt64(1) << UInt64(LocaleSyntax.isDigit(letter) ? letter - 0x30 : letter - 0x61 + 10)
            guard seen & bit == 0 else { throw .duplicatedExtension }
            seen |= bit
            at += 1
            switch letter {
            case UInt8(ascii: "u"): try readUnicode(subtags, &at)
            case UInt8(ascii: "t"): try readTransform(subtags, &at)
            case UInt8(ascii: "x"):
                guard at < subtags.count else { throw .invalidExtension }
                while at < subtags.count {
                    let subtag = subtags[at]
                    guard subtag.count >= 1 && subtag.count <= 8, subtag.allSatisfy(LocaleSyntax.isAlphanumeric) else { throw .invalidExtension }
                    privateUse.append(LocaleSyntax.lowered(subtag))
                    at += 1
                }
            default:
                var entry = LocaleSyntax.text([letter])
                while at < subtags.count, subtags[at].count != 1 {
                    let subtag = subtags[at]
                    guard subtag.count >= 2 && subtag.count <= 8, subtag.allSatisfy(LocaleSyntax.isAlphanumeric) else { throw .invalidExtension }
                    entry += "-" + LocaleSyntax.lowered(subtag)
                    at += 1
                }
                guard entry.utf8.count > 1 else { throw .invalidExtension }
                others.append(entry)
            }
        }
        LocaleSyntax.sort(&attributes)
        LocaleSyntax.sort(&keywords)
        LocaleSyntax.sort(&transformFields)
        LocaleSyntax.sort(&others)
    }

    /// The language identifier from `subtags[at...]`: a language, then a script, a region and variants, each if there.
    /// `inTransform`: the language of a transformed-content extension, which fields may follow.
    func readLanguageIdentifier(_ subtags: [[UInt8]], _ at: inout Int, inTransform: Bool = false) throws(LocaleParseError) {
        guard at < subtags.count, LocaleSyntax.isLanguage(subtags[at]) else { throw .invalidLanguage }
        language = LocaleSyntax.lowered(subtags[at])
        at += 1
        if at < subtags.count, LocaleSyntax.isScript(subtags[at]) {
            let subtag = subtags[at]
            script = LocaleSyntax.text([LocaleSyntax.upper(subtag[0])] + subtag.dropFirst().map(LocaleSyntax.lower))
            at += 1
        }
        if at < subtags.count, LocaleSyntax.isRegion(subtags[at]) {
            region = LocaleSyntax.text(subtags[at].map(LocaleSyntax.upper))
            at += 1
        }
        while at < subtags.count, LocaleSyntax.isVariant(subtags[at]) {
            let variant = LocaleSyntax.lowered(subtags[at])
            guard !variants.contains(variant) else { throw .invalidSubtag }
            variants.append(variant)
            at += 1
        }
        LocaleSyntax.sort(&variants)
        // What follows is an extension's singleton or nothing (or, in a transformed-content extension, its fields).
        if !inTransform, at < subtags.count, subtags[at].count != 1 { throw .invalidSubtag }
    }

    /// The Unicode extension after "-u-": attributes, then keywords (a key and its value's subtags).
    func readUnicode(_ subtags: [[UInt8]], _ at: inout Int) throws(LocaleParseError) {
        var any = false
        while at < subtags.count, subtags[at].count != 1, LocaleSyntax.isType(subtags[at]) {
            let attribute = LocaleSyntax.lowered(subtags[at])
            if !attributes.contains(attribute) { attributes.append(attribute) }
            at += 1
            any = true
        }
        while at < subtags.count, subtags[at].count != 1 {
            guard LocaleSyntax.isKey(subtags[at]) else { throw .invalidExtension }
            let key = LocaleSyntax.lowered(subtags[at])
            at += 1
            var entry = key
            while at < subtags.count, subtags[at].count != 1, !LocaleSyntax.isKey(subtags[at]) {
                guard LocaleSyntax.isType(subtags[at]) else { throw .invalidExtension }
                entry += "-" + LocaleSyntax.lowered(subtags[at])
                at += 1
            }
            if entry == key + "-true" { entry = key }    // UTS #35's canonical syntax leaves "true" out
            if !keywords.contains(where: { LocaleSyntax.key(of: $0) == key }) { keywords.append(entry) }
            any = true
        }
        guard any else { throw .invalidExtension }
    }

    /// The transformed-content extension after "-t-": a language identifier, then fields (a key of a letter and a
    /// digit, and a value of one or more subtags).
    func readTransform(_ subtags: [[UInt8]], _ at: inout Int) throws(LocaleParseError) {
        var any = false
        if at < subtags.count, LocaleSyntax.isLanguage(subtags[at]) {
            let inner = LocaleSyntax()
            do { try inner.readLanguageIdentifier(subtags, &at, inTransform: true) } catch { throw .invalidExtension }
            transformLanguage = inner.languageIdentifier.lowercased()
            any = true
        }
        while at < subtags.count, subtags[at].count != 1 {
            let key = subtags[at]
            guard key.count == 2, LocaleSyntax.isLetter(key[0]), LocaleSyntax.isDigit(key[1]) else { throw .invalidExtension }
            at += 1
            var entry = LocaleSyntax.lowered(key)
            let name = entry
            while at < subtags.count, subtags[at].count >= 3, LocaleSyntax.isType(subtags[at]) {
                entry += "-" + LocaleSyntax.lowered(subtags[at])
                at += 1
            }
            guard entry != name else { throw .invalidExtension }
            if !transformFields.contains(where: { LocaleSyntax.key(of: $0) == name }) { transformFields.append(entry) }
            any = true
        }
        guard any else { throw .invalidExtension }
    }

    package var languageIdentifier: String { ([language] + [script, region].compactMap { $0 } + variants).joined(separator: "-") }

    /// The identifier in canonical syntax: extensions by their singleton, private use last.
    package var canonical: String {
        var parts = others
        if !attributes.isEmpty || !keywords.isEmpty { parts.append((["u"] + attributes + keywords).joined(separator: "-")) }
        if transformLanguage != nil || !transformFields.isEmpty {
            parts.append((["t"] + [transformLanguage].compactMap { $0 } + transformFields).joined(separator: "-"))
        }
        LocaleSyntax.sort(&parts)
        var text = ([languageIdentifier] + parts).joined(separator: "-")
        if !privateUse.isEmpty { text += "-x-" + privateUse.joined(separator: "-") }
        return text
    }

    // MARK: Helpers

    /// The subtags of an identifier, between "-" (empty ones too: "en--US" has an empty subtag).
    package static func subtags(_ bytes: [UInt8]) -> [[UInt8]] {
        var result: [[UInt8]] = [[]]
        for byte in bytes {
            if byte == UInt8(ascii: "-") { result.append([]) } else { result[result.count - 1].append(byte) }
        }
        return result
    }

    /// The key of an entry "key-value".
    package static func key(of entry: String) -> Substring { entry[..<(entry.utf8.firstIndex(of: UInt8(ascii: "-")) ?? entry.endIndex)] }

    /// Sorts a short list in place (an insertion sort: one small function instead of the standard library's sort,
    /// specialized for each type).
    package static func sort(_ list: inout [String]) {
        guard list.count > 1 else { return }
        for i in 1..<list.count {
            let item = list[i]
            var j = i
            while j > 0 && list[j - 1] > item { list[j] = list[j - 1]; j -= 1 }
            list[j] = item
        }
    }

    static func isLetter(_ byte: UInt8) -> Bool { (byte | 0x20) >= 0x61 && (byte | 0x20) <= 0x7A }
    static func isDigit(_ byte: UInt8) -> Bool { byte >= 0x30 && byte <= 0x39 }
    static func isAlphanumeric(_ byte: UInt8) -> Bool { isLetter(byte) || isDigit(byte) }
    static func lower(_ byte: UInt8) -> UInt8 { byte >= 0x41 && byte <= 0x5A ? byte + 0x20 : byte }
    static func upper(_ byte: UInt8) -> UInt8 { byte >= 0x61 && byte <= 0x7A ? byte - 0x20 : byte }
    package static func text(_ bytes: [UInt8]) -> String { String(decoding: bytes, as: UTF8.self) }
    static func lowered(_ bytes: [UInt8]) -> String { text(bytes.map(lower)) }

    // The forms of subtags (UTS #35, "Unicode locale identifier").

    /// unicode_language_subtag: 2–3 or 5–8 letters.
    package static func isLanguage(_ s: [UInt8]) -> Bool { (s.count >= 2 && s.count <= 3 || s.count >= 5 && s.count <= 8) && s.allSatisfy(isLetter) }
    /// unicode_script_subtag: 4 letters.
    package static func isScript(_ s: [UInt8]) -> Bool { s.count == 4 && s.allSatisfy(isLetter) }
    /// unicode_region_subtag: 2 letters or 3 digits.
    package static func isRegion(_ s: [UInt8]) -> Bool { s.count == 2 && s.allSatisfy(isLetter) || s.count == 3 && s.allSatisfy(isDigit) }
    /// unicode_variant_subtag: 5–8 letters and digits, or a digit and 3 letters and digits.
    package static func isVariant(_ s: [UInt8]) -> Bool {
        s.allSatisfy(isAlphanumeric) && (s.count >= 5 && s.count <= 8 || s.count == 4 && isDigit(s[0]))
    }
    /// A key of the Unicode extension: a letter or digit, then a letter.
    package static func isKey(_ s: [UInt8]) -> Bool { s.count == 2 && isAlphanumeric(s[0]) && isLetter(s[1]) }
    /// A subtag of a value (or an attribute) of the Unicode extension: 3–8 letters and digits.
    package static func isType(_ s: [UInt8]) -> Bool { s.count >= 3 && s.count <= 8 && s.allSatisfy(isAlphanumeric) }
}

// A locale identifier read into its parts (question 25, decisions 214–216): BCP 47 only, as ICU4X's `Locale`
// (icu_locale_core): the syntax of UTS #35's unicode_locale_id, written back in its canonical syntax (the case of each
// subtag, variants, attributes, keywords and extensions sorted, a keyword's "true" left out). No data: likely subtags
// and canonical forms (aliases) are the product LikelySubtags. A building block of its own: the formatters take a
// `String` or a `LocaleIdentifier`, and an app that has read a `Locale` passes its `identifier` (decision 216).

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
/// locale identifier here (decision 214).
///
/// ```swift
/// let locale = try Locale("sr-Latn-RS-u-ca-gregory")
/// locale.language        // "sr"
/// locale.region          // "RS"
/// locale.keywords["ca"]  // "gregory"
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
    /// The keywords of the Unicode extension (-u-): key to value ("ca": "gregory", "ca": "islamic-civil"); a key
    /// written without a value has the value "true" ("en-u-kn": "kn": "true"). The first value of a key that repeats.
    public let keywords: [String: String]
    /// The language of the transformed-content extension (-t-) in its canonical form, all in small letters ("es-ar"),
    /// or nil.
    public let transformLanguage: String?
    /// The fields of the transformed-content extension (-t-): key to value ("h0": "hybrid", "m0": "true").
    public let transformFields: [String: String]
    /// The other extensions (not -u-, -t- or -x-), by their singleton: "en-a-bar" has "a": ["bar"].
    public let otherExtensions: [String: [String]]
    /// The private-use subtags (-x-) in small letters: "en-x-private-foobar" has private and foobar.
    public let privateUse: [String]
    /// The identifier in BCP 47's canonical syntax: "en-US-u-ca-gregory".
    public let identifier: String

    /// Reads a locale identifier of BCP 47 ("sr-Latn-RS", "de-CH-1996", "es-419", "en-US-u-ca-buddhist-x-foo");
    /// throws for one that is not ("en_US", "en-US-", "Arab-US").
    public init(_ identifier: String) throws(LocaleParseError) {
        let parsed = try LocaleSyntax(Array(identifier.utf8))
        language = parsed.language
        script = parsed.script
        region = parsed.region
        variants = parsed.variants
        attributes = parsed.attributes
        keywords = Dictionary(uniqueKeysWithValues: parsed.keywords.map { ($0.key, $0.value) })
        transformLanguage = parsed.transformLanguage
        transformFields = Dictionary(uniqueKeysWithValues: parsed.transformFields.map { ($0.key, $0.value) })
        otherExtensions = Dictionary(uniqueKeysWithValues: parsed.others.map { ($0.singleton, $0.subtags) })
        privateUse = parsed.privateUse
        self.identifier = parsed.canonical
    }

    /// A locale from its parts, each checked (ICU4C's LocaleBuilder, as validating initializers): `language` 2–3 or 5–8
    /// letters ("und": none), `script` 4 letters, `region` 2 letters or 3 digits, each variant 5–8 letters and digits
    /// or a digit and 3 more, each keyword a key of a digit or letter and a letter with a value of subtags of 3–8
    /// letters and digits ("islamic-civil"; "true" or "": the key alone). Throws for a part that is not one.
    public convenience init(language: String, script: String? = nil, region: String? = nil, variants: [String] = [],
                            keywords: [String: String] = [:]) throws(LocaleParseError) {
        func single(_ subtag: String, _ error: LocaleParseError) throws(LocaleParseError) -> String {
            if subtag.isEmpty || subtag.utf8.contains(UInt8(ascii: "-")) { throw error }
            return subtag
        }
        var text = try single(language, .invalidLanguage)
        // Each part must be what its place reads: a script that is not one would be read as something else.
        if let script { text += "-" + (try single(script, .invalidSubtag)); guard LocaleSyntax.isScript(Array(script.utf8)) else { throw .invalidSubtag } }
        if let region { text += "-" + (try single(region, .invalidSubtag)); guard LocaleSyntax.isRegion(Array(region.utf8)) else { throw .invalidSubtag } }
        for variant in variants {
            text += "-" + (try single(variant, .invalidSubtag))
            guard LocaleSyntax.isVariant(Array(variant.utf8)) else { throw .invalidSubtag }
        }
        if !keywords.isEmpty {
            text += "-u"
            for (key, value) in keywords {
                guard key.utf8.count == 2, LocaleSyntax.isKey(Array(key.utf8)) else { throw .invalidExtension }
                text += "-" + key
                if !value.isEmpty {
                    let subtags = value.utf8.split(separator: UInt8(ascii: "-"), omittingEmptySubsequences: false)
                    guard subtags.allSatisfy({ LocaleSyntax.isType(Array($0)) }) else { throw .invalidExtension }
                    text += "-" + value
                }
            }
        }
        try self.init(text)
    }

    /// The language identifier: the language, script, region and variants, without extensions ("sr-Latn-RS").
    public var languageIdentifier: String {
        ([language] + [script, region].compactMap { $0 } + variants).joined(separator: "-")
    }

    public var description: String { identifier }

    public static func == (left: Locale, right: Locale) -> Bool { left.identifier == right.identifier }

    public func hash(into hasher: inout Hasher) { hasher.combine(identifier) }
}

/// The reading of an identifier (UTS #35 unicode_locale_id, BCP 47 syntax): the parts in canonical case and order.
/// Package-wide, so that the canonical form of a language identifier (the transformed-content extension's language,
/// and the likely subtags) is read by the same code.
package struct LocaleSyntax {
    package var language = "und", script: String? = nil, region: String? = nil, variants: [String] = []
    package var attributes: [String] = [], keywords: [(key: String, value: String)] = []
    package var transformLanguage: String? = nil, transformFields: [(key: String, value: String)] = []
    package var others: [(singleton: String, subtags: [String])] = [], privateUse: [String] = []

    package init(_ bytes: [UInt8]) throws(LocaleParseError) {
        let subtags = bytes.split(separator: UInt8(ascii: "-"), omittingEmptySubsequences: false).map { Array($0) }
        var at = 0
        try readLanguageIdentifier(subtags, &at)
        var seen: Set<UInt8> = []
        while at < subtags.count {
            // Each part ends before a subtag of 1 character, or at the end: this is a singleton.
            let singleton = subtags[at]
            guard LocaleSyntax.isAlphanumeric(singleton[0]) else { throw .invalidExtension }
            let letter = LocaleSyntax.lower(singleton[0])
            guard seen.insert(letter).inserted else { throw .duplicatedExtension }
            at += 1
            switch letter {
            case UInt8(ascii: "u"): try readUnicode(subtags, &at)
            case UInt8(ascii: "t"): try readTransform(subtags, &at)
            case UInt8(ascii: "x"):
                guard at < subtags.count else { throw .invalidExtension }
                while at < subtags.count {
                    let subtag = subtags[at]
                    guard (1...8).contains(subtag.count), subtag.allSatisfy(LocaleSyntax.isAlphanumeric) else { throw .invalidExtension }
                    privateUse.append(LocaleSyntax.text(subtag.map(LocaleSyntax.lower)))
                    at += 1
                }
            default:
                var values: [String] = []
                while at < subtags.count, subtags[at].count != 1 {
                    let subtag = subtags[at]
                    guard (2...8).contains(subtag.count), subtag.allSatisfy(LocaleSyntax.isAlphanumeric) else { throw .invalidExtension }
                    values.append(LocaleSyntax.text(subtag.map(LocaleSyntax.lower)))
                    at += 1
                }
                guard !values.isEmpty else { throw .invalidExtension }
                others.append((LocaleSyntax.text([letter]), values))
            }
        }
        attributes = Array(Set(attributes)).sorted()
        keywords.sort { $0.key < $1.key }
        transformFields.sort { $0.key < $1.key }
        others.sort { $0.singleton < $1.singleton }
    }

    /// The language identifier from `subtags[at...]`: a language, then a script, a region and variants, each if there.
    /// `inTransform`: the language of a transformed-content extension, which fields may follow.
    mutating func readLanguageIdentifier(_ subtags: [[UInt8]], _ at: inout Int, inTransform: Bool = false) throws(LocaleParseError) {
        guard at < subtags.count, LocaleSyntax.isLanguage(subtags[at]) else { throw .invalidLanguage }
        language = LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower))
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
            let variant = LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower))
            guard !variants.contains(variant) else { throw .invalidSubtag }
            variants.append(variant)
            at += 1
        }
        variants.sort()
        // What follows is an extension's singleton or nothing (or, in a transformed-content extension, its fields).
        if !inTransform, at < subtags.count, subtags[at].count != 1 { throw .invalidSubtag }
    }

    /// The Unicode extension after "-u-": attributes, then keywords (a key and its value's subtags).
    mutating func readUnicode(_ subtags: [[UInt8]], _ at: inout Int) throws(LocaleParseError) {
        var any = false
        while at < subtags.count, subtags[at].count != 1, LocaleSyntax.isType(subtags[at]) {
            attributes.append(LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower)))
            at += 1
            any = true
        }
        while at < subtags.count, subtags[at].count != 1 {
            guard LocaleSyntax.isKey(subtags[at]) else { throw .invalidExtension }
            let key = LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower))
            at += 1
            var value: [String] = []
            while at < subtags.count, subtags[at].count != 1, !LocaleSyntax.isKey(subtags[at]) {
                guard LocaleSyntax.isType(subtags[at]) else { throw .invalidExtension }
                value.append(LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower)))
                at += 1
            }
            if !keywords.contains(where: { $0.key == key }) {
                keywords.append((key, value.isEmpty ? "true" : value.joined(separator: "-")))
            }
            any = true
        }
        guard any else { throw .invalidExtension }
    }

    /// The transformed-content extension after "-t-": a language identifier, then fields (a key of a letter and a
    /// digit, and a value of one or more subtags).
    mutating func readTransform(_ subtags: [[UInt8]], _ at: inout Int) throws(LocaleParseError) {
        var any = false
        if at < subtags.count, LocaleSyntax.isLanguage(subtags[at]) {
            var inner = LocaleSyntax()
            do { try inner.readLanguageIdentifier(subtags, &at, inTransform: true) } catch { throw .invalidExtension }
            transformLanguage = inner.languageIdentifier.lowercased()
            any = true
        }
        while at < subtags.count, subtags[at].count != 1 {
            let key = subtags[at]
            guard key.count == 2, LocaleSyntax.isLetter(key[0]), LocaleSyntax.isDigit(key[1]) else { throw .invalidExtension }
            at += 1
            var value: [String] = []
            while at < subtags.count, subtags[at].count >= 3, LocaleSyntax.isType(subtags[at]) {
                value.append(LocaleSyntax.text(subtags[at].map(LocaleSyntax.lower)))
                at += 1
            }
            guard !value.isEmpty else { throw .invalidExtension }
            let name = LocaleSyntax.text(key.map(LocaleSyntax.lower))
            if !transformFields.contains(where: { $0.key == name }) { transformFields.append((name, value.joined(separator: "-"))) }
            any = true
        }
        guard any else { throw .invalidExtension }
    }

    private init() {}

    package var languageIdentifier: String { ([language] + [script, region].compactMap { $0 } + variants).joined(separator: "-") }

    /// The identifier in canonical syntax: extensions by their singleton, private use last; a -u- keyword's "true" left out.
    package var canonical: String {
        var parts: [(String, String)] = others.map { ($0.singleton, $0.singleton + "-" + $0.subtags.joined(separator: "-")) }
        if !attributes.isEmpty || !keywords.isEmpty {
            let keys = keywords.map { $0.value == "true" ? $0.key : $0.key + "-" + $0.value }
            parts.append(("u", (["u"] + attributes + keys).joined(separator: "-")))
        }
        if transformLanguage != nil || !transformFields.isEmpty {
            parts.append(("t", (["t"] + [transformLanguage].compactMap { $0 } + transformFields.map { $0.key + "-" + $0.value }).joined(separator: "-")))
        }
        parts.sort { $0.0 < $1.0 }
        var text = ([languageIdentifier] + parts.map(\.1)).joined(separator: "-")
        if !privateUse.isEmpty { text += "-x-" + privateUse.joined(separator: "-") }
        return text
    }

    // MARK: The forms of subtags (UTS #35, "Unicode locale identifier")

    static func isLetter(_ byte: UInt8) -> Bool { (byte | 0x20) >= 0x61 && (byte | 0x20) <= 0x7A }
    static func isDigit(_ byte: UInt8) -> Bool { byte >= 0x30 && byte <= 0x39 }
    static func isAlphanumeric(_ byte: UInt8) -> Bool { isLetter(byte) || isDigit(byte) }
    static func lower(_ byte: UInt8) -> UInt8 { byte >= 0x41 && byte <= 0x5A ? byte + 0x20 : byte }
    static func upper(_ byte: UInt8) -> UInt8 { byte >= 0x61 && byte <= 0x7A ? byte - 0x20 : byte }
    static func text(_ bytes: [UInt8]) -> String { String(decoding: bytes, as: UTF8.self) }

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

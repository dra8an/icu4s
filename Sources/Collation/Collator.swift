// The public face of collation in icu4s (decision 129): a collator for a locale, from the data of the app (the kind
// collation, ICU4C 80's root data and tailorings), with the engine of the user's collation branch of swift-foundation
// (RootCollator) and the NFD of the module Normalization. As ICU4X's Collator and CollatorOptions. The public API is a
// draft for the user's review (Docs: "New components 2026-11-20").

import Core
import Normalization

extension CollationTables: @unchecked @retroactive Sendable {}
extension CollationTypeTables: @unchecked @retroactive Sendable {}

/// Compares and sorts strings in the order of a language: "ä" after "a" in German, after "z" in Swedish; "ch" after "h" in
/// Slovak. ICU4X's Collator.
public struct Collator: Sendable {
    /// The settings of the comparison; nil: the locale's own (ICU4X's CollatorOptions, ICU4C's attributes).
    public struct Options: Sendable, Hashable {
        /// How many levels of difference count (ICU4C's UCOL_STRENGTH).
        public enum Strength: Sendable, Hashable {
            /// Base letters only: "a" = "á" = "A".
            case primary
            /// And accents: "a" < "á", "a" = "A".
            case secondary
            /// And case and variants: "a" < "A" (the default).
            case tertiary
            /// And, with `ignoresPunctuation`, the spaces and punctuation that the first levels ignored.
            case quaternary
            /// And the code points, when all else is equal.
            case identical
        }

        /// Which case sorts first when two strings differ only in case (ICU4C's UCOL_CASE_FIRST).
        public enum CaseFirst: Sendable, Hashable {
            /// The order of the data: lowercase first in most locales.
            case off
            /// Lowercase first: "a" < "A".
            case lowerFirst
            /// Uppercase first: "A" < "a" (Danish does it).
            case upperFirst
        }

        /// Which characters "shifted" ignores: up to spaces, punctuation (the default), symbols, currency symbols.
        public enum MaxVariable: Sendable, Hashable {
            /// Spaces only.
            case space
            /// Spaces and punctuation (the default).
            case punctuation
            /// Spaces, punctuation and symbols.
            case symbol
            /// Spaces, punctuation, symbols and currency symbols.
            case currency
        }

        /// How many levels of difference count; nil: the locale's (tertiary in most).
        public var strength: Strength?
        /// True: spaces and punctuation are ignored at the first levels ("shifted"; ICU4C's alternate handling).
        public var ignoresPunctuation: Bool?
        /// Which characters `ignoresPunctuation` ignores; nil: the locale's (spaces and punctuation).
        public var maxVariable: MaxVariable?
        /// Which case sorts first; nil: the locale's.
        public var caseFirst: CaseFirst?
        /// A level of case of its own, between accents and the rest.
        public var caseLevel: Bool?
        /// Digits as numbers: "2" < "10".
        public var numeric: Bool?
        /// Accents compared from the end of the string (French of Canada does it).
        public var backwardSecondary: Bool?

        /// Options; each one that is nil is the locale's own.
        public init(strength: Strength? = nil, ignoresPunctuation: Bool? = nil, maxVariable: MaxVariable? = nil, caseFirst: CaseFirst? = nil,
                    caseLevel: Bool? = nil, numeric: Bool? = nil, backwardSecondary: Bool? = nil) {
            (self.strength, self.ignoresPunctuation, self.maxVariable, self.caseFirst) = (strength, ignoresPunctuation, maxVariable, caseFirst)
            (self.caseLevel, self.numeric, self.backwardSecondary) = (caseLevel, numeric, backwardSecondary)
        }

        // Decision 164.
        /// The options of the identifier's keywords (ICU4C's setAttributesFromKeywords): "-u-ks-", "-u-ka-",
        /// "-u-kv-", "-u-kf-", "-u-kc-", "-u-kn-", "-u-kb-" and ICU4C's "@colStrength=...", ... They are the locale's own
        /// values: an option given as an argument wins. A value that ICU4C refuses (its ucol_open fails) is ignored, as
        /// are "-u-kk-" (the text is always normalized, which gives the same order) and "-u-kr-" (reordering is not built).
        static func keywords(of identifier: String) -> Options {
            // No "@" and no part of one letter ("-u-"): no keywords, without parsing the identifier (S2, 2026-11-24).
            if !hasKeywords(identifier) { return Options() }
            let values = LocaleKeywords(identifier).values
            func value(_ key: String, _ legacy: String) -> String? { values[key] ?? values[legacy] }
            func flag(_ key: String, _ legacy: String) -> Bool? {
                switch value(key, legacy) {
                case "true", "yes": return true
                case "false", "no": return false
                default: return nil
                }
            }
            var options = Options()
            switch value("ks", "colstrength") {
            case "level1", "primary": options.strength = .primary
            case "level2", "secondary": options.strength = .secondary
            case "level3", "tertiary": options.strength = .tertiary
            case "level4", "quaternary": options.strength = .quaternary
            case "identic", "identical": options.strength = .identical
            default: break
            }
            switch value("ka", "colalternate") {
            case "shifted": options.ignoresPunctuation = true
            case "noignore", "non-ignorable": options.ignoresPunctuation = false
            default: break
            }
            switch values["kv"] {
            case "space": options.maxVariable = .space
            case "punct": options.maxVariable = .punctuation
            case "symbol": options.maxVariable = .symbol
            case "currency": options.maxVariable = .currency
            default: break
            }
            switch value("kf", "colcasefirst") {
            case "upper": options.caseFirst = .upperFirst
            case "lower": options.caseFirst = .lowerFirst
            case "false", "no": options.caseFirst = .off
            default: break
            }
            options.caseLevel = flag("kc", "colcaselevel")
            options.numeric = flag("kn", "colnumeric")
            options.backwardSecondary = flag("kb", "colbackwards")
            return options
        }

        /// These options over others (an argument over the identifier's keywords).
        func over(_ others: Options) -> Options {
            Options(strength: strength ?? others.strength, ignoresPunctuation: ignoresPunctuation ?? others.ignoresPunctuation,
                    maxVariable: maxVariable ?? others.maxVariable, caseFirst: caseFirst ?? others.caseFirst,
                    caseLevel: caseLevel ?? others.caseLevel, numeric: numeric ?? others.numeric,
                    backwardSecondary: backwardSecondary ?? others.backwardSecondary)
        }

        /// The engine's options: the locale's, with these over them.
        func applied(to defaults: CollationOptions) -> CollationOptions {
            var options = defaults
            if let strength {
                switch strength {
                case .primary: options.strength = .primary
                case .secondary: options.strength = .secondary
                case .tertiary: options.strength = .tertiary
                case .quaternary: options.strength = .quaternary
                case .identical: options.strength = .identical
                }
            }
            if let ignoresPunctuation { options.alternate = ignoresPunctuation ? .shifted : .nonIgnorable }
            if let maxVariable {
                switch maxVariable {
                case .space: options.maxVariable = .space
                case .punctuation: options.maxVariable = .punctuation
                case .symbol: options.maxVariable = .symbol
                case .currency: options.maxVariable = .currency
                }
            }
            if let caseFirst {
                switch caseFirst {
                case .off: options.caseFirst = .off
                case .lowerFirst: options.caseFirst = .lowerFirst
                case .upperFirst: options.caseFirst = .upperFirst
                }
            }
            if let caseLevel { options.caseLevel = caseLevel }
            if let numeric { options.numeric = numeric }
            if let backwardSecondary { options.backwardSecondary = backwardSecondary }
            return options
        }
    }

    /// The result of a comparison.
    public enum Order: Sendable, Hashable {
        /// The first string sorts before the second.
        case ascending
        /// The strings are equal at the collator's strength.
        case same
        /// The first string sorts after the second.
        case descending
    }

    /// An order other than the locale's default (ICU4C's collation types, the "co" keyword: "de-u-co-phonebk"). A type
    /// that a locale does not have gives its default order, as in ICU4C. In the order of ICU4C's list (the data's keys).
    public enum CollationType: Int, Sendable, Hashable, CaseIterable {
        /// The locale's default order ("standard").
        case standard
        /// The order of an earlier version of the locale's rules ("compat": Arabic).
        case compat
        /// A special order for string search ("search").
        case search
        /// The traditional order ("trad": Spanish with "ch" and "ll" as letters).
        case traditional
        /// The phone book order ("phonebk": German "ä" as "ae").
        case phonebook
        /// Emoji in the order of CLDR's emoji list ("emoji").
        case emoji
        /// The European Ordering Rules ("eor", EN 13710).
        case eor
        /// Han characters by radical and stroke ("unihan").
        case unihan
        /// Korean search by the initial consonants ("searchjl").
        case searchjl
        /// A phonetic order ("phonetic": Lingala).
        case phonetic
        /// The dictionary order ("dict": Sinhala).
        case dictionary
        /// Chinese by pinyin ("pinyin").
        case pinyin
        /// Chinese by strokes ("stroke").
        case stroke
        /// Chinese by zhuyin ("zhuyin").
        case zhuyin

        /// The type of a value of the keyword "co", in BCP 47 ("phonebk") or ICU4C's form ("phonebook"); nil for another.
        public init?(keyword: String) {
            switch keyword.lowercased() {
            case "phonebk", "phonebook": self = .phonebook
            case "dict", "dictionary": self = .dictionary
            case "trad", "traditional": self = .traditional
            default:
                guard let type = CollationType.allCases.first(where: { "\($0)" == keyword.lowercased() }) else { return nil }
                self = type
            }
        }
    }

    /// One class reference, so that an app has no copy code for the collator (the rule of CLAUDE.md).
    let state: CollatorState
    package var engine: RootCollator { state.engine }
    package var options: CollationOptions { state.options }

    init(engine: RootCollator, options: CollationOptions) { state = CollatorState(engine: engine, options: options) }

    /// The order of 2 strings.
    public func compare(_ left: String, _ right: String) -> Order {
        // The data is the app's own, checked when it was made: the engine does not fail on it.
        switch try! engine.compare(left, right, options: options) {
        case .ascending: return .ascending
        case .same: return .same
        case .descending: return .descending
        }
    }

    /// True when `left` comes before `right`: for `sorted(by:)`.
    public func areInIncreasingOrder(_ left: String, _ right: String) -> Bool { compare(left, right) == .ascending }

    /// The sort key of a string: keys compare as bytes in the order of the strings (ICU4C's ucol_getSortKey, the same bytes).
    public func sortKey(_ text: String) -> [UInt8] { try! engine.sortKey(for: text, options: options) }
}

/// What a collator is made of: its engine and its options, read only.
final class CollatorState: Sendable {
    let engine: RootCollator
    let options: CollationOptions

    init(engine: RootCollator, options: CollationOptions) { (self.engine, self.options) = (engine, options) }
}

extension CollationTables {
    /// A collator for a locale that the code names.
    @usableFromInline
    package func collator(_ options: Collator.Options = Collator.Options(), in locale: LocaleIdentifier) -> Collator {
        collator(options, String(cString: locale.identifier))
    }

    /// A collator for a locale that is known only at run time.
    @usableFromInline
    package func collator(_ options: Collator.Options = Collator.Options(), inLocaleIdentifier identifier: String) -> Collator {
        collator(options, identifier)
    }

    func collator(_ options: Collator.Options, _ locale: String) -> Collator {
        let table = TableReader(table: self.collation, locales: self.locales, kind: 30, name: "collation")
        return makeCollator(options.over(.keywords(of: locale)), table, rootOrder(table, locale), self.normalization, self.locales)
    }
}

extension CollationTypeTables {
    /// A collator for a collation type in a locale that the code names.
    @usableFromInline
    package func collator(_ options: Collator.Options = Collator.Options(), type: Collator.CollationType, in locale: LocaleIdentifier) -> Collator {
        collator(options, type, String(cString: locale.identifier))
    }

    /// A collator for a locale that is known only at run time; the type nil: the one of its keyword "co"
    /// ("de-u-co-phonebk", "de@collation=phonebook"), else the default.
    @usableFromInline
    package func collator(_ options: Collator.Options = Collator.Options(), type: Collator.CollationType? = nil, inLocaleIdentifier identifier: String) -> Collator {
        collator(options, type ?? LocaleKeywords(identifier).values["co"].flatMap(Collator.CollationType.init(keyword:)), identifier)
    }

    func collator(_ options: Collator.Options, _ type: Collator.CollationType?, _ locale: String) -> Collator {
        let options = options.over(.keywords(of: locale))
        let table = TableReader(table: self.collation, locales: self.locales, kind: 30, name: "collation")
        if let type {
            let types = TableReader(table: self.types, locales: self.locales, kind: 31, name: "collation/types")
            // "=": the locale's default order.
            if let found = truncationLookup(types, "collation/types", locale, key: type.rawValue), !(found.count == 1 && found[0] == UInt8(ascii: "=")) {
                return makeCollator(options, table, found.isEmpty ? nil : found, self.normalization, self.locales)
            }
        }
        return makeCollator(options, table, rootOrder(table, locale), self.normalization, self.locales)
    }
}

// Decision 93.
/// The value of a key for a locale, by ICU4C's fallback of collation data: the canonical identifier without its
/// extensions, then each truncation ("az-IQ", "az", "und"), not the run-time fallbacks of the other data (az-IQ to
/// az-Arab). The data has an entry for every identifier of its list where this gives another value than ICU4C.
func truncationLookup(_ table: TableReader, _ kind: String, _ locale: String, key: Int) -> UnsafeRawBufferPointer? {
    // The canonical identifier has no keywords: it is its own base. An identifier in the canonical form already is
    // taken as it is (S2, 2026-11-24: canonicalLocale was most of making a collator).
    var candidate = isCanonical(locale) ? locale : LocaleStart(table: table, kind: kind, identifier: locale).requested
    while true {
        if let index = table.locales.locale(candidate.utf8), let reference = table.reference(locale: index, key: key) {
            return table.largeValue(reference)
        }
        // Then root ("und"): root has the types emoji, eor, search and searchjl.
        if candidate == "und" { return nil }
        candidate = candidate.lastIndex(of: "-").map { String(candidate[..<$0]) } ?? "und"
    }
}

/// The tailoring of the locale's default order; nil: the root order (also an empty value: a locale whose ICU4C
/// collator is root under one with a tailoring).
func rootOrder(_ table: TableReader, _ locale: String) -> UnsafeRawBufferPointer? {
    truncationLookup(table, "collation", locale, key: 1).flatMap { $0.isEmpty ? nil : $0 }
}

func makeCollator(_ options: Collator.Options, _ table: TableReader, _ tailoring: UnsafeRawBufferPointer?,
                  _ normalization: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>) -> Collator {
    guard let root = table.locales.locale("und".utf8), let rootReference = table.reference(locale: root, key: 0) else {
        preconditionFailure("the data has no collation root")
    }
    let norm = CanonicalNormalization(table: normalization, locales: locales).data
    // The data is the app's own, checked when it was made: the engine does not fail on it.
    let engine = try! RootCollator(root: try! CollationData.root(raw: table.largeValue(rootReference)), tailoring: tailoring, norm: norm)
    return Collator(engine: engine, options: options.applied(to: engine.defaultOptions))
}

// One form of each initializer (decision 112).

extension Collator {
    // Decisions 164, 165.
    /// The locale's default order, with the option keywords of the identifier ("-u-kn-true"). The keyword
    /// "co" ("de-u-co-phonebk") is not read: the collation types are data of their own (the kind collation/types), which
    /// only an app that asks for a type gets. For "co", use `Collator(type: nil, locale:)`.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, options: Options = Options()) { self = CollationTables.tables.collator(options, in: locale) }

    // Decisions 164, 165.
    /// The locale's default order, with the option keywords of the identifier ("-u-kn-true"). The keyword
    /// "co" ("de-u-co-phonebk") is not read: the collation types are data of their own (the kind collation/types), which
    /// only an app that asks for a type gets. For "co", use `Collator(type: nil, locale:)`.
    @_alwaysEmitIntoClient
    public init(locale: String, options: Options = Options()) { self = CollationTables.tables.collator(options, inLocaleIdentifier: locale) }

    /// A collation type: its data is apart (the kind collation/types), so only an app that calls this gets it.
    @_alwaysEmitIntoClient
    public init(type: CollationType, locale: LocaleIdentifier, options: Options = Options()) {
        self = CollationTypeTables.tables.collator(options, type: type, in: locale)
    }

    /// A collation type; nil: the one of the keyword "co" of the identifier ("de-u-co-phonebk"), else the default.
    @_alwaysEmitIntoClient
    public init(type: CollationType?, locale: String, options: Options = Options()) {
        self = CollationTypeTables.tables.collator(options, type: type, inLocaleIdentifier: locale)
    }
}

/// True when an identifier has keywords: an "@", or a part of one letter after the first (an extension, as "-u-").
func hasKeywords(_ identifier: String) -> Bool {
    var length = 0, isFirst = true
    for byte in identifier.utf8 {
        if byte == UInt8(ascii: "@") { return true }
        if byte == UInt8(ascii: "-") || byte == UInt8(ascii: "_") {
            if !isFirst && length == 1 { return true }
            (isFirst, length) = (false, 0)
        } else {
            length += 1
        }
    }
    return !isFirst && length == 1
}

/// True when canonicalLocale gives the identifier back as it is: a language of 2 or 3 lowercase letters (not "root"), then
/// parts after "-" that are a script of 4 letters with the first in uppercase, a region of 2 uppercase letters or of 3
/// digits.
func isCanonical(_ identifier: String) -> Bool {
    // Each part's length and the kinds of its bytes, checked at its end: bit 0 lowercase letter, 1 uppercase, 2 digit.
    var part = 0, length = 0, firstKind = 0, restKinds = 0
    func partIsCanonical() -> Bool {
        if part == 0 { return (length == 2 || length == 3) && (firstKind | restKinds) == 1 }
        switch length {
        case 4: return firstKind == 2 && restKinds == 1
        case 2: return (firstKind | restKinds) == 2
        case 3: return (firstKind | restKinds) == 4
        default: return false
        }
    }
    for byte in identifier.utf8 {
        if byte == UInt8(ascii: "-") {
            guard partIsCanonical() else { return false }
            (part, length, firstKind, restKinds) = (part + 1, 0, 0, 0)
            continue
        }
        let kind = byte >= 0x61 && byte <= 0x7A ? 1 : byte >= 0x41 && byte <= 0x5A ? 2 : byte >= 0x30 && byte <= 0x39 ? 4 : 8
        if length == 0 { firstKind = kind } else { restKinds |= kind }
        length += 1
    }
    return partIsCanonical()
}

// The registry of transliterators, ported from ICU4C 80 (decision 142): Transliterator::createInstance and
// createBasicInstance (translit.cpp), TransliteratorRegistry::find with TransliteratorSpec's fallback from a locale to
// its parents and its script (transreg.cpp), the entries of rules, aliases and compounds, uscript_getCode (uscript.cpp),
// and the properties that the transliterators read. The data is the kind transliteration (DataBuild/kind_transliteration.py).

import Core
import UnicodeSets
import UnicodeProperties
import UnicodePropertyNames
import UnicodePropertySource
import CharacterNameRegistry
import Normalization
import CaseMapping
import Segmentation
internal import Synchronization

/// The names of the values read while it is not nil: the data that a transliterator needs (for the data build's
/// lists of dependencies; DataBuild/transliteration-deps.txt).
let transliterationTrace = Mutex<Set<String>?>(nil)

package func startTransliterationTrace() { transliterationTrace.withLock { $0 = [] } }

/// True while a trace runs: then the caches of parsed rules and sets are not used, so that each transliterator's
/// reads are all recorded, also those that another transliterator made before.
var tracing: Bool { transliterationTrace.withLock { $0 != nil } }

// Decision 144.
/// The property expressions of rules ("[:Greek:]") that had no set in the data while it is not nil (for the data
/// build's resolved sets, DataBuild/transliteration-sets.txt).
let transliterationSetMisses = Mutex<Set<String>?>(nil)

package func startTransliterationSetMisses() { transliterationSetMisses.withLock { $0 = [] } }

package func endTransliterationSetMisses() -> Set<String> {
    transliterationSetMisses.withLock { misses in
        defer { misses = nil }
        return misses ?? []
    }
}

package func endTransliterationTrace() -> Set<String> {
    transliterationTrace.withLock { trace in
        defer { trace = nil }
        return trace ?? []
    }
}

/// An entry of the registry (ICU4C's TransliteratorEntry).
enum Entry {
    case builtin(String)
    case any(target: String, script: Int)
    case rules(key: String, text: String, direction: TransliterationDirection)
    case alias(String)
}

/// The services and data of transliteration: one for each data, shared by all its transliterators.
final class Engine: @unchecked Sendable {
    let reader: TableReader
    let root: Int
    // Decision 144.
    /// The properties of the data (PropertySource.shipped in an app): rules that the app makes at run time read them.
    /// The rules of the data read their property sets from the data, and each property below is read
    /// only by the transliterators that need it, which the data build records ("property:<kind>" in the trace), so that
    /// the data tool ships it. Without it (nil), a transliterator acts as on an unassigned code point.
    let properties: PropertySource
    let generalCategory: CodePointMap?
    let scripts: CodePointMap?
    let numbers: NumericValues?
    let cased: CodePointSet?
    let caseIgnorable: CodePointSet?
    /// The names of the scripts (ICU4C's names of the values of UCHAR_SCRIPT), from the value "scripts" of the data: the
    /// names by script code, short name first, and the script of each name (matched loosely, as UAX #44 LM3).
    let scriptNames: [Int: [String]]
    let scriptOfName: [String: Int]
    /// The sets of the property expressions of the data's rules, parsed once.
    let resolvedSets = Mutex<[String: UnicodeSet]>([:])
    let nfc: ComposingNormalizer, nfkc: ComposingNormalizer
    let nfd: DecomposingNormalizer, nfkd: DecomposingNormalizer
    let caseMapper: CaseMapper
    let titlecaseMapper: TitlecaseMapper
    let words: WordSegmenter
    let likely: [String: String]
    let bundles: [String]
    let parents: [String: String]
    let parsed = Mutex<[String: ParsedRules]>([:])

    init(rules: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>, properties: PropertySource, nfc: ComposingNormalizer,
         nfkc: ComposingNormalizer, nfd: DecomposingNormalizer, nfkd: DecomposingNormalizer, caseMapper: CaseMapper,
         titlecaseMapper: TitlecaseMapper, words: WordSegmenter) {
        reader = TableReader(table: rules, locales: locales, kind: 51, name: "transliteration")
        root = reader.locales.locale("und".utf8)!
        self.properties = properties
        generalCategory = properties.map(0x1005)
        scripts = properties.map(0x100A)
        numbers = properties.numericValues
        cased = properties.set(49)
        caseIgnorable = properties.set(50)
        var scriptNames: [Int: [String]] = [:], scriptOfName: [String: Int] = [:]
        if let value = Engine.value(reader, root, "scripts"), value.count > 2 {
            for item in value[2].split(separator: ";") {
                let parts = item.split(separator: "=", maxSplits: 1)
                guard parts.count == 2, let code = Int(parts[0]) else { continue }
                let names = parts[1].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                scriptNames[code] = names
                for name in names where !name.isEmpty { scriptOfName[PropertyNames.loose(name)] = code }
            }
        }
        (self.scriptNames, self.scriptOfName) = (scriptNames, scriptOfName)
        (self.nfc, self.nfkc, self.nfd, self.nfkd) = (nfc, nfkc, nfd, nfkd)
        self.caseMapper = caseMapper
        self.titlecaseMapper = titlecaseMapper
        self.words = words
        var likely: [String: String] = [:]
        var bundles: [String] = []
        if let value = Engine.value(reader, root, "likely") {
            for item in value[1].split(separator: " ") {
                let parts = item.split(separator: "=")
                likely[String(parts[0])] = parts.count > 1 ? String(parts[1]) : "Latn"
            }
        }
        if let value = Engine.value(reader, root, "bundles") { bundles = Array(value.dropFirst()) }
        var parents: [String: String] = [:]
        if let value = Engine.value(reader, root, "parents") {
            for item in value[1].split(separator: " ") {
                let parts = item.split(separator: "=")
                if parts.count == 2 { parents[String(parts[0])] = String(parts[1]) }
            }
        }
        self.likely = likely
        self.bundles = bundles
        self.parents = parents
    }

    /// The FNV-1a hash (31 bits) of a name: the key of its value.
    static func key(_ name: String) -> Int { TableReader.nameKey(name) }

    /// The fields of the value of a name, or nil when the data has none.
    static func value(_ reader: TableReader, _ root: Int, _ name: String) -> [String]? {
        guard let reference = reader.reference(locale: root, key: key(name)) else { return nil }
        let kind = name.split(separator: ":", maxSplits: 1).first.map(String.init) ?? name
        // Rules and sets may hold tabs: their text is all that follows the second tab.
        let fields = String(decoding: reader.largeValue(reference), as: UTF8.self)
            .split(separator: "\t", maxSplits: kind == "rules" || kind == "set" ? 2 : Int.max, omittingEmptySubsequences: false).map(String.init)
        guard fields.first == kind else { return nil }
        if name.contains(":") {
            // The name after the kind, in the value: a check against a collision of hashes.
            let rest = String(name.dropFirst(kind.count + 1))
            guard fields.count > 1, fields[1].lowercased() == rest.lowercased() else { return nil }
        }
        return fields
    }

    func value(_ name: String) -> [String]? {
        let v = Engine.value(reader, root, name)
        if v != nil { transliterationTrace.withLock { trace in _ = trace?.insert(name) } }
        return v
    }

    // MARK: Properties.

    // Decision 144.
    /// Records that a transliterator reads a property kind (for the data build's lists of dependencies).
    func needs(_ kind: String) { transliterationTrace.withLock { trace in _ = trace?.insert("property:" + kind) } }

    func generalCategory(_ c: UInt32) -> Int {
        guard let generalCategory, c <= 0x10FFFF else { return 0 }
        return generalCategory.value(c)
    }

    /// The general category of a character of rules or of an identifier: ASCII without the property (so that the rules
    /// of the data, whose names are ASCII, do not need it), the property for other characters.
    func ruleCategory(_ c: UInt32) -> Int {
        switch c {
        case 0x41...0x5A: return 1          // Lu
        case 0x61...0x7A: return 2          // Ll
        case 0x30...0x39: return 9          // Nd
        case 0x5F: return 22                // Pc
        case 0x00...0x1F, 0x7F: return 15   // Cc
        case 0x20: return 12                // Zs
        case 0x21...0x7E: return 0          // punctuation and symbols: none of the categories asked below
        default:
            needs("properties/gc")
            return generalCategory(c)
        }
    }

    /// u_isIDStart: a letter or a letter number.
    func isIDStart(_ c: UInt32) -> Bool { [1, 2, 3, 4, 5, 10].contains(ruleCategory(c)) }

    /// u_isIDPart.
    func isIDPart(_ c: UInt32) -> Bool {
        if [1, 2, 3, 4, 5, 10, 6, 8, 9, 22].contains(ruleCategory(c)) { return true }
        if c <= 0x9F { return c <= 8 || (0x0E...0x1B).contains(c) || (0x7F...0x9F).contains(c) }
        return ruleCategory(c) == 16
    }

    /// u_digit: a decimal digit of any script, or a Latin letter (also full width) as 10 to 35; nil at or above the radix.
    func digit(_ c: UInt32, _ radix: Int) -> Int? {
        var value = -1
        if (0x30...0x39).contains(c) {
            value = Int(c) - 0x30
        } else if c >= 0x80, ruleCategory(c) == 9 {
            needs("properties/nv")
            if let v = numbers?.value(c) { value = Int(v) }
        }
        if value < 0 {
            switch c {
            case 0x61...0x7A: value = Int(c) - 0x57
            case 0x41...0x5A: value = Int(c) - 0x37
            case 0xFF41...0xFF5A: value = Int(c) - 0xFF37
            case 0xFF21...0xFF3A: value = Int(c) - 0xFF17
            default: break
            }
        }
        return value >= 0 && value < radix ? value : nil
    }

    func isLetterOrMark(_ c: UInt32) -> Bool { (1...8).contains(generalCategory(c)) }

    /// uscript_getScript.
    func script(_ c: UInt32) -> Int {
        guard let scripts, c <= 0x10FFFF else { return 103 }
        return scripts.value(c)
    }

    func scriptShortName(_ script: Int) -> String { scriptNames[script]?.first ?? "Zzzz" }

    func scriptLongName(_ script: Int) -> String {
        let all = scriptNames[script] ?? []
        return all.count > 1 ? all[1] : (all.first ?? "")
    }

    /// ucase_getTypeOrIgnorable as ICU4C's title casing uses it: 0 neither cased nor case-ignorable, more otherwise.
    func caseType(_ c: UInt32) -> Int { (cased?.contains(c) == true ? 1 : 0) + (caseIgnorable?.contains(c) == true ? 4 : 0) }

    // Decision 144.
    /// The set of a property expression of rules ("[:Greek:]", "\\p{Lu}") from the data: the data build
    /// resolved the expressions of the data's rules. Nil for another expression (rules made at run time), which then
    /// reads the properties.
    func resolvedSet(_ expression: String) -> UnicodeSet? {
        if !tracing, let set = resolvedSets.withLock({ $0[expression] }) { return set }
        guard let value = value("set:" + expression), value.count > 2,
              let set = try? UnicodeSet(pattern: value[2], properties: PropertySource([])) else {
            transliterationSetMisses.withLock { misses in _ = misses?.insert(expression) }
            return nil
        }
        resolvedSets.withLock { $0[expression] = set }
        return set
    }

    /// The full upper case of a code point in the root locale; nil when unchanged.
    func upper(_ c: UInt32) -> [UInt32]? {
        let mapped = Chars.codePoints(caseMapper.uppercase(String(Unicode.Scalar(c) ?? "\u{FFFD}")))
        return mapped == [c] ? nil : mapped
    }

    /// The full title case of a code point in the root locale; nil when unchanged.
    func title(_ c: UInt32) -> [UInt32]? {
        let mapped = Chars.codePoints(titlecaseMapper.titlecaseSegment(String(Unicode.Scalar(c) ?? "\u{FFFD}"), leadingAdjustment: .none))
        return mapped == [c] ? nil : mapped
    }

    /// The full lower case of the code point at `i` in the root locale, with the context of Final_Sigma (ICU4C's
    /// ucase_toFullLower with the context between contextStart and contextLimit); nil when unchanged.
    func lower(_ text: [UInt32], _ i: Int, _ contextStart: Int, _ contextLimit: Int) -> [UInt32]? {
        let c = text[i]
        if c == 0x3A3 {
            // Σ is ς after a cased letter and not before one (case-ignorable characters between do not count).
            func casedLetter(_ from: Int, _ step: Int) -> Bool {
                var j = from
                while j >= contextStart && j < contextLimit {
                    let d = text[j]
                    if caseIgnorable?.contains(d) == true { j += step; continue }
                    return cased?.contains(d) == true
                }
                return false
            }
            return [!casedLetter(i + 1, 1) && casedLetter(i - 1, -1) ? 0x3C2 : 0x3C3]
        }
        let mapped = Chars.codePoints(caseMapper.lowercase(String(Unicode.Scalar(c) ?? "\u{FFFD}")))
        return mapped == [c] ? nil : mapped
    }

    /// The word boundaries of a text (English rules), as offsets in code points.
    func wordBoundaries(_ text: [UInt32]) -> [Int] {
        let string = Chars.string(text)
        var offsets: [Int] = []
        var offset = 0
        var index = string.unicodeScalars.startIndex
        for boundary in words.segment(string) {
            while index < boundary {
                index = string.unicodeScalars.index(after: index)
                offset += 1
            }
            offsets.append(offset)
        }
        return offsets
    }

    // MARK: Scripts of specs (uscript_getCode).

    func scriptValue(_ name: String) -> Int? { scriptOfName[PropertyNames.loose(name)] }

    /// getCodesFromLocale: the script of a locale's script subtag, and of ja, ko and zh-Hant.
    func scriptOfLocale(_ locale: String) -> Int? {
        let parts = locale.split(whereSeparator: { $0 == "_" || $0 == "-" })
        guard let first = parts.first else { return nil }
        let language = first.lowercased()
        let script = parts.count > 1 && parts[1].count == 4 && parts[1].allSatisfy(\.isLetter) ? parts[1].prefix(1).uppercased() + parts[1].dropFirst().lowercased() : ""
        if language == "ja" { return 22 }
        if language == "ko" { return 18 }
        if language == "zh" && script == "Hant" { return 17 }
        if !script.isEmpty, var code = scriptValue(script) {
            if code == 73 || code == 74 { code = 17 }
            return code
        }
        return nil
    }

    /// The likely script of a locale (CLDR's likely subtags of its language and region).
    func likelyScript(_ locale: String) -> String? {
        let parts = locale.split(whereSeparator: { $0 == "_" || $0 == "-" }).map(String.init)
        guard var language = parts.first?.lowercased(), language.allSatisfy({ $0.isASCII && $0.isLetter }), language.count <= 8 else { return nil }
        if language == "root" { language = "und" }
        var region = ""
        for part in parts.dropFirst() where part.count == 2 && part.allSatisfy(\.isLetter) || part.count == 3 && part.allSatisfy(\.isNumber) {
            region = part.uppercased()
            break
        }
        if !region.isEmpty, let s = likely[language + "_" + region] { return s }
        if let s = likely[language] { return s }
        if language == "und" { return likely["und_" + region] ?? "Latn" }
        return nil
    }

    /// uscript_getCode: the script that a name, a short name or a locale names (the first one).
    func scriptCode(_ name: String) -> Int? {
        let chars = Array(name)
        let separator = chars.lastIndex(of: "-") ?? chars.lastIndex(of: "_")
        var triedCode = false
        if separator == nil || (separator == 3 && chars.count > 8) || (separator == 7 && chars.count == 11) {
            if let code = scriptValue(name) { return code }
            triedCode = true
        }
        if let code = scriptOfLocale(name) { return code }
        if let script = likelyScript(name) {
            let parts = name.split(whereSeparator: { $0 == "_" || $0 == "-" })
            if let code = scriptOfLocale(String(parts.first ?? "") + "_" + script) { return code }
        }
        if !triedCode, let code = scriptValue(name) { return code }
        return nil
    }

    // MARK: The registry.

    /// The special inverses (TransliteratorIDParser's SPECIAL_INVERSES): "Upper" for "Lower", "Null" for "Latin", ...
    func specialInverse(_ target: String) -> String? {
        switch target.lowercased() {
        case "null": return "Null"
        case "upper": return "Lower"
        case "lower": return "Upper"
        case "title": return "Lower"
        case "remove": return "Null"
        case "nfc": return "NFD"
        case "nfd": return "NFC"
        case "nfkc": return "NFKD"
        case "nfkd": return "NFKC"
        case "fcc": return "NFD"
        case "fcd": return "FCD"
        default: return value("anytarget:" + target.lowercased()) != nil ? "Null" : nil
        }
    }

    static let builtins: Set<String> = ["any-null", "any-lower", "any-upper", "any-title", "any-remove", "any-breakinternal", "any-nfc", "any-nfd",
                                        "any-nfkc", "any-nfkd", "any-fcd", "any-fcc", "any-name", "name-any", "any-hex", "any-hex/unicode", "any-hex/java", "any-hex/c", "any-hex/xml",
                                        "any-hex/xml10", "any-hex/perl", "hex-any", "hex-any/unicode", "hex-any/java", "hex-any/c", "hex-any/xml",
                                        "hex-any/xml10", "hex-any/perl"]

    /// The entry of an exact identifier (ICU4C's registry, whose keys ignore case).
    func exact(_ id: String) -> Entry? {
        let key = id.lowercased()
        if Engine.builtins.contains(key) { return .builtin(key) }
        if let v = value("any:" + key) { return .any(target: v[2] + (v[3].isEmpty ? "" : "/" + v[3]), script: Int(v[4]) ?? -1) }
        if let v = value("id:" + key) {
            if v[2] == "a" { return .alias(v[4]) }
            guard let rules = value("rules:" + v[4]) else { return nil }
            return .rules(key: v[4], text: rules[2], direction: v[3] == "F" ? .forward : .reverse)
        }
        return nil
    }

    /// The name of a locale as ICU4C's Locale makes it: "el_GR", "sr_Latn", "und" dropped ("__FONIPA").
    func localeName(_ spec: String) -> String {
        var parts = spec.split(separator: "-", omittingEmptySubsequences: false).joined(separator: "_").split(separator: "_", omittingEmptySubsequences: false).map(String.init)
        guard !parts.isEmpty else { return "" }
        parts[0] = parts[0].lowercased() == "und" ? "" : parts[0].lowercased()
        var i = 1
        if i < parts.count && parts[i].count == 4 && parts[i].allSatisfy(\.isLetter) {
            parts[i] = parts[i].prefix(1).uppercased() + parts[i].dropFirst().lowercased()
            i += 1
        }
        if i < parts.count && (parts[i].count == 2 && parts[i].allSatisfy(\.isLetter) || parts[i].count == 3 && parts[i].allSatisfy(\.isNumber)) {
            parts[i] = parts[i].uppercased()
            i += 1
        } else if i < parts.count {
            parts.insert("", at: i)
            i += 1
        }
        while i < parts.count { parts[i] = parts[i].uppercased(); i += 1 }
        return parts.joined(separator: "_")
    }

    /// The default script of a language, and region (ICU4C's getDefaultScript): Latn when the table has none.
    func defaultScript(_ language: String, _ region: String) -> String {
        if !region.isEmpty, let s = likely[language + "_" + region] { return s }
        return likely[language] ?? "Latn"
    }

    /// ICU4C's getParentLocaleID (uresbund.cpp) for URES_OPEN_LOCALE_DEFAULT_ROOT; nil when the chain ends.
    func parentLocale(_ name: String, _ original: String) -> String? {
        let parts = name.split(separator: "_", omittingEmptySubsequences: false).map(String.init)
        func chop() -> String? { name.lastIndex(of: "_").map { String(name[..<$0]) } }
        if name.isEmpty || name.hasSuffix("_") || parts.count > 3 || (parts.count == 3 && !(parts[1].count == 4 && parts[2].count >= 2 && parts[2].count <= 3)) {
            return chop()
        }
        if let parent = parents[name] { return parent }
        let language = parts[0]
        let script = parts.count > 1 && parts[1].count == 4 ? parts[1] : ""
        let region = parts.count > 2 ? parts[2] : (parts.count == 2 && parts[1].count != 4 ? parts[1] : "")
        if !script.isEmpty && !region.isEmpty {
            return defaultScript(language, region) == script ? language + "_" + region : language + "_" + script
        }
        if !region.isEmpty {
            let originalParts = original.split(separator: "_", omittingEmptySubsequences: false)
            let originalScript = originalParts.count > 1 && originalParts[1].count == 4 ? String(originalParts[1]) : ""
            return language + "_" + (originalScript.isEmpty ? defaultScript(language, region) : originalScript)
        }
        if !script.isEmpty { return defaultScript(language, "") == script ? language : nil }
        return nil
    }

    /// True when ICU4C's ResourceBundle of transliterators opens for this locale without falling back to the default
    /// locale (TransliteratorSpec's res != nullptr): its chain reaches a bundle (el, en) or root.
    func isLocale(_ spec: String) -> Bool {
        let original = localeName(spec)
        if original == "root" { return true }
        var name = original
        var steps = 0
        while steps < 16 {
            if name == "root" || bundles.contains(name) { return true }
            guard let parent = parentLocale(name, original) else { return false }
            name = parent.isEmpty ? "und" : parent
            steps += 1
        }
        return false
    }

    /// A source or a target with its fallbacks (ICU4C's TransliteratorSpec): a locale, its parents, then its script.
    struct Spec {
        var top: String
        var spec = ""
        var nextSpec = ""
        var scriptName = ""
        var hasBundle = false
        var isLocale = false
        var isNextLocale = false

        init(_ name: String, _ engine: Engine) {
            top = name
            // A locale with a bundle of transliterators (only "el" in ICU4C's data); its name as ICU4C's Locale makes it.
            let parts = name.split(whereSeparator: { $0 == "_" || $0 == "-" }).map(String.init)
            _ = parts
            hasBundle = engine.isLocale(name)
            if let code = engine.scriptCode(name) { scriptName = engine.scriptLongName(code) }
            if hasBundle {
                top = engine.localeName(name)
            } else if !scriptName.isEmpty {
                top = scriptName
            }
            reset()
        }

        var hasFallback: Bool { !nextSpec.isEmpty }

        mutating func reset() {
            if spec != top {
                spec = top
                isLocale = hasBundle
                setupNext()
            }
        }

        mutating func setupNext() {
            isNextLocale = false
            if isLocale {
                if let i = spec.lastIndex(of: "_"), i > spec.startIndex {
                    nextSpec = String(spec[..<i])
                    isNextLocale = true
                } else {
                    nextSpec = scriptName
                }
            } else {
                nextSpec = ""
            }
        }

        mutating func next() {
            spec = nextSpec
            isLocale = isNextLocale
            setupNext()
        }
    }

    /// TransliteratorRegistry::findInBundle: the rules of a locale bundle ("TransliterateLATIN" of el).
    func findInBundle(_ open: Spec, _ find: Spec, _ variant: String, _ direction: TransliterationDirection) -> Entry? {
        for pass in 0..<2 {
            let tag = (pass == 0 ? (direction == .forward ? "TransliterateTo" : "TransliterateFrom") : "Transliterate") + find.spec.uppercased()
            // The resource, from the top locale or its parents; it must come from the spec's own locale.
            var locale = open.top
            var found: [String]? = nil
            var foundIn = ""
            while true {
                if let v = value("bundle:" + locale + ":" + tag) {
                    found = v
                    foundIn = locale
                    break
                }
                guard let i = locale.lastIndex(of: "_") else { break }
                locale = String(locale[..<i])
            }
            guard let items = found, foundIn == open.spec else { continue }
            if !variant.isEmpty { continue }
            guard items.count > 3 else { continue }
            return .rules(key: "bundle:" + foundIn + ":" + tag, text: items[3], direction: pass == 0 ? .forward : direction)
        }
        return nil
    }

    func findInStaticStore(_ source: Spec, _ target: Spec, _ variant: String) -> Entry? {
        if source.isLocale { return findInBundle(source, target, variant, .forward) }
        if target.isLocale { return findInBundle(target, source, variant, .reverse) }
        return nil
    }

    /// TransliteratorRegistry::find.
    func find(_ id: String) -> Entry? {
        let (source, target, variant, _) = Engine.idToSTV(id)
        if let entry = exact(Engine.stvToID(source, target, variant)) { return entry }
        var src = Spec(source, self), trg = Spec(target, self)
        if !variant.isEmpty {
            if let entry = exact(Engine.stvToID(src.spec, trg.spec, variant)) { return entry }
            if let entry = findInStaticStore(src, trg, variant) { return entry }
        }
        while true {
            src.reset()
            while true {
                if let entry = exact(Engine.stvToID(src.spec, trg.spec, "")) { return entry }
                if let entry = findInStaticStore(src, trg, "") { return entry }
                if !src.hasFallback { break }
                src.next()
            }
            if !trg.hasFallback { break }
            trg.next()
        }
        return nil
    }

    // MARK: Making transliterators.

    func builtin(_ key: String) -> Body {
        switch key {
        case "any-lower": return CaseMap(self, upper: false)
        case "any-upper": return CaseMap(self, upper: true)
        case "any-title": return Title(self)
        case "any-remove": return Remove()
        case "any-breakinternal": return BreakInternal(self)
        case "any-nfc": return Normalize { [nfc] in nfc.normalize($0) }
        case "any-nfd": return Normalize { [nfd] in nfd.normalize($0) }
        case "any-nfkc": return Normalize { [nfkc] in nfkc.normalize($0) }
        case "any-nfkd": return Normalize { [nfkd] in nfkd.normalize($0) }
        // FCD and FCC (decision 171).
        case "any-fcd": let fcd = FCDNormalizer(decomposing: nfd); return Normalize { fcd.normalize($0) }
        case "any-fcc": let fcc = nfc.withContiguousComposition(); return Normalize { fcc.normalize($0) }
        // The character names (decision 177): installed by UnicodeNames' CharacterNames.install().
        case "any-name": return CharacterToName(installedCharacterNames)
        case "name-any": return NameToCharacter(installedCharacterNames)
        case "any-hex/unicode": return Escape("U+", "", radix: 16, minimum: 4, supplementals: true)
        case "any-hex", "any-hex/java": return Escape("\\u", "", radix: 16, minimum: 4, supplementals: false)
        case "any-hex/c":
            return Escape("\\u", "", radix: 16, minimum: 4, supplementals: true, handler: Escape("\\U", "", radix: 16, minimum: 8, supplementals: true))
        case "any-hex/xml": return Escape("&#x", ";", radix: 16, minimum: 1, supplementals: true)
        case "any-hex/xml10": return Escape("&#", ";", radix: 10, minimum: 1, supplementals: true)
        case "any-hex/perl": return Escape("\\x{", "}", radix: 16, minimum: 1, supplementals: true)
        case "hex-any/unicode": return Unescape(self, [("U+", "", 16, 4, 6)])
        case "hex-any/java": return Unescape(self, [("\\u", "", 16, 4, 4)])
        case "hex-any/c": return Unescape(self, [("\\u", "", 16, 4, 4), ("\\U", "", 16, 8, 8)])
        case "hex-any/xml": return Unescape(self, [("&#x", ";", 16, 1, 6)])
        case "hex-any/xml10": return Unescape(self, [("&#", ";", 10, 1, 7)])
        case "hex-any/perl": return Unescape(self, [("\\x{", "}", 16, 1, 6)])
        case "hex-any":
            return Unescape(self, [("U+", "", 16, 4, 6), ("\\u", "", 16, 4, 4), ("\\U", "", 16, 8, 8), ("&#x", ";", 16, 1, 6), ("&#", ";", 10, 1, 7),
                                   ("\\x{", "}", 16, 1, 6)])
        default: return Body()
        }
    }

    func parse(_ key: String, _ text: String, _ direction: TransliterationDirection) throws -> ParsedRules {
        let cacheKey = key + (direction == .forward ? ">" : "<")
        if !tracing, let cached = parsed.withLock({ $0[cacheKey] }) { return cached }
        let result: ParsedRules
        do {
            result = try RuleParser(engine: self, rules: Chars.codePoints(text), direction: direction).parse()
        } catch let failure as TransliterationFailure {
            // An error in a rule file of the data: its offset is not in the caller's text.
            throw TransliterationFailure(message: "\(failure.message) (in the rules \(key) of the data)", offset: -1)
        }
        parsed.withLock { $0[cacheKey] = result }
        return result
    }

    /// The transliterator of parsed rules (TransliteratorRegistry::reget, TransliteratorAlias::create).
    func instance(_ id: String, _ rules: ParsedRules) throws -> Instance {
        if rules.idBlocks.isEmpty && rules.data.isEmpty {
            return try createInstance("Any-nullptr", .forward)      // as ICU4C 80 (which cannot make it)
        }
        if rules.idBlocks.isEmpty && rules.data.count == 1 {
            return Instance(id: id, body: RuleBased(rules.data[0]))
        }
        if rules.idBlocks.count == 1 && rules.data.isEmpty {
            let t = try createInstance(rules.idBlocks[0], .forward)
            return rules.compoundFilter.map { t.with(filter: $0) } ?? t
        }
        var parts: [Instance] = []
        for i in 0..<max(rules.idBlocks.count, rules.data.count) {
            if i < rules.idBlocks.count && !rules.idBlocks[i].isEmpty { parts.append(try createInstance(rules.idBlocks[i], .forward)) }
            if i < rules.data.count { parts.append(Instance(id: "%Pass\(i + 1)", body: RuleBased(rules.data[i]))) }
        }
        return Instance(id: id, filter: rules.compoundFilter, body: Compound(parts))
    }

    /// Transliterator::createBasicInstance.
    func createBasic(_ id: String, canon: String?) throws -> Instance {
        guard let entry = find(id) else { throw TransliterationFailure(message: "no transliterator \(id)", offset: -1) }
        let t: Instance
        switch entry {
        case .builtin(let key):
            t = Instance(id: id, body: builtin(key))
        case .any(let target, let script):
            t = Instance(id: id, body: AnyScript(self, target: target, targetScript: script))
        case .alias(let text):
            t = try createInstance(text, .forward)
        case .rules(let key, let text, let direction):
            t = try instance(id, parse(key, text, direction))
        }
        return canon.map { t.with(id: $0) } ?? t
    }

    /// SingleID::createInstance.
    func createSingle(_ single: SingleID) throws -> Instance {
        var t = try createBasic(single.basicID.isEmpty ? "Any-Null" : single.basicID, canon: single.canonID)
        if !single.filter.isEmpty, let (set, _) = parseSet(Chars.codePoints(single.filter), 0) { t = t.with(filter: set) }
        return t
    }

    /// Transliterator::createInstance.
    func createInstance(_ id: String, _ direction: TransliterationDirection) throws -> Instance {
        guard let (canonID, list, globalFilter) = parseCompoundID(Chars.codePoints(id), direction) else {
            throw TransliterationFailure(message: "an invalid identifier: \(id)", offset: -1)
        }
        var parts: [Instance] = []
        for single in list where !single.basicID.isEmpty { parts.append(try createSingle(single)) }
        if parts.isEmpty { parts.append(try createBasic("Any-Null", canon: nil)) }
        var t: Instance
        if parts.count > 1 || canonID.contains(";") {
            t = Instance(id: canonID, body: Compound(parts))
        } else {
            t = parts[0].with(id: canonID)
        }
        if let globalFilter { t = t.with(filter: globalFilter) }
        return t
    }

    /// Transliterator::createFromRules.
    func createFromRules(_ id: String, _ rules: String, _ direction: TransliterationDirection) throws -> Instance {
        let parsed = try RuleParser(engine: self, rules: Chars.codePoints(rules), direction: direction).parse()
        if parsed.idBlocks.isEmpty && parsed.data.isEmpty { return Instance(id: id, body: Body()) }
        if parsed.idBlocks.isEmpty && parsed.data.count == 1 { return Instance(id: id, body: RuleBased(parsed.data[0])) }
        if parsed.idBlocks.count == 1 && parsed.data.isEmpty {
            var filterPattern = ""
            if let filter = parsed.compoundFilter { filterPattern = filter.pattern + ";" }
            return try createInstance(filterPattern + parsed.idBlocks[0], .forward).with(id: id)
        }
        var parts: [Instance] = []
        var pass = 1
        for i in 0..<max(parsed.idBlocks.count, parsed.data.count) {
            if i < parsed.idBlocks.count && !parsed.idBlocks[i].isEmpty {
                let t = try createInstance(parsed.idBlocks[i], .forward)
                if !(t.body is Compound && (t.body as! Compound).parts.isEmpty) && type(of: t.body) != Body.self { parts.append(t) }
            }
            if i < parsed.data.count {
                parts.append(Instance(id: "%Pass\(pass)", body: RuleBased(parsed.data[i])))
                pass += 1
            }
        }
        return Instance(id: id, filter: parsed.compoundFilter, body: Compound(parts))
    }
}

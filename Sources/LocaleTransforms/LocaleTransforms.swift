// Likely subtags and canonical forms of a `Locale` (question 25, decision 215): UTS #35's Add Likely Subtags, Remove
// Likely Subtags and canonicalization, as ICU4X's LocaleExpander (expander.rs) and LocaleCanonicalizer
// (canonicalizer.rs) do them, on CLDR's likelySubtags.xml and supplementalMetadata.xml (the kind locales/transforms,
// DataBuild/kind_locales.py). A product of its own, so that an app that only reads identifiers (`Locale`) or only uses
// the likely region for dates (LikelySubtags) carries none of it. Checked with CLDR's test files likelySubtags.txt and
// localeCanonicalization.txt, as ICU4C 80 has them.

import Core
import CData
import Locales

extension LocaleTransformData: @unchecked @retroactive Sendable {}

/// Likely subtags and canonical forms: `maximized()`, `minimized(favoringScript:)`, `canonicalized()`.
extension Locale {
    /// The locale with its likely script and region added (UTS #35's Add Likely Subtags, ICU4C's addLikelySubtags, ICU4X's
    /// `maximize`): "zh-TW" gives "zh-Hant-TW", "und-Thai" "th-Thai-TH", "sr" "sr-Cyrl-RS". A locale whose language CLDR
    /// does not know stays as it is ("qaa"). Extensions are kept.
    @_alwaysEmitIntoClient
    public func maximized() -> Locale { maximized(data: LocaleTransformData.table) }

    /// The locale without the subtags that its likely subtags add back (UTS #35's Remove Likely Subtags, ICU4C's
    /// minimizeSubtags): "zh-Hant-TW" gives "zh-TW", "en-Latn-US" "en". When the language alone is not enough, a region
    /// is kept before a script ("zh-Hant-HK" gives "zh-HK"); `favoringScript`: a script before a region ("zh-Hant").
    @_alwaysEmitIntoClient
    public func minimized(favoringScript: Bool = false) -> Locale { minimized(favoringScript: favoringScript, data: LocaleTransformData.table) }

    /// The locale in its canonical form (UTS #35's canonicalization by CLDR's aliases, ICU4C's canonicalize, ICU4X's
    /// `canonicalize`): deprecated and overlong codes replaced ("iw" gives "he", "en-840" "en-US", "sh" "sr-Latn",
    /// "art-lojban" "jbo"), a region that was split by the likely region of the language ("ru-SU" gives "ru-RU"), and
    /// the same in the language of the -t- extension and the regions of the keywords rg and sd.
    @_alwaysEmitIntoClient
    public func canonicalized() -> Locale { canonicalized(data: LocaleTransformData.table) }

    @usableFromInline
    package func maximized(data: LocaleTransformData) -> Locale {
        let parts = parsed()
        guard LikelyTable(data).maximize(parts) else { return self }
        return Locale(parts)
    }

    @usableFromInline
    package func minimized(favoringScript: Bool, data: LocaleTransformData) -> Locale {
        let parts = parsed()
        guard LikelyTable(data).minimize(parts, favoringScript: favoringScript) else { return self }
        return Locale(parts)
    }

    @usableFromInline
    package func canonicalized(data: LocaleTransformData) -> Locale {
        let parts = parsed()
        guard AliasTable(data).canonicalize(parts, likely: LikelyTable(data)) else { return self }
        return Locale(parts)
    }

    /// The parts of this locale, to change (a locale's identifier is always well-formed).
    func parsed() -> LocaleSyntax { try! LocaleSyntax(Array(identifier.utf8)) }
}

/// A root value of the kind locales/transforms: key 0 the likely subtags, key 1 the aliases.
func rootValue(_ data: LocaleTransformData, key: Int) -> UnsafeRawBufferPointer {
    let reader = TableReader(table: data.table, locales: data.locales, kind: 58, name: "locales/transforms")
    guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: key) else {
        preconditionFailure("the data has no locales/transforms")
    }
    return reader.largeValue(reference)
}

/// The likely subtags (key 0; the layout is in DataBuild/kind_locales.py), read in place.
struct LikelyTable {
    let bytes: UnsafeRawBufferPointer
    let scriptCount: Int, regionsAt: Int, regionCount: Int, undAt: Int, twoAt: Int, bitsAt: Int, countsAt: Int, threeAt: Int
    /// Where the 5 lists start: language and script, language and region, script, region, script and region.
    let lists: [Int]

    init(_ data: LocaleTransformData) {
        let bytes = rootValue(data, key: 0)
        let scriptCount = Int(bytes[0]), regionsAt = 1 + 4 * scriptCount, regionCount = Int(bytes[regionsAt])
        let undAt = regionsAt + 1 + 3 * regionCount, twoAt = undAt + 5, bitsAt = twoAt + 676 * 2, countsAt = bitsAt + 275 * 8
        var lastWord = UInt64(0)
        for k in 0..<8 { lastWord |= UInt64(bytes[bitsAt + 274 * 8 + k]) << UInt64(8 * k) }
        let threeCount = (Int(bytes[countsAt + 274 * 2]) | Int(bytes[countsAt + 274 * 2 + 1]) << 8) + lastWord.nonzeroBitCount
        let threeAt = countsAt + 275 * 2
        (self.bytes, self.scriptCount, self.regionsAt, self.regionCount) = (bytes, scriptCount, regionsAt, regionCount)
        (self.undAt, self.twoAt, self.bitsAt, self.countsAt, self.threeAt) = (undAt, twoAt, bitsAt, countsAt, threeAt)
        var at = threeAt + 2 * threeCount, starts: [Int] = []
        for _ in 0..<5 {
            starts.append(at)
            at += 2 + 5 * (Int(bytes[at]) | Int(bytes[at + 1]) << 8)
        }
        lists = starts
    }

    func text(_ at: Int, _ count: Int) -> String {
        String(decoding: UnsafeRawBufferPointer(rebasing: bytes[at..<(at + count)]).prefix { $0 != 0 }, as: UTF8.self)
    }
    func script(_ number: Int) -> String? { number == 0 ? nil : text(1 + 4 * (number - 1), 4) }
    func region(_ number: Int) -> String? { number == 0 ? nil : text(regionsAt + 1 + 3 * (number - 1), 3) }
    func language(_ at: Int) -> String { text(at, 3) }

    /// The number of a script or region (its 1-based index in the sorted list), 0 when the data has none.
    func number(ofScript script: String) -> Int { search(Array(script.utf8), at: 1, size: 4, count: scriptCount) }
    func number(ofRegion region: String) -> Int {
        search(Array(region.utf8) + Array(repeating: 0, count: 3 - region.utf8.count), at: regionsAt + 1, size: 3, count: regionCount)
    }
    func search(_ key: [UInt8], at start: Int, size: Int, count: Int) -> Int {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2, at = start + size * middle
            let order = compare(at, key)
            if order == 0 { return middle + 1 }
            if order < 0 { low = middle + 1 } else { high = middle }
        }
        return 0
    }
    /// The order of the bytes at `at` against `key` (its length).
    func compare(_ at: Int, _ key: [UInt8]) -> Int {
        for k in 0..<key.count where bytes[at + k] != key[k] { return Int(bytes[at + k]) - Int(key[k]) }
        return 0
    }
    func languageKey(_ language: String) -> [UInt8] { Array(language.utf8) + Array(repeating: 0, count: max(0, 3 - language.utf8.count)) }

    /// A record of list `list` whose first bytes are `key`: the offset of its other bytes.
    func record(_ list: Int, _ key: [UInt8]) -> Int? {
        let start = lists[list], count = Int(bytes[start]) | Int(bytes[start + 1]) << 8
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2, at = start + 2 + 5 * middle
            let order = compare(at, key)
            if order == 0 { return at + key.count }
            if order < 0 { low = middle + 1 } else { high = middle }
        }
        return nil
    }

    /// The likely script and region of a language alone.
    func ofLanguage(_ language: String) -> (script: String?, region: String?)? {
        let code = Array(language.utf8)
        guard code.count == 2 || code.count == 3, code.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return nil }
        let at: Int
        if code.count == 2 {
            at = twoAt + 2 * ((Int(code[0]) - 97) * 26 + Int(code[1]) - 97)
        } else {
            let n = (Int(code[0]) - 97) * 676 + (Int(code[1]) - 97) * 26 + Int(code[2]) - 97
            let word = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[bitsAt + 8 * (n >> 6) + $1]) << UInt64(8 * $1) }
            let bit = UInt64(1) << UInt64(n & 63)
            guard word & bit != 0 else { return nil }
            let before = Int(bytes[countsAt + 2 * (n >> 6)]) | Int(bytes[countsAt + 2 * (n >> 6) + 1]) << 8
            at = threeAt + 2 * (before + (word & (bit - 1)).nonzeroBitCount)
        }
        guard bytes[at] != 0 || bytes[at + 1] != 0 else { return nil }
        return (script(Int(bytes[at])), region(Int(bytes[at + 1])))
    }

    /// UTS #35's Add Likely Subtags, in ICU4X's order (expander.rs, `maximize`). True when a part changed.
    func maximize(_ parts: LocaleSyntax) -> Bool {
        var changed = false
        let (originalScript, originalRegion) = (parts.script, parts.region)
        if parts.script == "Zzzz" { parts.script = nil; changed = true }
        if parts.region == "ZZ" { parts.region = nil; changed = true }
        func update(_ language: String?, _ script: String?, _ region: String?) -> Bool {
            var modified = false
            if parts.language == "und", let language, language != "und" { parts.language = language; modified = true }
            if parts.script == nil, let script { parts.script = script; modified = true }
            if parts.region == nil, let region { parts.region = region; modified = true }
            return modified || changed
        }
        let und = (language(undAt), script(Int(bytes[undAt + 3])), region(Int(bytes[undAt + 4])))
        if parts.language != "und" {
            if parts.script != nil && parts.region != nil { return changed }
            let key = languageKey(parts.language)
            if let region = parts.region, case let number = number(ofRegion: region), number > 0, let at = record(1, key + [UInt8(number)]) {
                return update(nil, script(Int(bytes[at])), nil)
            }
            if let script = parts.script, case let number = number(ofScript: script), number > 0, let at = record(0, key + [UInt8(number)]) {
                return update(nil, nil, region(Int(bytes[at])))
            }
            if let (script, region) = ofLanguage(parts.language) { return update(nil, script, region) }
            // A language that CLDR does not know: unchanged, its placeholders too ("art-Zzzz-ZZ"; ICU4C, cloctst.c's
            // TestLikelySubtags; ICU4X strips them).
            (parts.script, parts.region) = (originalScript, originalRegion)
            return false
        }
        if let script = parts.script {
            let scriptNumber = number(ofScript: script)
            if let region = parts.region {
                let regionNumber = number(ofRegion: region)
                if scriptNumber > 0, regionNumber > 0, let at = record(4, [UInt8(scriptNumber), UInt8(regionNumber)]) {
                    return update(language(at), nil, nil)
                }
            }
            if scriptNumber > 0, let at = record(2, [UInt8(scriptNumber)]) { return update(language(at), nil, region(Int(bytes[at + 3]))) }
        }
        if let region = parts.region {
            let regionNumber = number(ofRegion: region)
            if regionNumber > 0, let at = record(3, [UInt8(regionNumber)]) { return update(language(at), script(Int(bytes[at + 3])), nil) }
        }
        // Nothing for the script or the region: CLDR's rule of "und" (en-Latn-US) fills what is missing ("und-AQ" gives
        // "en-Latn-AQ", as CLDR's likelySubtags.txt and ICU4C have it).
        return update(und.0, und.1, und.2)
    }

    /// UTS #35's Remove Likely Subtags, as ICU4X's `minimize` and `minimize_favor_script`. True when a part changed.
    func minimize(_ parts: LocaleSyntax, favoringScript: Bool) -> Bool {
        let maximum = LocaleSyntax.copy(parts)
        _ = maximize(maximum)
        func same(_ script: String?, _ region: String?) -> Bool {
            let trial = LocaleSyntax.copy(maximum)
            trial.script = script
            trial.region = region
            _ = maximize(trial)
            return trial.language == maximum.language && trial.script == maximum.script && trial.region == maximum.region
        }
        var result: (String?, String?) = (maximum.script, maximum.region)
        if same(nil, nil) {
            result = (nil, nil)
        } else if favoringScript {
            if same(maximum.script, nil) { result = (maximum.script, nil) } else if same(nil, maximum.region) { result = (nil, maximum.region) }
        } else {
            if same(nil, maximum.region) { result = (nil, maximum.region) } else if same(maximum.script, nil) { result = (maximum.script, nil) }
        }
        let changed = parts.language != maximum.language || parts.script != result.0 || parts.region != result.1
        parts.language = maximum.language
        parts.script = result.0
        parts.region = result.1
        return changed
    }
}

/// The aliases (key 1; the layout is in DataBuild/kind_locales.py), read in place.
struct AliasTable {
    let bytes: UnsafeRawBufferPointer
    /// Where each of the 6 lists starts: languages, scripts, regions, variants, subdivisions, values of -t- fields.
    let lists: [Int]

    init(_ data: LocaleTransformData) {
        let bytes = rootValue(data, key: 1)
        func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
        var at = 0, starts: [Int] = []
        for _ in 0..<6 {
            starts.append(at)
            let count = u16(at)
            at += 2 + 2 * count
            // The text ends after the line of the last offset.
            if count > 0 {
                var end = at + u16(at - 2)
                while bytes[end] != 10 { end += 1 }
                at = end + 1
            }
        }
        self.bytes = bytes
        lists = starts
    }

    func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
    func lineLength(_ at: Int) -> Int { var end = at; while bytes[end] != 10 { end += 1 }; return end - at + 1 }
    func count(_ list: Int) -> Int { u16(lists[list]) }
    /// Rule `index` of list `list`: its type and replacement.
    func rule(_ list: Int, _ index: Int) -> (type: String, replacement: String) {
        let start = lists[list], textAt = start + 2 + 2 * count(list), at = textAt + u16(start + 2 + 2 * index)
        let line = UnsafeRawBufferPointer(rebasing: bytes[at..<(at + lineLength(at) - 1)])
        let space = line.firstIndex(of: 32)!
        return (String(decoding: line[..<space], as: UTF8.self), String(decoding: line[(space + 1)...], as: UTF8.self))
    }
    /// The replacement of `type` in list `list` (a binary search), or nil.
    func replacement(_ list: Int, _ type: String) -> String? {
        var low = 0, high = count(list)
        while low < high {
            let middle = (low + high) / 2, found = rule(list, middle)
            if found.type == type { return found.replacement }
            if found.type < type { low = middle + 1 } else { high = middle }
        }
        return nil
    }

    /// UTS #35's canonicalization (Annex C), in ICU4X's order (canonicalizer.rs, `canonicalize`): the language rules,
    /// then a script, a region and the variants, again until nothing changes; then the extensions. True when a part
    /// changed.
    func canonicalize(_ parts: LocaleSyntax, likely: LikelyTable) -> Bool {
        var changed = canonicalizeLanguageIdentifier(parts, likely: likely)
        // The language of the -t- extension, the same way (ICU4C: "hy-latn-SU" gives "hy-latn-am"), in small letters.
        if let language = parts.transformLanguage, let inner = try? LocaleSyntax(Array(language.utf8)),
           canonicalizeLanguageIdentifier(inner, likely: likely) {
            parts.transformLanguage = inner.languageIdentifier.lowercased()
            changed = true
        }
        // The deprecated values of -t- fields (CLDR's bcp47/transform*.xml: "m0-names" gives "m0-prprname").
        for (index, entry) in parts.transformFields.enumerated() {
            if let value = replacement(5, entry) {
                parts.transformFields[index] = LocaleSyntax.key(of: entry) + "-" + value
                changed = true
            }
        }
        if changed { LocaleSyntax.sort(&parts.transformFields) }
        // The keywords rg and sd: a subdivision's alias (a region gives its "zzzz" form).
        for (index, entry) in parts.keywords.enumerated() {
            let key = LocaleSyntax.key(of: entry)
            guard key == "rg" || key == "sd", entry.utf8.count > 3 else { continue }
            guard let replacement = replacement(4, String(entry.dropFirst(3))) else { continue }
            let first = AliasTable.words(replacement)[0].lowercased()
            let value = first.utf8.count == 2 || first.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) ? first + "zzzz" : first
            parts.keywords[index] = key + "-" + value
            changed = true
        }
        return changed
    }

    /// The language identifier's part of the canonicalization: the language rules, then a script, a region and the
    /// variants, again until nothing changes. True when a part changed.
    func canonicalizeLanguageIdentifier(_ parts: LocaleSyntax, likely: LikelyTable) -> Bool {
        var changed = false
        while true {
            if applyLanguageRule(parts) { changed = true; continue }
            if let script = parts.script, let replacement = replacement(1, script) {
                parts.script = replacement
                changed = true
                continue
            }
            if let region = parts.region, let replacement = replacement(2, region) {
                let choices = AliasTable.words(replacement)
                var chosen = choices[0]
                if choices.count > 1 {
                    // A region that was split: the likely region of the language and script, when it is one of them.
                    let trial = LocaleSyntax()
                    trial.language = parts.language
                    trial.script = parts.script
                    if likely.maximize(trial), let candidate = trial.region, choices.contains(candidate) { chosen = candidate }
                }
                parts.region = chosen
                changed = true
                continue
            }
            var variants = parts.variants.map { replacement(3, $0) ?? $0 }
            if variants != parts.variants {
                variants = variants.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                LocaleSyntax.sort(&variants)
                parts.variants = variants
                changed = true
                continue
            }
            break
        }
        return changed
    }

    /// The first language rule that matches `parts`, applied: a rule with the source's language before one of "und",
    /// then more variants, a region, a script; among equals the first by its type (the order that CLDR's
    /// localeCanonicalization.txt needs: "chi-hakka" is "chi" -> "zh", then "zh-hakka" -> "hak"). True when one matched.
    func applyLanguageRule(_ parts: LocaleSyntax) -> Bool {
        var best: (rule: LocaleSyntax, replacement: String, rank: (Int, Int, Int, Int))? = nil
        for language in parts.language == "und" ? ["und"] : [parts.language, "und"] {
            // The rules whose type starts with this language: a binary search for the first, then each after it.
            var low = 0, high = count(0)
            while low < high {
                let middle = (low + high) / 2
                if Self.firstSubtag(rule(0, middle).type) < language { low = middle + 1 } else { high = middle }
            }
            var index = low
            while index < count(0), case let (type, replacement) = rule(0, index), Self.firstSubtag(type) == language {
                index += 1
                guard let rule = try? LocaleSyntax(Array(type.utf8)), matches(rule, parts) else { continue }
                let rank = (rule.language == "und" ? 0 : 1, rule.variants.count, rule.region == nil ? 0 : 1, rule.script == nil ? 0 : 1)
                if best == nil || rank > best!.rank { best = (rule, replacement, rank) }
            }
        }
        guard let (rule, replacement, _) = best, let target = try? LocaleSyntax(Array(replacement.utf8)) else { return false }
        let before = parts.languageIdentifier
        // UTS #35's replacement: a field of the rule is replaced; a field the source lacks is added.
        if rule.language != "und" || (parts.language == "und" && target.language != "und") { parts.language = target.language }
        if rule.script != nil || (parts.script == nil && target.script != nil) { parts.script = target.script }
        if rule.region != nil || (parts.region == nil && target.region != nil) { parts.region = target.region }
        if !rule.variants.isEmpty || !target.variants.isEmpty {
            var variants = parts.variants.filter { !rule.variants.contains($0) }
            for variant in target.variants where !variants.contains(variant) { variants.append(variant) }
            LocaleSyntax.sort(&variants)
            parts.variants = variants
        }
        return parts.languageIdentifier != before
    }

    /// Whether a rule's type matches: its language is "und" or the same, its script and region are none or the same,
    /// and its variants are among the source's.
    func matches(_ rule: LocaleSyntax, _ source: LocaleSyntax) -> Bool {
        (rule.language == "und" || rule.language == source.language)
            && (rule.script == nil || rule.script == source.script)
            && (rule.region == nil || rule.region == source.region)
            && rule.variants.allSatisfy(source.variants.contains)
    }

    static func firstSubtag(_ type: String) -> Substring { LocaleSyntax.key(of: type) }

    /// The replacements of a rule, between spaces ("RS ME").
    static func words(_ text: String) -> [String] {
        var result = [""]
        for character in text { if character == " " { result.append("") } else { result[result.count - 1].append(character) } }
        return result
    }
}

extension LocaleSyntax {
    /// A copy of the language identifier's parts (not the extensions).
    static func copy(_ parts: LocaleSyntax) -> LocaleSyntax {
        let copy = LocaleSyntax()
        copy.language = parts.language
        copy.script = parts.script
        copy.region = parts.region
        copy.variants = parts.variants
        return copy
    }
}

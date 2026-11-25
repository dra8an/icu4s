// Spoof checking (UTS #39), ported from ICU4C 80's uspoof.cpp and uspoof_impl.cpp (decision 135): the skeleton of an
// identifier, whether 2 identifiers are confusable, and the checks of one identifier (restriction level, mixed numbers,
// hidden overlay, characters not allowed, invisible marks). The data is the kind spoof (confusables.txt and the
// properties that ICU4C reads); NFD is the module Normalization's. The public API is a draft for the user's review
// (Docs: "New components 2026-11-21").

import Core
import Normalization

extension SpoofData: @unchecked @retroactive Sendable {}

/// The data of the kind spoof (DataBuild/kind_spoof.py).
struct SpoofTables: @unchecked Sendable {
    let keys: UnsafeRawPointer
    let offsets: UnsafeRawPointer
    let buffer: UnsafeRawPointer
    let count: Int
    let properties: CompactTrie

    init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        count = Int(UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)))
        let units = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
        keys = base + 8
        offsets = keys + 4 * count
        buffer = offsets + 2 * count
        let end = 8 + 6 * count + 2 * units
        properties = CompactTrie(UnsafeRawBufferPointer(rebasing: bytes[end...]))
    }

    func key(_ i: Int) -> UInt32 { UInt32(littleEndian: keys.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self)) }

    /// SpoofData::confusableLookup: the mapping of a code point, else the code point.
    /// The code points go to an array (S2, 2026-11-24: appended to a String's scalars one at a time), found by a binary
    /// search without branches (the last key at or below the code point).
    func confusable(_ c: UInt32, into out: inout [UInt32]) {
        var low = 0, n = count
        while n > 1 {
            let half = n / 2
            low = key(low + half) >> 8 <= c ? low + half : low
            n -= half
        }
        guard count > 0, key(low) >> 8 == c else { out.append(Unicode.Scalar(c) == nil ? 0xFFFD : c); return }
        let length = Int(key(low) & 0xFF)
        let offset = Int(UInt16(littleEndian: offsets.loadUnaligned(fromByteOffset: 2 * low, as: UInt16.self)))
        // The UTF-16 of the replacement, read in place: a surrogate pair is one scalar (S2: it went through an array
        // and a String).
        func unit(_ k: Int) -> UInt32 { UInt32(UInt16(littleEndian: buffer.loadUnaligned(fromByteOffset: 2 * (offset + k), as: UInt16.self))) }
        var k = 0
        while k < length {
            var u = unit(k)
            k += 1
            if u & 0xFC00 == 0xD800, k < length, unit(k) & 0xFC00 == 0xDC00 {
                u = 0x10000 + ((u - 0xD800) << 10) + (unit(k) - 0xDC00)
                k += 1
            }
            out.append(Unicode.Scalar(u) == nil ? 0xFFFD : u)
        }
    }

    func flags(_ c: UInt32) -> UInt32 { properties.value(c) & 0x3FF }
    func isDefaultIgnorable(_ c: UInt32) -> Bool { flags(c) & 1 != 0 }
    func isNonspacingMark(_ c: UInt32) -> Bool { flags(c) & 2 != 0 }
    /// The digit value of a decimal digit (Nd), else nil.
    func digit(_ c: UInt32) -> UInt32? { flags(c) & 4 != 0 ? (flags(c) >> 3) & 0xF : nil }
    func isSoftDotted(_ c: UInt32) -> Bool { flags(c) & 0x80 != 0 }
    /// 0 for combining class 0, 1 for 230, 2 for another.
    func combiningClassGroup(_ c: UInt32) -> UInt32 { (flags(c) >> 8) & 3 }

    func scriptExtensions(_ c: UInt32) -> [UInt32] {
        let value = properties.value(c) >> 10
        var out: [UInt32] = []
        properties.appendUnits(Int(value >> 5), Int(value & 0x1F), to: &out)
        return out
    }
}

/// A set of scripts (ICU4C's ScriptSet): 256 bits, enough for USCRIPT_CODE_LIMIT (215).
struct ScriptSet: Equatable {
    var bits: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)

    static func == (a: ScriptSet, b: ScriptSet) -> Bool { a.bits == b.bits }

    mutating func set(_ script: UInt32) {
        let mask = UInt64(1) << (script & 63)
        switch script >> 6 {
        case 0: bits.0 |= mask
        case 1: bits.1 |= mask
        case 2: bits.2 |= mask
        default: bits.3 |= mask
        }
    }

    func test(_ script: UInt32) -> Bool {
        let mask = UInt64(1) << (script & 63)
        switch script >> 6 {
        case 0: return bits.0 & mask != 0
        case 1: return bits.1 & mask != 0
        case 2: return bits.2 & mask != 0
        default: return bits.3 & mask != 0
        }
    }

    static var all: ScriptSet { ScriptSet(bits: (.max, .max, .max, .max)) }
    var isEmpty: Bool { bits.0 == 0 && bits.1 == 0 && bits.2 == 0 && bits.3 == 0 }
    mutating func intersect(_ other: ScriptSet) { bits = (bits.0 & other.bits.0, bits.1 & other.bits.1, bits.2 & other.bits.2, bits.3 & other.bits.3) }
    func intersects(_ other: ScriptSet) -> Bool { var copy = self; copy.intersect(other); return !copy.isEmpty }
}

/// ICU4C's SpoofChecker (uspoof_open, the default settings: all checks, every character allowed, highly restrictive).
public struct SpoofChecker: Sendable {
    /// ICU4C's checks (USpoofChecks), with its values.
    public struct Checks: OptionSet, Sendable, Hashable {
        public let rawValue: Int32
        public init(rawValue: Int32) { self.rawValue = rawValue }
        /// Two identifiers in the same script that look alike (USPOOF_SINGLE_SCRIPT_CONFUSABLE; areConfusable).
        public static let singleScriptConfusable = Checks(rawValue: 1)
        /// Two identifiers that look alike, at least one of them in more than one script (USPOOF_MIXED_SCRIPT_CONFUSABLE).
        public static let mixedScriptConfusable = Checks(rawValue: 2)
        /// Two identifiers in different single scripts that look alike, as Latin "scope" and Cyrillic "ѕсоре"
        /// (USPOOF_WHOLE_SCRIPT_CONFUSABLE).
        public static let wholeScriptConfusable = Checks(rawValue: 4)
        /// The three confusable checks (USPOOF_CONFUSABLE).
        public static let confusable: Checks = [.singleScriptConfusable, .mixedScriptConfusable, .wholeScriptConfusable]
        /// The identifier's scripts are more mixed than `restrictionLevel` allows (USPOOF_RESTRICTION_LEVEL).
        public static let restrictionLevel = Checks(rawValue: 16)
        /// The same nonspacing mark twice on one base character, after NFD (USPOOF_INVISIBLE).
        public static let invisible = Checks(rawValue: 32)
        // Decision 154.
        /// A character outside `allowedCharacters` (ICU4C's USPOOF_CHAR_LIMIT).
        public static let characterNotAllowed = Checks(rawValue: 64)
        /// Digits of more than one decimal digit set, as "8" and "৪" (USPOOF_MIXED_NUMBERS).
        public static let mixedNumbers = Checks(rawValue: 128)
        /// A combining dot above (U+0307) after a letter that would hide it: "i", "j", "ı", "ȷ", "l", a soft-dotted letter,
        /// or one that looks like them (USPOOF_HIDDEN_OVERLAY).
        public static let hiddenOverlay = Checks(rawValue: 256)
        /// Every check (USPOOF_ALL_CHECKS).
        public static let all = Checks(rawValue: 0xFFFF)
    }

    /// ICU4C's restriction levels (URestrictionLevel), with its values.
    public enum RestrictionLevel: Int32, Sendable, Hashable, Comparable {
        /// Only ASCII (USPOOF_ASCII).
        case ascii = 0x10000000
        /// One script, and the characters that all scripts share (USPOOF_SINGLE_SCRIPT_RESTRICTIVE).
        case singleScriptRestrictive = 0x20000000
        /// One script, or Latin with Han and kana (Japanese), with Han and Bopomofo (Chinese), or with Han and Hangul (Korean)
        /// (USPOOF_HIGHLY_RESTRICTIVE; the default).
        case highlyRestrictive = 0x30000000
        /// Also Latin with one other script that is not Cyrillic, Greek or Cherokee (USPOOF_MODERATELY_RESTRICTIVE).
        case moderatelyRestrictive = 0x40000000
        /// Any mix of scripts (USPOOF_MINIMALLY_RESTRICTIVE).
        case minimallyRestrictive = 0x50000000
        /// No limit. As the level of an identifier: it has a character outside `allowedCharacters` (USPOOF_UNRESTRICTIVE).
        case unrestrictive = 0x60000000
        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    /// The result of check(_:) (ICU4C's USpoofCheckResult).
    public struct CheckResult: Sendable, Hashable {
        /// The checks that failed.
        public let checks: Checks
        /// The restriction level of the identifier (when the restriction level is checked).
        public let restrictionLevel: RestrictionLevel?
        /// The zero digit of each decimal digit set in the identifier, in code point order (when mixed numbers are
        /// checked; ICU4C's numerics).
        public let digitSets: [Unicode.Scalar]
    }

    let tables: SpoofTables
    let nfd: DecomposingNormalizer
    /// The checks that `check(_:)` and `areConfusable(_:_:)` run.
    public let checks: Checks
    /// The most mixing of scripts that an identifier may have.
    public let restrictionLevel: RestrictionLevel
    /// The code points allowed (USPOOF_CHAR_LIMIT), sorted ranges (a UnicodeSet's `ranges`); nil: all. Ranges, not a
    /// UnicodeSet, so that an app that checks identifiers does not link the module UnicodeSets.
    public let allowedCharacters: [ClosedRange<UInt32>]?

    func isAllowed(_ c: UInt32) -> Bool {
        guard let ranges = allowedCharacters else { return true }
        var low = 0, high = ranges.count
        while low < high {
            let middle = (low + high) / 2
            if ranges[middle].upperBound < c { low = middle + 1 } else { high = middle }
        }
        return low < ranges.count && ranges[low].contains(c)
    }

    init(tables: SpoofTables, nfd: DecomposingNormalizer, checks: Checks, restrictionLevel: RestrictionLevel, allowedCharacters: [ClosedRange<UInt32>]?) {
        (self.tables, self.nfd, self.checks, self.restrictionLevel, self.allowedCharacters) = (tables, nfd, checks, restrictionLevel, allowedCharacters)
    }

    /// The skeleton (uspoof_getSkeleton): NFD, each code point but the default ignorable ones replaced by its
    /// prototype, NFD again. 2 identifiers are confusable when their skeletons are the same.
    public func skeleton(_ id: String) -> String {
        var out: [UInt32] = []
        let decomposed = nfd.normalize(id)
        out.reserveCapacity(decomposed.utf8.count)
        for scalar in decomposed.unicodeScalars where !tables.isDefaultIgnorable(scalar.value) {
            tables.confusable(scalar.value, into: &out)
        }
        return nfd.normalize(string(fromScalars: out))
    }

    /// uspoof_areConfusable: 0 when the skeletons differ; else single-script, or mixed-script (and whole-script) confusable.
    public func areConfusable(_ id1: String, _ id2: String) -> Checks {
        confusability(id1, id2, sameSkeletons: skeleton(id1).unicodeScalars.elementsEqual(skeleton(id2).unicodeScalars))
    }

    /// The kinds of confusability of 2 identifiers whose skeletons are compared by the caller (the skeletons, or the
    /// bidi skeletons of the module SpoofBidi), as UTS #39 section 4 says.
    package func confusability(_ id1: String, _ id2: String, sameSkeletons: Bool) -> Checks {
        guard sameSkeletons else { return [] }
        let a = resolvedScriptSet(id1), b = resolvedScriptSet(id2)
        var result: Checks = []
        if a.intersects(b) {
            result.insert(.singleScriptConfusable)
        } else {
            result.insert(.mixedScriptConfusable)
            if !a.isEmpty && !b.isEmpty { result.insert(.wholeScriptConfusable) }
        }
        return result.intersection(checks)
    }

    /// uspoof_check2: the checks that an identifier fails.
    public func check(_ id: String) -> CheckResult {
        var result: Checks = []
        var level: RestrictionLevel? = nil
        var digitSets: [Unicode.Scalar] = []
        let scalars = id.unicodeScalars.map(\.value)
        if checks.contains(.restrictionLevel) {
            let own = restrictionLevel(of: id)
            if own > restrictionLevel { result.insert(.restrictionLevel) }
            level = own
        }
        if checks.contains(.mixedNumbers) {
            var zeros = Set<UInt32>()
            for c in scalars { if let d = tables.digit(c) { zeros.insert(c - d) } }
            digitSets = zeros.sorted().compactMap(Unicode.Scalar.init)
            if zeros.count > 1 { result.insert(.mixedNumbers) }
        }
        if checks.contains(.hiddenOverlay) && findHiddenOverlay(scalars) != nil { result.insert(.hiddenOverlay) }
        if checks.contains(.characterNotAllowed), allowedCharacters != nil, scalars.contains(where: { !isAllowed($0) }) {
            result.insert(.characterNotAllowed)
        }
        if checks.contains(.invisible) {
            // The same nonspacing mark twice in one combining sequence (after NFD).
            var first: UInt32 = 0, multiple = false
            var seen = Set<UInt32>()
            for scalar in nfd.normalize(id).unicodeScalars {
                let c = scalar.value
                if !tables.isNonspacingMark(c) {
                    first = 0
                    if multiple { seen.removeAll(); multiple = false }
                    continue
                }
                if first == 0 { first = c; continue }
                if !multiple { seen.insert(first); multiple = true }
                if seen.contains(c) { result.insert(.invisible); break }
                seen.insert(c)
            }
        }
        return CheckResult(checks: result, restrictionLevel: level, digitSets: digitSets)
    }

    // ------------------------------------------------------------------------------------------------ ICU4C's code

    static let common: UInt32 = 0, inherited: UInt32 = 1, bopomofo: UInt32 = 5, cherokee: UInt32 = 6, cyrillic: UInt32 = 8
    static let greek: UInt32 = 14, han: UInt32 = 17, hangul: UInt32 = 18, hiragana: UInt32 = 20, katakana: UInt32 = 22
    static let latin: UInt32 = 25, japanese: UInt32 = 105, korean: UInt32 = 119, hanWithBopomofo: UInt32 = 172

    func augmentedScriptSet(_ c: UInt32) -> ScriptSet {
        var result = ScriptSet()
        for script in tables.scriptExtensions(c) { result.set(script) }
        if result.test(SpoofChecker.han) {
            result.set(SpoofChecker.hanWithBopomofo)
            result.set(SpoofChecker.japanese)
            result.set(SpoofChecker.korean)
        }
        if result.test(SpoofChecker.hiragana) || result.test(SpoofChecker.katakana) { result.set(SpoofChecker.japanese) }
        if result.test(SpoofChecker.hangul) { result.set(SpoofChecker.korean) }
        if result.test(SpoofChecker.bopomofo) { result.set(SpoofChecker.hanWithBopomofo) }
        if result.test(SpoofChecker.common) || result.test(SpoofChecker.inherited) { result = .all }
        return result
    }

    func resolvedScriptSet(_ id: String, without script: UInt32? = nil) -> ScriptSet {
        var result = ScriptSet.all
        for scalar in id.unicodeScalars {
            let set = augmentedScriptSet(scalar.value)
            if script == nil || !set.test(script!) { result.intersect(set) }
        }
        return result
    }

    func restrictionLevel(of id: String) -> RestrictionLevel {
        if allowedCharacters != nil, id.unicodeScalars.contains(where: { !isAllowed($0.value) }) { return .unrestrictive }
        if id.utf16.allSatisfy({ $0 <= 0x7F }) { return .ascii }
        if !resolvedScriptSet(id).isEmpty { return .singleScriptRestrictive }
        let withoutLatin = resolvedScriptSet(id, without: SpoofChecker.latin)
        if withoutLatin.test(SpoofChecker.hanWithBopomofo) || withoutLatin.test(SpoofChecker.japanese) || withoutLatin.test(SpoofChecker.korean) {
            return .highlyRestrictive
        }
        if !withoutLatin.isEmpty && !withoutLatin.test(SpoofChecker.cyrillic) && !withoutLatin.test(SpoofChecker.greek) && !withoutLatin.test(SpoofChecker.cherokee) {
            return .moderatelyRestrictive
        }
        return .minimallyRestrictive
    }

    func isIllegalCombiningDotLeadNoLookup(_ c: UInt32) -> Bool {
        c == 0x69 || c == 0x6A || c == 0x131 || c == 0x237 || c == 0x6C || tables.isSoftDotted(c)
    }

    func isIllegalCombiningDotLead(_ c: UInt32) -> Bool {
        if isIllegalCombiningDotLeadNoLookup(c) { return true }
        var out: [UInt32] = []
        tables.confusable(c, into: &out)
        guard let last = out.last else { return false }
        return last != c && isIllegalCombiningDotLeadNoLookup(last)
    }

    /// The index of a U+0307 that sits on a dotted letter (ICU4C's findHiddenOverlay), else nil.
    func findHiddenOverlay(_ scalars: [UInt32]) -> Int? {
        var sawLead = false
        for (i, c) in scalars.enumerated() {
            if sawLead && c == 0x307 { return i }
            if tables.combiningClassGroup(c) != 2 { sawLead = isIllegalCombiningDotLead(c) }
        }
        return nil
    }
}

extension SpoofData {
    /// A spoof checker over this data; by default all checks, highly restrictive, every character allowed.
    @usableFromInline
    package func spoofChecker(checks: SpoofChecker.Checks = .all, restrictionLevel: SpoofChecker.RestrictionLevel = .highlyRestrictive,
                             allowedCharacters: [ClosedRange<UInt32>]? = nil) -> SpoofChecker {
        let table = TableReader(table: self.spoof, locales: self.locales, kind: 34, name: "spoof")
        guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: 0) else { preconditionFailure("no spoof data") }
        let nfd = CanonicalNormalization(table: self.normalization, locales: self.locales).decomposingNormalizer()
        return SpoofChecker(tables: SpoofTables(table.largeValue(reference)), nfd: nfd, checks: checks, restrictionLevel: restrictionLevel, allowedCharacters: allowedCharacters)
    }
}

// One form of each initializer (decision 112). The data does not depend on the locale.

extension SpoofChecker {
    /// A spoof checker; by default ICU4C's: all checks, highly restrictive, every character allowed.
    @_alwaysEmitIntoClient
    public init(checks: Checks = .all, restrictionLevel: RestrictionLevel = .highlyRestrictive, allowedCharacters: [ClosedRange<UInt32>]? = nil) {
        self = SpoofData.tables.spoofChecker(checks: checks, restrictionLevel: restrictionLevel, allowedCharacters: allowedCharacters)
    }
}

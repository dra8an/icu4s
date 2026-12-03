// The character names of ICU4C 80 (u_charName and u_charFromName; decision 177): the kind properties/na, made from ICU4C's
// own names by Scripts/get-icu-names.sh and DataBuild/kind_properties.py (its "charnames" describes the layout). A name
// is stored as words; the names that are a prefix and the code point (CJK UNIFIED IDEOGRAPH-4E00) and the Hangul
// syllables are made, as ICU4C makes them. The lookup by name is UAX #44-LM2 loose matching, as ICU4C 80's.
//
// A module of its own: only an app that imports it carries its code (every external symbol of a module is kept, decision
// 175). UnicodeSets (\\N{...} in patterns made at run time) and Transliteration (Any-Name, Name-Any) read the names through
// the hooks of UnicodeProperties that `install()` sets.
//
// The struct holds only a pointer and numbers: a copy is a copy of its bytes (the rule on types in CLAUDE.md).

import Core
import PropertyTables
import CharacterNameRegistry
internal import Synchronization

/// The names of the characters (ICU4C's u_charName, u_charFromName). An app that makes one ships the names (338 KB).
public struct CharacterNames: @unchecked Sendable {
    let base: UnsafeRawPointer
    let wordCount: Int, wordOffsetsAt: Int, wordBytesAt: Int
    let groupCount: Int, groupsAt: Int, groupBytesAt: Int
    let aliasCount: Int, aliasesAt: Int
    let labelCount: Int, labelsAt: Int
    let rangeCount: Int, rangesAt: Int

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        self.init(propertyRootValue(table, locales, kind: kind, name: name))
    }

    /// The data of the kind properties/na.
    @_alwaysEmitIntoClient
    public init() { self.init(PropertyName.table.table, PropertyName.table.locales, kind: 207, name: "properties/na") }

    // Decision 177.
    /// Makes these names the ones of `\\N{...}` in patterns and rules made at run time and of the transliterators
    /// Any-Name and Name-Any. Without it, as ICU4C without name data: a pattern with `\\N{...}` fails, and
    /// Any-Name and Name-Any do nothing (a literal pattern needs no names: the data tool resolves it).
    public func install() {
        let names = self
        installCharacterNames(CharacterNameHooks(codePoint: { names.codePoint(namedOrAliased: $0) }, codePointOfExtendedName: { names.codePoint(named: $0) },
                                                 extendedName: { names.extendedName(of: $0) }, nameCharacters: { names.nameCharacters }))
    }

    package init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        var at = 0
        wordCount = u32(at); at += 4
        wordOffsetsAt = at; at += 4 * ((wordCount + 15) / 16)
        let wordLength = u32(at); at += 4
        wordBytesAt = at; at += wordLength
        at = (at + 3) & ~3
        groupCount = u32(at); at += 4
        groupsAt = at; at += 8 * groupCount
        let groupLength = u32(at); at += 4
        groupBytesAt = at; at += groupLength
        aliasCount = u32(at); at += 4
        aliasesAt = at
        for _ in 0..<aliasCount { at += 5 + Int(base.load(fromByteOffset: at + 4, as: UInt8.self)) }
        at = (at + 3) & ~3
        labelCount = u32(at); at += 4
        labelsAt = at; at += 12 * labelCount
        rangeCount = u32(at); at += 4
        rangesAt = at
        self.base = base
    }

    @inline(__always)
    private func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
    @inline(__always)
    private func u8(_ at: Int) -> Int { Int(base.load(fromByteOffset: at, as: UInt8.self)) }

    /// The bytes of a word: its offset and length.
    private func word(_ i: Int) -> (at: Int, length: Int) {
        var at = wordBytesAt + u32(wordOffsetsAt + 4 * (i >> 4))
        for _ in 0..<(i & 15) { at += 1 + u8(at) }
        return (at + 1, u8(at))
    }

    /// The algorithmic ranges: (first, last, type, digits, prefix offset, prefix length).
    private func ranges() -> [(first: UInt32, last: UInt32, type: Int, digits: Int, prefixAt: Int, prefixLength: Int)] {
        var result: [(UInt32, UInt32, Int, Int, Int, Int)] = []
        var at = rangesAt
        for _ in 0..<rangeCount {
            let prefixLength = u8(at + 10)
            result.append((UInt32(u32(at)), UInt32(u32(at + 4)), u8(at + 8), u8(at + 9), at + 11, prefixLength))
            at = (at + 11 + prefixLength + 3) & ~3
        }
        return result
    }

    private func ascii(_ at: Int, _ length: Int) -> String {
        String(decoding: UnsafeRawBufferPointer(start: base + at, count: length), as: UTF8.self)
    }

    private static let jamoL = ["G", "GG", "N", "D", "DD", "R", "M", "B", "BB", "S", "SS", "", "J", "JJ", "C", "K", "T", "P", "H"]
    private static let jamoV = ["A", "AE", "YA", "YAE", "EO", "E", "YEO", "YE", "O", "WA", "WAE", "OE", "YO", "U", "WEO", "WE", "WI", "YU", "EU", "YI", "I"]
    private static let jamoT = ["", "G", "GG", "GS", "N", "NJ", "NH", "D", "L", "LG", "LM", "LB", "LS", "LT", "LP", "LH", "M", "B", "BS", "S", "SS",
                                "NG", "J", "C", "K", "T", "P", "H"]

    /// The name of a character (ICU4C's U_UNICODE_CHAR_NAME): "LATIN SMALL LETTER A"; nil when it has none (controls,
    /// private use, surrogates, unassigned code points).
    public func name(of scalar: Unicode.Scalar) -> String? { name(of: scalar.value) }

    package func name(of c: UInt32) -> String? {
        var at = rangesAt
        for _ in 0..<rangeCount {
            let first = UInt32(u32(at)), last = UInt32(u32(at + 4)), prefixLength = u8(at + 10)
            if c >= first && c <= last {
                let prefix = ascii(at + 11, prefixLength)
                if u8(at + 8) == 1 {
                    let s = Int(c - 0xAC00)
                    return prefix + CharacterNames.jamoL[s / 588] + CharacterNames.jamoV[(s % 588) / 28] + CharacterNames.jamoT[s % 28]
                }
                var hex = String(c, radix: 16, uppercase: true)
                while hex.count < u8(at + 9) { hex = "0" + hex }
                return prefix + hex
            }
            at = (at + 11 + prefixLength + 3) & ~3
        }
        // The group of 32 code points, by a binary search.
        var low = 0, high = groupCount - 1
        while low <= high {
            let middle = (low + high) / 2, group = UInt32(u32(groupsAt + 8 * middle))
            if group < c >> 5 { low = middle + 1 } else if group > c >> 5 { high = middle - 1 } else {
                var at = groupBytesAt + u32(groupsAt + 8 * middle + 4)
                let bits = UInt32(u32(at)), k = Int(c & 31)
                guard bits & (1 << k) != 0 else { return nil }
                at += 4
                for j in 0..<k where bits & (1 << j) != 0 { at += 1 + u8(at) }
                return decode(at)
            }
        }
        return nil
    }

    /// The name stored at an offset: its length, then the words (a hyphen joins 2 words; else a space).
    private func decode(_ at: Int) -> String {
        let length = u8(at)
        // In a buffer on the stack (S2, 2026-11-24: an array that grew a word at a time). A name has at most `length`
        // words, each of at most 255 bytes and a space: the buffer has room for that.
        let capacity = length * 256
        return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: max(capacity, 1)) { out in
            var n = 0, i = at + 1, previousHyphen = true
            while i < at + 1 + length {
                var number = u8(i)
                i += 1
                if number >= 0xC0 { number = (number & 0x3F) << 8 | u8(i); i += 1 }
                let (wordAt, wordLength) = word(number)
                let isHyphen = wordLength == 1 && u8(wordAt) == 0x2D
                if !isHyphen && !previousHyphen {
                    out[n] = 0x20
                    n += 1
                }
                UnsafeMutableRawBufferPointer(rebasing: UnsafeMutableRawBufferPointer(out)[n..<(n + wordLength)])
                    .copyMemory(from: UnsafeRawBufferPointer(start: base + wordAt, count: wordLength))
                n += wordLength
                previousHyphen = isHyphen
            }
            return String(decoding: UnsafeBufferPointer(rebasing: out[0..<n]), as: UTF8.self)
        }
    }

    /// The correction alias of a character (ICU4C's U_CHAR_NAME_ALIAS), when it has one.
    public func nameAlias(of scalar: Unicode.Scalar) -> String? {
        var at = aliasesAt
        for _ in 0..<aliasCount {
            let length = u8(at + 4)
            if UInt32(u32(at)) == scalar.value { return ascii(at + 5, length) }
            at += 5 + length
        }
        return nil
    }

    /// ICU4C's categories of the labels (unames.cpp charCatNames), in its order.
    static let categories = ["unassigned", "uppercase letter", "lowercase letter", "titlecase letter", "modifier letter", "other letter",
                             "non spacing mark", "enclosing mark", "combining spacing mark", "decimal digit number", "letter number",
                             "other number", "space separator", "line separator", "paragraph separator", "control", "format",
                             "private use area", "surrogate", "dash punctuation", "start punctuation", "end punctuation",
                             "connector punctuation", "other punctuation", "math symbol", "currency symbol", "modifier symbol",
                             "other symbol", "initial punctuation", "final punctuation", "noncharacter", "lead surrogate", "trail surrogate"]

    /// The label of a code point with no name, as ICU4C's getCharCat: the ranges of the data for the assigned code points
    /// that have no name in ICU4C's data (no general category data needed: the others with no name are controls, private
    /// use, surrogates, noncharacters or unassigned).
    func category(_ c: UInt32) -> String {
        for i in 0..<labelCount where UInt32(u32(labelsAt + 12 * i)) <= c && c <= UInt32(u32(labelsAt + 12 * i + 4)) {
            return CharacterNames.categories[u32(labelsAt + 12 * i + 8)]
        }
        if (c >= 0xFDD0 && c <= 0xFDEF) || c & 0xFFFE == 0xFFFE { return "noncharacter" }
        if c >= 0xD800 && c <= 0xDBFF { return "lead surrogate" }
        if c >= 0xDC00 && c <= 0xDFFF { return "trail surrogate" }
        if c <= 0x1F || (c >= 0x7F && c <= 0x9F) { return "control" }
        if (c >= 0xE000 && c <= 0xF8FF) || (c >= 0xF0000 && c <= 0xFFFFD) || (c >= 0x100000 && c <= 0x10FFFD) { return "private use area" }
        return "unassigned"
    }

    /// The name, or for a code point with none ICU4C's label: "<control-0009>" (ICU4C's U_EXTENDED_CHAR_NAME).
    public func extendedName(of scalar: Unicode.Scalar) -> String { extendedName(of: scalar.value) }

    package func extendedName(of c: UInt32) -> String {
        if let name = name(of: c) { return name }
        var hex = String(c, radix: 16, uppercase: true)
        while hex.count < 4 { hex = "0" + hex }
        return "<" + category(c) + "-" + hex + ">"
    }

    /// The character of a name, as ICU4C's u_charFromName with U_EXTENDED_CHAR_NAME: a name in UAX #44-LM2 loose
    /// matching ("latin small letter a", "LATIN_SMALL_LETTER_A"), or a label "<control-0009>"; nil when there is none.
    public func scalar(named name: String) -> Unicode.Scalar? { codePoint(named: name).flatMap(Unicode.Scalar.init) }

    package func codePoint(named name: String) -> UInt32? {
        let bytes = Array(name.utf8)
        guard !bytes.isEmpty, bytes.count < 120 else { return nil }
        if bytes[0] == 0x3C {
            // "<category-HHHH>": 1 to 8 hex digits, a category that is the code point's.
            let lower = bytes.map { $0 >= 0x41 && $0 <= 0x5A ? $0 + 32 : $0 }
            guard lower.last == 0x3E, let dash = lower.lastIndex(of: 0x2D), dash >= 2 else { return nil }
            let hexDigits = lower[(dash + 1)..<(lower.count - 1)]
            guard (1...8).contains(hexDigits.count) else { return nil }
            var value: UInt32 = 0
            for d in hexDigits {
                guard let digit = (d >= 0x30 && d <= 0x39) ? UInt32(d - 0x30) : (d >= 0x61 && d <= 0x66) ? UInt32(d - 0x61 + 10) : nil else { return nil }
                value = value << 4 | digit
                guard value <= 0x10FFFF else { return nil }
            }
            // A label is of a code point with no name: for one with a name, ICU4C checks the label against its general
            // category, which this data does not have, so it is refused (code review, 2026-11-29: `category` gave
            // "unassigned" for every named code point, so "<unassigned-0041>" was "A"; known-differences.md).
            guard self.name(of: value) == nil else { return nil }
            let label = String(decoding: lower[1..<dash], as: UTF8.self)
            return category(value) == label ? value : nil
        }
        let skeleton = CharacterNames.querySkeleton(bytes)
        // A name that is a prefix and the code point: the prefix's skeleton and exactly its count of hex digits.
        for range in ranges() where range.type == 0 {
            let prefix = CharacterNames.nameSkeleton(Array(UnsafeRawBufferPointer(start: base + range.prefixAt, count: range.prefixLength - 1)))
            guard skeleton.count == prefix.count + range.digits, skeleton.starts(with: prefix) else { continue }
            var value: UInt32 = 0, valid = true
            for d in skeleton[prefix.count...] {
                if d >= 0x30 && d <= 0x39 { value = value << 4 | UInt32(d - 0x30) } else if d >= 0x41 && d <= 0x46 { value = value << 4 | UInt32(d - 0x41 + 10) } else { valid = false; break }
            }
            if valid && value >= range.first && value <= range.last { return value }
        }
        return CharacterNames.index(self)[skeleton]
    }

    /// The character of a name or of a name alias (ICU4C's getCharacterByName in a UnicodeSet: U_EXTENDED_CHAR_NAME,
    /// then U_CHAR_NAME_ALIAS).
    package func codePoint(namedOrAliased name: String) -> UInt32? {
        if let found = codePoint(named: name) { return found }
        let bytes = Array(name.utf8)
        guard !bytes.isEmpty, bytes.count < 120, bytes[0] != 0x3C else { return nil }
        let skeleton = CharacterNames.querySkeleton(bytes)
        var at = aliasesAt
        for _ in 0..<aliasCount {
            let length = u8(at + 4)
            if CharacterNames.nameSkeleton(Array(UnsafeRawBufferPointer(start: base + at + 5, count: length))) == skeleton { return UInt32(u32(at)) }
            at += 5 + length
        }
        return nil
    }

    /// UAX #44-LM2 for a query (ICU4C's CharacterNameQuery): no spaces or underscores, no medial hyphen (between 2 ASCII
    /// letters or digits) but the one of U+1180 HANGUL JUNGSEONG O-E, uppercase.
    static func querySkeleton(_ query: [UInt8]) -> [UInt8] {
        func letterOrDigit(_ c: UInt8) -> Bool { (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) }
        var out: [UInt8] = []
        for (i, c) in query.enumerated() {
            if c == 0x20 || c == 0x5F { continue }
            if c == 0x2D {
                let medial = i > 0 && i < query.count - 1 && letterOrDigit(query[i - 1]) && letterOrDigit(query[i + 1])
                var is1180 = false
                if medial && (query[i + 1] | 0x20) == 0x65 && out == Array("HANGULJUNGSEONGO".utf8) {
                    is1180 = query[(i + 2)...].allSatisfy { $0 == 0x20 || $0 == 0x5F }
                }
                if !medial || is1180 { out.append(c) }
            } else {
                out.append(c >= 0x61 && c <= 0x7A ? c - 32 : c)
            }
        }
        return out
    }

    /// The same for a name of the data (ICU4C's Matcher): no spaces, a hyphen only next to a space (and U+1180's).
    static func nameSkeleton(_ name: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        for (i, c) in name.enumerated() {
            if c == 0x20 { continue }
            if c == 0x2D {
                let significant = i == 0 || name[i - 1] == 0x20 || i == name.count - 1 || name[i + 1] == 0x20
                if significant { out.append(c) }
                continue
            }
            out.append(c)
        }
        if out == Array("HANGULJUNGSEONGOE".utf8) && name == Array("HANGUL JUNGSEONG O-E".utf8) { return Array("HANGULJUNGSEONGO-E".utf8) }
        return out
    }

    /// The characters that names and labels are made of, and the length of the longest (ICU4C's
    /// uprv_getCharNameCharacters and uprv_getMaxCharNameLength, for Name-Any), made once for each data.
    package var nameCharacters: (characters: Set<UInt32>, maxLength: Int) {
        let key = Int(bitPattern: base)
        if let found = CharacterNames.metricsCache.withLock({ $0[key] }) { return found }
        var characters = Set("0123456789ABCDEF<>- ".unicodeScalars.map(\.value))
        for category in CharacterNames.categories { characters.formUnion(category.unicodeScalars.map(\.value)) }
        var maxLength = 9 + (CharacterNames.categories.map(\.count).max() ?? 0)
        for g in 0..<groupCount {
            var at = groupBytesAt + u32(groupsAt + 8 * g + 4)
            let bits = UInt32(u32(at))
            at += 4
            for _ in 0..<bits.nonzeroBitCount {
                let name = decode(at)
                characters.formUnion(name.unicodeScalars.map(\.value))
                maxLength = max(maxLength, name.utf8.count)
                at += 1 + u8(at)
            }
        }
        var at = aliasesAt
        for _ in 0..<aliasCount {
            let length = u8(at + 4)
            characters.formUnion(UnsafeRawBufferPointer(start: base + at + 5, count: length).map { UInt32($0) })
            maxLength = max(maxLength, length)
            at += 5 + length
        }
        for range in ranges() {
            characters.formUnion(UnsafeRawBufferPointer(start: base + range.prefixAt, count: range.prefixLength).map { UInt32($0) })
            if range.type == 0 {
                maxLength = max(maxLength, range.prefixLength + range.digits)
            } else {
                for c in [range.first, range.last] { maxLength = max(maxLength, name(of: c)?.utf8.count ?? 0) }
                for c in range.first...range.last {
                    let name = name(of: c)!
                    characters.formUnion(name.unicodeScalars.map(\.value))
                    maxLength = max(maxLength, name.utf8.count)
                }
            }
        }
        let result = (characters, maxLength)
        CharacterNames.metricsCache.withLock { $0[key] = result }
        return result
    }
    private static let metricsCache = Mutex<[Int: (characters: Set<UInt32>, maxLength: Int)]>([:])

    /// The skeleton of each stored name and Hangul syllable, made once for each data.
    private static let indexes = Mutex<[Int: [[UInt8]: UInt32]]>([:])

    private static func index(_ names: CharacterNames) -> [[UInt8]: UInt32] {
        let key = Int(bitPattern: names.base)
        if let found = indexes.withLock({ $0[key] }) { return found }
        var index: [[UInt8]: UInt32] = [:]
        for g in 0..<names.groupCount {
            let group = UInt32(names.u32(names.groupsAt + 8 * g))
            var at = names.groupBytesAt + names.u32(names.groupsAt + 8 * g + 4)
            let bits = UInt32(names.u32(at))
            at += 4
            for k in 0..<32 where bits & (1 << k) != 0 {
                index[nameSkeleton(Array(names.decode(at).utf8))] = group << 5 | UInt32(k)
                at += 1 + names.u8(at)
            }
        }
        for range in names.ranges() where range.type == 1 {
            for c in range.first...range.last { index[nameSkeleton(Array(names.name(of: c)!.utf8))] = c }
        }
        indexes.withLock { $0[key] = index }
        return index
    }
}

// The dictionary of word and line breaking for Chinese and Japanese (overnight T6 step 2, decision 204), ported from ICU4C
// 80: the UCharsTrie (common/ucharstrie.cpp), its UCharsDictionaryMatcher (common/dictionarydata.cpp) and the
// CjkBreakEngine (common/dictbe.cpp; not its phrase breaking). The data is ICU4C's cjdict, an entry of each language
// written in Han or kana in the kind segmentation/dictionaries (2.0 MB). A product of its own, apart from the dictionaries
// of Thai, Lao, Burmese and Khmer: it needs NFKC (the module Normalization), which an app with only those does not; the
// engine of SegmentationDictionaries calls it through a function that the app's data hands it, with the dictionary.
//
// The structs here hold only pointers and numbers: a copy is a copy of their bytes (the rule on types in CLAUDE.md).

import CData
import Core
import Normalization
internal import Synchronization

/// ICU4C's UCharsTrie (common/ucharstrie.cpp), read in place: the state of one match (for Chinese and Japanese).
struct UCharsTrie {
    /// The trie's 16-bit units.
    let units: UnsafeRawPointer
    var position: Int?
    var remainingMatchLength = -1

    static let maxBranchLinearSubNodeLength = 5, minLinearMatch = 0x30, minValueLead = 0x40, nodeTypeMask = 0x3F, valueIsFinal = 0x8000
    static let minTwoUnitValueLead = 0x4000, threeUnitValueLead = 0x7FFF, minTwoUnitNodeValueLead = 0x4040, threeUnitNodeValueLead = 0x7FC0
    static let minTwoUnitDeltaLead = 0xFC00, threeUnitDeltaLead = 0xFFFF

    /// UStringTrieResult.
    enum Result { case noMatch, noValue, finalValue, intermediateValue }

    init(_ units: UnsafeRawPointer) { self.units = units; position = 0 }

    private func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: units.loadUnaligned(fromByteOffset: 2 * at, as: UInt16.self))) }
    private static func valueResult(_ node: Int) -> UCharsTrie.Result { node >> 15 != 0 ? .finalValue : .intermediateValue }

    private func jumpByDelta(_ at: Int) -> Int {
        var pos = at, delta = u16(pos)
        pos += 1
        if delta >= Self.minTwoUnitDeltaLead {
            if delta == Self.threeUnitDeltaLead {
                delta = (u16(pos) << 16) | u16(pos + 1); pos += 2
            } else {
                delta = ((delta - Self.minTwoUnitDeltaLead) << 16) | u16(pos); pos += 1
            }
        }
        return pos + delta
    }

    private func skipDelta(_ at: Int) -> Int {
        let delta = u16(at)
        if delta >= Self.minTwoUnitDeltaLead { return at + (delta == Self.threeUnitDeltaLead ? 3 : 2) }
        return at + 1
    }

    /// The place after a value whose lead unit (without its final bit) is at `at - 1`.
    private func skipValue(_ at: Int, _ lead: Int) -> Int {
        if lead >= Self.minTwoUnitValueLead { return at + (lead < Self.threeUnitValueLead ? 1 : 2) }
        return at
    }

    private func skipNodeValue(_ at: Int, _ lead: Int) -> Int {
        if lead >= Self.minTwoUnitNodeValueLead { return at + (lead < Self.threeUnitNodeValueLead ? 1 : 2) }
        return at
    }

    private mutating func branchNext(_ at: Int, _ given: Int, _ unit: Int) -> UCharsTrie.Result {
        var pos = at, length = given
        if length == 0 { length = u16(pos); pos += 1 }
        length += 1
        while length > Self.maxBranchLinearSubNodeLength {
            let compared = u16(pos)
            pos += 1
            if unit < compared {
                length >>= 1
                pos = jumpByDelta(pos)
            } else {
                length = length - (length >> 1)
                pos = skipDelta(pos)
            }
        }
        repeat {
            let compared = u16(pos)
            pos += 1
            if unit == compared {
                var node = u16(pos)
                let result: UCharsTrie.Result
                if node & Self.valueIsFinal != 0 {
                    result = .finalValue
                } else {
                    // The non-final value is the jump delta.
                    pos += 1
                    var delta: Int
                    if node < Self.minTwoUnitValueLead {
                        delta = node
                    } else if node < Self.threeUnitValueLead {
                        delta = ((node - Self.minTwoUnitValueLead) << 16) | u16(pos); pos += 1
                    } else {
                        delta = (u16(pos) << 16) | u16(pos + 1); pos += 2
                    }
                    pos += delta
                    node = u16(pos)
                    result = node >= Self.minValueLead ? Self.valueResult(node) : .noValue
                }
                position = pos
                return result
            }
            length -= 1
            pos = skipValue(pos + 1, u16(pos) & 0x7FFF)
        } while length > 1
        let compared = u16(pos)
        pos += 1
        if unit == compared {
            position = pos
            let node = u16(pos)
            return node >= Self.minValueLead ? Self.valueResult(node) : .noValue
        }
        position = nil
        return .noMatch
    }

    private mutating func nextImpl(_ at: Int, _ unit: Int) -> UCharsTrie.Result {
        var pos = at
        var node = u16(pos)
        pos += 1
        while true {
            if node < Self.minLinearMatch {
                return branchNext(pos, node, unit)
            } else if node < Self.minValueLead {
                let length = node - Self.minLinearMatch
                if unit == u16(pos) {
                    pos += 1
                    remainingMatchLength = length - 1
                    position = pos
                    node = u16(pos)
                    return length - 1 < 0 && node >= Self.minValueLead ? Self.valueResult(node) : .noValue
                }
                break
            } else if node & Self.valueIsFinal != 0 {
                break
            } else {
                pos = skipNodeValue(pos, node)
                node &= Self.nodeTypeMask
            }
        }
        position = nil
        return .noMatch
    }

    /// The first unit of a match (first): a code point above U+FFFF is compared as it is and never matches, as in ICU4C's
    /// UCharsDictionaryMatcher, which passes a code point.
    mutating func first(_ unit: Int) -> UCharsTrie.Result {
        remainingMatchLength = -1
        position = 0
        return nextImpl(0, unit)
    }

    mutating func next(_ unit: Int) -> UCharsTrie.Result {
        guard var pos = position else { return .noMatch }
        let length = remainingMatchLength
        if length >= 0 {
            if unit == u16(pos) {
                pos += 1
                remainingMatchLength = length - 1
                position = pos
                let node = u16(pos)
                return length - 1 < 0 && node >= Self.minValueLead ? Self.valueResult(node) : .noValue
            }
            position = nil
            return .noMatch
        }
        return nextImpl(pos, unit)
    }

    /// The value of the last match (getValue).
    func value() -> Int {
        guard let start = position else { return 0 }
        let lead = u16(start)
        let pos = start + 1
        if lead & Self.valueIsFinal != 0 {
            let leadUnit = lead & 0x7FFF
            if leadUnit < Self.minTwoUnitValueLead { return leadUnit }
            if leadUnit < Self.threeUnitValueLead { return ((leadUnit - Self.minTwoUnitValueLead) << 16) | u16(pos) }
            return Int(Int32(truncatingIfNeeded: (u16(pos) << 16) | u16(pos + 1)))
        }
        if lead < Self.minTwoUnitNodeValueLead { return (lead >> 6) - 1 }
        if lead < Self.threeUnitNodeValueLead { return (((lead & 0x7FC0) - Self.minTwoUnitNodeValueLead) << 10) | u16(pos) }
        // A value of 32 bits is ICU4C's int32_t: the top bit makes it negative (ICU4C's own test tries have such values).
        return Int(Int32(truncatingIfNeeded: (u16(pos) << 16) | u16(pos + 1)))
    }
}

/// ICU4C's CjkBreakEngine for Chinese and Japanese (common/dictbe.cpp): the segmentation of a run with the lowest sum of
/// the dictionary's word costs, and a cost for each run of katakana; a run not in NFKC (half-width katakana, compatibility
/// ideographs) is matched in NFKC, as in ICU4C. Not done: phrase breaking (ICU4C's lw=phrase for ja).
struct CjkEngine {
    let trie: UnsafeRawPointer

    static let maxWordSize = 20, maxSnlp = 255, maxKatakanaGroupLength = 20
    static let katakanaCosts = [8192, 984, 408, 240, 204, 252, 300, 372, 480]

    static func isKatakana(_ c: Int) -> Bool { (c >= 0x30A1 && c <= 0x30FE && c != 0x30FB) || (c >= 0xFF66 && c <= 0xFF9F) }

    /// UCharsDictionaryMatcher::matches from `start`: the code point lengths and the costs of the words the run begins
    /// with, shortest first (at most `limit`), stopping after `maxWordSize` UTF-16 units.
    func matches(_ run: ArraySlice<UInt32>, _ start: Int, limit: Int, _ lengths: inout [Int], _ values: inout [Int]) -> Int {
        var trie = UCharsTrie(self.trie)
        var count = 0, matched = 0, units = 0, at = start
        while at < run.endIndex {
            let c = Int(run[at])
            at += 1
            let result = matched == 0 ? trie.first(c) : trie.next(c)
            units += c > 0xFFFF ? 2 : 1
            matched += 1
            if result == .finalValue || result == .intermediateValue {
                if count < limit {
                    values[count] = trie.value()
                    lengths[count] = matched
                    count += 1
                }
                if result == .finalValue { break }
            } else if result == .noMatch {
                break
            }
            if units >= CjkEngine.maxWordSize { break }
        }
        return count
    }

    /// The breaks of a run of its characters (divideUpDictionaryRange, without phrase breaking): the ends of its words, not
    /// its start or end.
    func divideUp(_ text: [UInt32], _ rangeStart: Int, _ rangeEnd: Int, _ nfkc: ComposingNormalizer?, into breaks: inout [Int]) {
        guard rangeStart < rangeEnd else { return }
        // The run in NFKC, with the place in the text of each of its code points (inputMap of ICU4C): each normalized
        // fragment (from a character with a boundary before it to the next) maps to the fragment's start.
        var run = text[rangeStart..<rangeEnd]
        var map: [Int]?
        // The quick check on the code points first; a String only when it says no or maybe.
        func isNormalized(_ nfkc: ComposingNormalizer) -> Bool {
            if nfkc.checkScalars(run) == .yes { return true }
            var scalars = String.UnicodeScalarView()
            for c in run { scalars.append(Unicode.Scalar(c)!) }
            return nfkc.isNormalized(String(scalars))
        }
        if let nfkc, !isNormalized(nfkc) {
            var normalized: [UInt32] = [], places: [Int] = []
            var i = rangeStart
            while i < rangeEnd {
                let fragmentStart = i
                var fragment = String.UnicodeScalarView()
                repeat { fragment.append(Unicode.Scalar(text[i])!); i += 1 } while i < rangeEnd && !CjkEngine.hasBoundaryBefore(text[i], nfkc)
                for c in nfkc.normalize(String(fragment)).unicodeScalars { normalized.append(c.value); places.append(fragmentStart) }
            }
            places.append(rangeEnd)
            run = normalized[...]
            map = places
        }
        let count = run.count
        let unknown = Int(UInt32.max)
        var best = [Int](repeating: unknown, count: count + 1), previous = [Int](repeating: -1, count: count + 1)
        best[0] = 0
        var lengths = [Int](repeating: 0, count: count + 1), values = [Int](repeating: 0, count: count + 1)
        var isPreviousKatakana = false
        for i in 0..<count {
            if best[i] == unknown { continue }
            var found = matches(run, run.startIndex + i, limit: count, &lengths, &values)
            // A character with no word of its own: a word of 1, the least likely.
            if found == 0 || lengths[0] != 1 {
                values[found] = CjkEngine.maxSnlp
                lengths[found] = 1
                found += 1
            }
            for j in 0..<found {
                let cost = best[i] + values[j], end = i + lengths[j]
                if cost < best[end] { best[end] = cost; previous[end] = i }
            }
            // A run of katakana is a candidate word with a cost by its length.
            let isKatakana = CjkEngine.isKatakana(Int(run[run.startIndex + i]))
            if !isPreviousKatakana && isKatakana {
                var length = 1, j = i + 1
                while j < count && length < CjkEngine.maxKatakanaGroupLength && CjkEngine.isKatakana(Int(run[run.startIndex + j])) { j += 1; length += 1 }
                if length < CjkEngine.maxKatakanaGroupLength {
                    let cost = best[i] + (length < CjkEngine.katakanaCosts.count ? CjkEngine.katakanaCosts[length] : 8192)
                    if cost < best[i + length] { best[i + length] = cost; previous[i + length] = i }
                }
            }
            isPreviousKatakana = isKatakana
        }
        // The boundaries of the best segmentation, from the end back.
        var found: [Int] = []
        if best[count] == unknown {
            found.append(count)
        } else {
            var i = count
            while i > 0 { found.append(i); i = previous[i] }
        }
        // Back to places in the text; two boundaries in one fragment's expansion are one (ICU4C's ticket 12918).
        var last = rangeStart
        for position in found.reversed() where position > 0 && position < count {
            let place = map?[position] ?? rangeStart + position
            if place > last && place < rangeEnd { breaks.append(place); last = place }
        }
    }

    /// Normalizer2::hasBoundaryBefore of NFKC: the character's NFKD starts with a starter that never composes with the
    /// character before it.
    static func hasBoundaryBefore(_ c: UInt32, _ nfkc: ComposingNormalizer) -> Bool {
        let nfkd = nfkc.decomposing, data = nfkd.data
        let first = nfkd.normalize(String(Unicode.Scalar(c)!)).unicodeScalars.first!.value
        return data.ccc(first) == 0 && !data.isMaybe(first)
    }
}

/// The NFKC normalizer of the data, made once for its tables (each call made it again: 4 lookups of root in the list of
/// locales, a tenth of the time of a Japanese text).
private let normalizers = Mutex<(canonical: UInt, compat: UInt, locales: UInt, normalizer: ComposingNormalizer)?>(nil)

func nfkcNormalizer(_ canonical: UnsafePointer<UInt8>, _ compat: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>) -> ComposingNormalizer {
    let key = (UInt(bitPattern: canonical), UInt(bitPattern: compat), UInt(bitPattern: locales))
    return normalizers.withLock { cached in
        if let cached, (cached.canonical, cached.compat, cached.locales) == key { return cached.normalizer }
        let made = CompatibilityNormalization(canonical: canonical, compat: compat, locales: locales).composingNormalizer()
        cached = (key.0, key.1, key.2, made)
        return made
    }
}

/// The breaks inside a run of Chinese or Japanese characters (`count` code points at `text`), as ICU4C's CjkBreakEngine
/// finds them (without phrase breaking): offsets in the run, not 0 or `count`, at most `capacity` of them written into
/// `breaks`; returns their count. `trie`: cjdict's UCharsTrie in the app's data (the kind segmentation/dictionaries);
/// `locales`: the data's list of locales; `canonical` and `compat`: its tables of NFKC (a run not in NFKC is matched in
/// NFKC, as in ICU4C).
@_cdecl("icu4s_cj_dictionary_breaks")
@_spi(DataHooks) public func icu4sCJDictionaryBreaks(_ trie: UnsafeRawPointer, _ locales: UnsafePointer<UInt8>, _ canonical: UnsafePointer<UInt8>?,
                                                     _ compat: UnsafePointer<UInt8>?, _ text: UnsafePointer<UInt32>, _ count: Int32,
                                                     _ breaks: UnsafeMutablePointer<Int32>, _ capacity: Int32) -> Int32 {
    let engine = CjkEngine(trie: trie)
    let nfkc = canonical.flatMap { canonical in compat.map { nfkcNormalizer(canonical, $0, locales) } }
    var found: [Int] = []
    engine.divideUp(Array(UnsafeBufferPointer(start: text, count: Int(count))), 0, Int(count), nfkc, into: &found)
    let written = min(found.count, Int(capacity))
    for k in 0..<written { breaks[k] = Int32(found[k]) }
    return Int32(written)
}

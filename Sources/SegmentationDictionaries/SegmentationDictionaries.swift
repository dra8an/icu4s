// The dictionaries of word and line breaking for Thai, Lao, Burmese and Khmer (overnight T6, decision 204), ported from
// ICU4C 80: the BytesTrie (common/bytestrie.cpp), its DictionaryMatcher (common/dictionarydata.cpp: BytesDictionaryMatcher)
// and the dictionary break engines (common/dictbe.cpp: ThaiBreakEngine, LaoBreakEngine, BurmeseBreakEngine,
// KhmerBreakEngine; the last three are the same algorithm, Thai adds 2 suffix characters and counts its smallest span in
// code points). The data is the kind segmentation/dictionaries (DataBuild/kind_segmentation_dictionaries.py): one entry
// for each language, which an app gets only when its locales have that language. A product of its own: the module
// Segmentation reaches it through a hook that the app's data defines (as RuleNumbers, decision 91), so that an app links
// this code only when its data has a dictionary. Chinese and Japanese (T6 step 2) are the product SegmentationDictionariesCJ,
// which this engine calls through a function that the app's data hands it, only when the data has their dictionary.
//
// The structs here hold only pointers and numbers: a copy is a copy of their bytes (the rule on types in CLAUDE.md).
// Text positions are offsets in code points; ICU4C counts UTF-16 units, the same for these scripts (all in the BMP).

import CData
import Core

/// ICU4C's BytesTrie, read in place: the state of one match.
struct BytesTrie {
    /// The trie's bytes.
    let bytes: UnsafePointer<UInt8>
    /// The place in the trie; nil when the match stopped.
    var position: Int?
    /// The rest of a linear-match node, less 1; -1 when there is none.
    var remainingMatchLength = -1

    static let maxBranchLinearSubNodeLength = 5, minLinearMatch = 0x10, minValueLead = 0x20, valueIsFinal = 1
    static let minOneByteValueLead = 0x10, minTwoByteValueLead = 0x51, minThreeByteValueLead = 0x6C, fourByteValueLead = 0x7E
    static let minTwoByteDeltaLead = 0xC0, minThreeByteDeltaLead = 0xF0, fourByteDeltaLead = 0xFE

    /// UStringTrieResult: no match, a match without a value, a match with a final value, with a value and more to match.
    enum Result: Int { case noMatch = 0, noValue = 1, finalValue = 2, intermediateValue = 3 }

    init(_ bytes: UnsafePointer<UInt8>) { self.bytes = bytes; position = 0 }

    private func u8(_ at: Int) -> Int { Int(bytes[at]) }
    private static func valueResult(_ node: Int) -> Result { node & valueIsFinal != 0 ? .finalValue : .intermediateValue }

    /// The place after a jump delta (jumpByDelta).
    private func jumpByDelta(_ at: Int) -> Int {
        var pos = at, delta = u8(pos)
        pos += 1
        if delta < Self.minTwoByteDeltaLead {
        } else if delta < Self.minThreeByteDeltaLead {
            delta = ((delta - Self.minTwoByteDeltaLead) << 8) | u8(pos); pos += 1
        } else if delta < Self.fourByteDeltaLead {
            delta = ((delta - Self.minThreeByteDeltaLead) << 16) | (u8(pos) << 8) | u8(pos + 1); pos += 2
        } else if delta == Self.fourByteDeltaLead {
            delta = (u8(pos) << 16) | (u8(pos + 1) << 8) | u8(pos + 2); pos += 3
        } else {
            delta = (u8(pos) << 24) | (u8(pos + 1) << 16) | (u8(pos + 2) << 8) | u8(pos + 3); pos += 4
        }
        return pos + delta
    }

    private func skipDelta(_ at: Int) -> Int {
        let delta = u8(at)
        if delta < Self.minTwoByteDeltaLead { return at + 1 }
        if delta < Self.minThreeByteDeltaLead { return at + 2 }
        if delta < Self.fourByteDeltaLead { return at + 3 }
        return at + 4 + (delta & 1)
    }

    /// The place after a value whose lead byte is at `at - 1` (skipValue(pos, leadByte)).
    private func skipValue(_ at: Int, _ lead: Int) -> Int {
        if lead < (Self.minTwoByteValueLead << 1) { return at }
        if lead < (Self.minThreeByteValueLead << 1) { return at + 1 }
        if lead < (Self.fourByteValueLead << 1) { return at + 2 }
        return at + 3 + ((lead >> 1) & 1)
    }

    /// branchNext of ICU4C.
    private mutating func branchNext(_ at: Int, _ given: Int, _ byte: Int) -> Result {
        var pos = at, length = given
        if length == 0 { length = u8(pos); pos += 1 }
        length += 1
        while length > Self.maxBranchLinearSubNodeLength {
            let compared = u8(pos)
            pos += 1
            if byte < compared {
                length >>= 1
                pos = jumpByDelta(pos)
            } else {
                length = length - (length >> 1)
                pos = skipDelta(pos)
            }
        }
        repeat {
            let compared = u8(pos)
            pos += 1
            if byte == compared {
                var node = u8(pos)
                let result: Result
                if node & Self.valueIsFinal != 0 {
                    result = .finalValue
                } else {
                    // The non-final value is the jump delta.
                    pos += 1
                    node >>= 1
                    var delta: Int
                    if node < Self.minTwoByteValueLead {
                        delta = node - Self.minOneByteValueLead
                    } else if node < Self.minThreeByteValueLead {
                        delta = ((node - Self.minTwoByteValueLead) << 8) | u8(pos); pos += 1
                    } else if node < Self.fourByteValueLead {
                        delta = ((node - Self.minThreeByteValueLead) << 16) | (u8(pos) << 8) | u8(pos + 1); pos += 2
                    } else if node == Self.fourByteValueLead {
                        delta = (u8(pos) << 16) | (u8(pos + 1) << 8) | u8(pos + 2); pos += 3
                    } else {
                        delta = (u8(pos) << 24) | (u8(pos + 1) << 16) | (u8(pos + 2) << 8) | u8(pos + 3); pos += 4
                    }
                    pos += delta
                    node = u8(pos)
                    result = node >= Self.minValueLead ? Self.valueResult(node) : .noValue
                }
                position = pos
                return result
            }
            length -= 1
            pos = skipValue(pos + 1, u8(pos))
        } while length > 1
        let compared = u8(pos)
        pos += 1
        if byte == compared {
            position = pos
            let node = u8(pos)
            return node >= Self.minValueLead ? Self.valueResult(node) : .noValue
        }
        position = nil
        return .noMatch
    }

    /// nextImpl of ICU4C.
    private mutating func nextImpl(_ at: Int, _ byte: Int) -> Result {
        var pos = at
        while true {
            var node = u8(pos)
            pos += 1
            if node < Self.minLinearMatch {
                return branchNext(pos, node, byte)
            } else if node < Self.minValueLead {
                // Match the first of length+1 bytes.
                let length = node - Self.minLinearMatch
                if byte == u8(pos) {
                    pos += 1
                    remainingMatchLength = length - 1
                    position = pos
                    node = u8(pos)
                    return length - 1 < 0 && node >= Self.minValueLead ? Self.valueResult(node) : .noValue
                }
                break
            } else if node & Self.valueIsFinal != 0 {
                break
            } else {
                pos = skipValue(pos, node)
            }
        }
        position = nil
        return .noMatch
    }

    /// The first byte of a match (first): a negative byte is that + 256, as in ICU4C.
    mutating func first(_ byte: Int) -> Result {
        remainingMatchLength = -1
        position = 0
        return nextImpl(0, byte < 0 ? byte + 0x100 : byte)
    }

    /// The next byte of a match (next).
    mutating func next(_ given: Int) -> Result {
        guard var pos = position else { return .noMatch }
        let byte = given < 0 ? given + 0x100 : given
        let length = remainingMatchLength
        if length >= 0 {
            // The rest of a linear-match node.
            if byte == u8(pos) {
                pos += 1
                remainingMatchLength = length - 1
                position = pos
                let node = u8(pos)
                return length - 1 < 0 && node >= Self.minValueLead ? Self.valueResult(node) : .noValue
            }
            position = nil
            return .noMatch
        }
        return nextImpl(pos, byte)
    }
}

/// A set of code points as sorted ranges in the data (u16 count, then u32 first and last of each).
struct DictionarySet {
    let base: UnsafeRawPointer
    let count: Int

    /// The set at `at`, and the place after it.
    static func read(_ base: UnsafeRawPointer, _ at: Int) -> (DictionarySet, Int) {
        let count = Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self)))
        return (DictionarySet(base: base + at + 2, count: count), at + 2 + 8 * count)
    }

    func contains(_ c: Int) -> Bool {
        guard c >= 0 else { return false }
        var low = 0, high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let first = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 8 * middle, as: UInt32.self)))
            let last = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 8 * middle + 4, as: UInt32.self)))
            if c < first { high = middle - 1 } else if c > last { low = middle + 1 } else { return true }
        }
        return false
    }
}

/// One dictionary break engine: the dictionary (a BytesTrie with an offset transform) and its sets.
struct DictionaryEngine {
    let trie: UnsafePointer<UInt8>
    /// The code point that is byte 0 of the trie (TRANSFORM_TYPE_OFFSET's offset).
    let offset: Int
    let words, marks, ends, begins: DictionarySet
    /// ThaiBreakEngine: the suffixes PAIYANNOI and MAIYAMOK, and the smallest span counted in code points.
    let isThai: Bool

    static let lookahead = 3, rootCombineThreshold = 3, prefixCombineThreshold = 3, minWordSpan = 4, maxCandidates = 20
    static let paiyannoi = 0x0E2F, maiyamok = 0x0E46

    init(dictionary: UnsafeRawBufferPointer, sets: UnsafeRawBufferPointer, isThai: Bool) {
        let transform = Int(UInt32(littleEndian: dictionary.loadUnaligned(as: UInt32.self)))
        precondition(transform & 0x7F00_0000 == 0x0100_0000, "the dictionary data has an unknown transform")
        offset = transform & 0x1F_FFFF
        trie = dictionary.baseAddress!.assumingMemoryBound(to: UInt8.self) + 4
        var at = 0
        (words, at) = DictionarySet.read(sets.baseAddress!, at)
        (marks, at) = DictionarySet.read(sets.baseAddress!, at)
        (ends, at) = DictionarySet.read(sets.baseAddress!, at)
        (begins, at) = DictionarySet.read(sets.baseAddress!, at)
        precondition(at == sets.count, "the dictionary data has unknown sets")
        self.isThai = isThai
    }

    /// The byte of a code point in the trie (BytesDictionaryMatcher::transform); -1 for none.
    private func transform(_ c: Int) -> Int {
        if c == 0x200D { return 0xFF }
        if c == 0x200C { return 0xFE }
        let delta = c - offset
        return delta < 0 || delta > 0xFD ? -1 : delta
    }

    /// BytesDictionaryMatcher::matches from `start`, at most `maxLength` code points: the lengths of the words that the
    /// text there begins with, shortest first (at most 20, into `lengths` from `into`), their count, and the length of
    /// the longest prefix of a dictionary word (with the code point that ended the match).
    func matches(_ text: UnsafeBufferPointer<UInt32>, _ start: Int, _ maxLength: Int, _ lengths: UnsafeMutableBufferPointer<Int>, into: Int) -> (count: Int, prefix: Int) {
        var trie = BytesTrie(self.trie)
        var count = 0, matched = 0, at = start
        while at < text.count {
            let byte = transform(Int(text[at]))
            at += 1
            let result = matched == 0 ? trie.first(byte) : trie.next(byte)
            let length = at - start
            matched += 1
            if result == .finalValue || result == .intermediateValue {
                if count < DictionaryEngine.maxCandidates {
                    lengths[into + count] = length
                    count += 1
                }
                if result == .finalValue { break }
            } else if result == .noMatch {
                break
            }
            if length >= maxLength { break }
        }
        return (count, matched)
    }

    /// The breaks of a run of the engine's characters (divideUpDictionaryRange): the ends of its words, not its end.
    func divideUp(_ text: UnsafeBufferPointer<UInt32>, _ rangeStart: Int, _ rangeEnd: Int, into breaks: inout [Int]) {
        // Not enough characters for two words.
        if isThai ? min(rangeStart + DictionaryEngine.minWordSpan, text.count) >= rangeEnd : rangeEnd - rangeStart < DictionaryEngine.minWordSpan { return }
        // ICU4C's 3 PossibleWords: the candidates' lengths (20 each), their count, the longest prefix, where they start,
        // the one marked and the one looked at.
        let n = DictionaryEngine.lookahead
        // In one buffer on the stack (S2-style speed work, 2026-12-02: 6 arrays were made for each run): the candidates'
        // lengths (20 for each of the 3), then their counts, prefixes, offsets, the marked and the current ones.
        let C = n * DictionaryEngine.maxCandidates, P = C + n, O = P + n, M = O + n, U = M + n
        withUnsafeTemporaryAllocation(of: Int.self, capacity: U + n) { m in
            m.initialize(repeating: 0)
            for w in 0..<n { m[O + w] = -1 }
            var pos = rangeStart
            func candidates(_ w: Int) -> Int {
                let start = pos
                if start != m[O + w] {
                    m[O + w] = start
                    (m[C + w], m[P + w]) = matches(text, start, rangeEnd - start, m, into: w * DictionaryEngine.maxCandidates)
                }
                if m[C + w] > 0 { pos = start + m[w * DictionaryEngine.maxCandidates + m[C + w] - 1] }
                m[U + w] = m[C + w] - 1
                m[M + w] = m[U + w]
                return m[C + w]
            }
            func acceptMarked(_ w: Int) -> Int {
                let length = m[w * DictionaryEngine.maxCandidates + m[M + w]]
                pos = m[O + w] + length
                return length
            }
            func backUp(_ w: Int) -> Bool {
                guard m[U + w] > 0 else { return false }
                m[U + w] -= 1
                pos = m[O + w] + m[w * DictionaryEngine.maxCandidates + m[U + w]]
                return true
            }
            func current32() -> Int { pos < text.count ? Int(text[pos]) : -1 }
            func next32() -> Int {
                guard pos < text.count else { return -1 }
                pos += 1
                return Int(text[pos - 1])
            }
            func previous32() -> Int {
                guard pos > 0 else { return -1 }
                pos -= 1
                return Int(text[pos])
            }
            var wordsFound = 0
            while pos < rangeEnd {
                let current = pos
                var wordLength = 0
                let w = wordsFound % n
                let found = candidates(w)
                if found == 1 {
                    wordLength = acceptMarked(w)
                    wordsFound += 1
                } else if found > 1 {
                    best: do {
                        if pos >= rangeEnd { break best }
                        repeat {
                            if candidates((wordsFound + 1) % n) > 0 {
                                // Followed by another dictionary word: the first word is a good candidate.
                                m[M + w] = m[U + w]
                                if pos >= rangeEnd { break best }
                                repeat {
                                    // A third word: stop at once.
                                    if candidates((wordsFound + 2) % n) > 0 {
                                        m[M + w] = m[U + w]
                                        break best
                                    }
                                } while backUp((wordsFound + 1) % n)
                            }
                        } while backUp(w)
                    }
                    wordLength = acceptMarked(w)
                    wordsFound += 1
                }
                // The next word: when it is not a dictionary word, it joins the word found (if any), when that is short.
                var uc = 0
                if pos < rangeEnd && wordLength < DictionaryEngine.rootCombineThreshold {
                    let next = wordsFound % n
                    if candidates(next) <= 0 && (wordLength == 0 || m[P + next] < DictionaryEngine.prefixCombineThreshold) {
                        // Look for a plausible word boundary.
                        var remaining = rangeEnd - (current + wordLength)
                        var chars = 0
                        while true {
                            let before = pos
                            let pc = next32()
                            let size = pos - before
                            chars += size
                            remaining -= size
                            if remaining <= 0 { break }
                            uc = current32()
                            if ends.contains(pc) && begins.contains(uc) {
                                let more = candidates((wordsFound + 1) % n)
                                pos = current + wordLength + chars
                                if more > 0 { break }
                            }
                        }
                        if wordLength <= 0 { wordsFound += 1 }
                        wordLength += chars
                    } else {
                        pos = current + wordLength
                    }
                }
                // Never stop before a combining mark.
                while pos < rangeEnd && marks.contains(current32()) {
                    _ = next32()
                    wordLength += 1
                }
                // Thai: the suffixes when no dictionary word follows.
                if isThai && pos < rangeEnd && wordLength > 0 {
                    if candidates(wordsFound % n) <= 0, case let c = current32(), c == DictionaryEngine.paiyannoi || c == DictionaryEngine.maiyamok {
                        uc = c
                        if uc == DictionaryEngine.paiyannoi {
                            let before = previous32()
                            if before != DictionaryEngine.paiyannoi && before != DictionaryEngine.maiyamok {
                                _ = next32()
                                let at = pos
                                _ = next32()
                                wordLength += pos - at
                                uc = current32()
                            } else {
                                _ = next32()
                            }
                        }
                        if uc == DictionaryEngine.maiyamok {
                            if previous32() != DictionaryEngine.maiyamok {
                                _ = next32()
                                let at = pos
                                _ = next32()
                                wordLength += pos - at
                            } else {
                                _ = next32()
                            }
                        }
                    } else {
                        pos = current + wordLength
                    }
                }
                if wordLength > 0 { breaks.append(current + wordLength) }
            }
            // No break at the end of the range.
            if let last = breaks.last, last >= rangeEnd { breaks.removeLast() }
        }
    }
}

/// The dictionaries of an app's data, each looked up when a run first needs it (S2-style speed work, 2026-12-02: every call
/// looked up all 9 languages; a call now looks up the languages of its runs only).
struct BreakDictionaries {
    let reader: TableReader
    /// The engines of th, lo, my, km: nil before the lookup; then the engine, or nil when the data has none.
    private var thai, lao, burmese, khmer: DictionaryEngine??
    /// Chinese and Japanese (cjdict): the characters of their runs and the trie; nil before the lookup.
    private var cj: (words: DictionarySet, trie: UnsafeRawPointer)??

    init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>) {
        reader = TableReader(table: table, locales: locales, kind: 55, name: "segmentation/dictionaries")
    }

    private func engine(_ language: String) -> DictionaryEngine? {
        guard let locale = reader.locales.locale(language.utf8), let dictionary = reader.reference(locale: locale, key: 0),
              let sets = reader.reference(locale: locale, key: 1) else { return nil }
        return DictionaryEngine(dictionary: reader.largeValue(dictionary), sets: reader.largeValue(sets), isThai: language == "th")
    }

    /// The engine whose characters include `c` (ICU4C's getLanguageBreakEngine for the dictionary scripts). The block of
    /// `c` picks the one engine whose set may have it (the sets of ICU4C are of the Thai, Lao, Myanmar and Khmer
    /// scripts); the set of the data decides.
    mutating func engine(for c: UInt32) -> DictionaryEngine? {
        let found: DictionaryEngine?
        switch c {
        case 0x0E00...0x0E7F:
            if thai == nil { thai = engine("th") }
            found = thai!
        case 0x0E80...0x0EFF:
            if lao == nil { lao = engine("lo") }
            found = lao!
        case 0x1000...0x109F, 0xA9E0...0xA9FF, 0xAA60...0xAA7F:
            if burmese == nil { burmese = engine("my") }
            found = burmese!
        case 0x1780...0x17FF, 0x19E0...0x19FF:
            if khmer == nil { khmer = engine("km") }
            found = khmer!
        default:
            return nil
        }
        guard let found, found.words.contains(Int(c)) else { return nil }
        return found
    }

    /// The dictionary of Chinese and Japanese when `c` is one of its characters (its set starts at U+2E80): one dictionary,
    /// an entry of each language written in Han or kana that the data has.
    mutating func cjDictionary(for c: UInt32) -> (words: DictionarySet, trie: UnsafeRawPointer)? {
        guard c >= 0x2E80 else { return nil }
        if cj == nil {
            var found: (words: DictionarySet, trie: UnsafeRawPointer)?
            for language in ["ja", "zh", "zh-Hant", "yue", "yue-Hans"] where found == nil {
                guard let locale = reader.locales.locale(language.utf8), let sets = reader.reference(locale: locale, key: 1),
                      let trie = reader.reference(locale: locale, key: 2) else { continue }
                found = (DictionarySet.read(reader.largeValue(sets).baseAddress!, 0).0, reader.largeValue(trie).baseAddress!)
            }
            cj = found
        }
        guard let found = cj!, found.words.contains(Int(c)) else { return nil }
        return found
    }
}

/// The breaks inside a segment of a text (from `start` to `end`, in code points) that has dictionary characters, as ICU4C's
/// DictionaryCache finds them with its engines (populateDictionary: each engine divides the run of its characters; the
/// other characters stay as they are). Writes at most `capacity` breaks into `breaks` (inside the segment, in order) and
/// returns their count. `table` and `locales`: the kind segmentation/dictionaries and the list of locales of the app's
/// data; `cj`: the engine of Chinese and Japanese (the product SegmentationDictionariesCJ) when the data has their
/// dictionary, with `canonical` and `compat`, the data's tables of NFKC, for it (it gets the dictionary's trie).
@_cdecl("icu4s_dictionary_breaks")
@_spi(DataHooks) public func icu4sDictionaryBreaks(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>,
                                                   _ cj: icu4s_cj_dictionary_breaks_function?, _ canonical: UnsafePointer<UInt8>?,
                                                   _ compat: UnsafePointer<UInt8>?, _ text: UnsafePointer<UInt32>,
                                                   _ count: Int32, _ start: Int32, _ end: Int32, _ breaks: UnsafeMutablePointer<Int32>,
                                                   _ capacity: Int32) -> Int32 {
    var dictionaries = BreakDictionaries(table, locales)
    // The text in place (it was copied for each call: a quarter of the time of a Thai text).
    let scalars = UnsafeBufferPointer(start: text, count: Int(count))
    var found: [Int] = []
    var current = Int(start)
    while current < Int(end) {
        if let engine = dictionaries.engine(for: scalars[current]) {
            // The run of the engine's characters (DictionaryBreakEngine::findBreaks).
            var runEnd = current
            while runEnd < Int(end) && engine.words.contains(Int(scalars[runEnd])) { runEnd += 1 }
            engine.divideUp(scalars, current, runEnd, into: &found)
            current = runEnd
        } else if let (cjWords, cjTrie) = dictionaries.cjDictionary(for: scalars[current]) {
            // Chinese and Japanese (CjkBreakEngine, in the product SegmentationDictionariesCJ).
            var runEnd = current
            while runEnd < Int(end) && cjWords.contains(Int(scalars[runEnd])) { runEnd += 1 }
            if let cj {
                var inside = [Int32](repeating: 0, count: runEnd - current)
                let written = inside.withUnsafeMutableBufferPointer {
                    cj(cjTrie, locales, canonical, compat, text + current, Int32(runEnd - current), $0.baseAddress!, Int32($0.count))
                }
                for k in 0..<Int(written) { found.append(current + Int(inside[k])) }
            }
            current = runEnd
        } else {
            // Not a character of a dictionary of the data (another script, or ICU4C's UnhandledEngine): no break.
            current += 1
        }
    }
    // ICU4C's cache has the segment's start and end apart from the breaks inside.
    let inside = found.filter { $0 > Int(start) && $0 < Int(end) }
    let written = min(inside.count, Int(capacity))
    for k in 0..<written { breaks[k] = Int32(inside[k]) }
    return Int32(written)
}

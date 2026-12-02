// The engine of rule-based segmentation, ported from ICU4C 80: the forward state machine of RuleBasedBreakIterator
// (common/rbbi.cpp, handleNext) over the rules that ICU4C's rule compiler made (the kinds segmentation/*, DataBuild/
// kind_segmentation.py), and the lookup of ICU4C's code point trie (common/ucptrie.cpp, unicode/ucptrie.h). Forward only:
// a text is segmented from its start. Decision 126. With the dictionaries of the app's data (the product
// SegmentationDictionaries, through the hook icu4s_dictionary_breaks_hook; overnight T6, decision 204), a segment of the
// rules that has dictionary characters is divided again as ICU4C's DictionaryCache does (common/rbbi_cache.cpp,
// populateDictionary); Chinese and Japanese and a script whose dictionary the data does not have are segmented by the
// rules alone.
//
// The structs here hold only pointers and numbers: a copy is a copy of their bytes (the rule on types in CLAUDE.md).

import CData
import Core

/// ICU4C's UCPTrie, read in place (the fast and the small type; values of 8, 16 or 32 bits).
struct CodePointTrie: @unchecked Sendable {
    let base: UnsafeRawPointer
    let dataAt: Int
    let dataLength: Int
    let highStart: UInt32
    let fastMax: UInt32
    let isFast: Bool
    /// 0: 16 bits, 1: 32 bits, 2: 8 bits (UCPTrieValueWidth).
    let width: Int

    init(_ base: UnsafeRawPointer, length: Int) {
        func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }
        precondition(length >= 16 && UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)) == 0x5472_6933, "the segmentation data has an unknown trie")
        let options = u16(4)
        self.base = base
        dataAt = 16 + 2 * u16(6)
        dataLength = ((options & 0xF000) << 4) | u16(8)
        highStart = UInt32(u16(14)) << 9
        isFast = (options >> 6) & 3 == 0
        fastMax = isFast ? 0xFFFF : 0xFFF
        width = options & 7
    }

    @inline(__always)
    private func index(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: 16 + 2 * at, as: UInt16.self))) }

    /// The value of a code point.
    @inline(__always)
    func value(_ c: UInt32) -> UInt32 {
        let at: Int
        if c <= fastMax {
            at = index(Int(c >> 6)) + Int(c & 63)
        } else if c <= 0x10FFFF {
            at = c >= highStart ? dataLength - 2 : smallIndex(c)
        } else {
            at = dataLength - 1
        }
        switch width {
        case 0: return UInt32(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: dataAt + 2 * at, as: UInt16.self)))
        case 1: return UInt32(littleEndian: base.loadUnaligned(fromByteOffset: dataAt + 4 * at, as: UInt32.self))
        default: return UInt32(base.load(fromByteOffset: dataAt + at, as: UInt8.self))
        }
    }

    /// ucptrie_internalSmallIndex of ICU4C.
    private func smallIndex(_ c: UInt32) -> Int {
        var i1 = Int(c >> 14)
        i1 += isFast ? (0x10000 >> 6) - (0x10000 >> 14) : (0x1000 >> 6)
        var i3Block = index(index(i1) + Int((c >> 9) & 31))
        var i3 = Int((c >> 4) & 31)
        var dataBlock: Int
        if i3Block & 0x8000 == 0 {
            dataBlock = index(i3Block + i3)
        } else {
            // 18-bit indexes, in groups of 9 entries for 8 indexes.
            i3Block = (i3Block & 0x7FFF) + (i3 & ~7) + (i3 >> 3)
            i3 &= 7
            dataBlock = (index(i3Block) << (2 + 2 * i3)) & 0x30000
            dataBlock |= index(i3Block + 1 + i3)
        }
        return dataBlock + Int(c & 15)
    }
}

/// The rules of one kind of segmentation in one locale: the forward state table, the trie of character categories and
/// the table of rule statuses.
package struct BreakRules: @unchecked Sendable {
    let base: UnsafeRawPointer
    let categoryCount: Int
    let tableAt: Int
    let rowLength: Int
    let lookAheadResultsSize: Int
    /// The fields of a row have 8 bits (RBBI_8BITS_ROWS), else 16.
    let eightBitRows: Bool
    let trie: CodePointTrie
    let statusAt: Int
    let statusCount: Int
    /// The first category of dictionary characters (fDictCategoriesStart).
    let dictionaryStart: Int
    /// The rules are of words: a break inside a dictionary run has the status of the run's segment (isWordLike of
    /// ICU4C's DictionaryCache: a status above 100), else 0.
    let isWordLike: Bool
    /// The kind segmentation/dictionaries of the app's data and its list of locales; nil: none (a run of dictionary
    /// characters stays one segment of the rules).
    var dictionaries: (table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>)?

    init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        self.base = base
        categoryCount = u32(0)
        let table = u32(4), trieAt = u32(12), trieLength = u32(16)
        statusAt = u32(20)
        statusCount = u32(24) / 4
        // RBBIStateTable: fNumStates, fRowLen, fDictCategoriesStart, fLookAheadResultsSize, fFlags, then the rows.
        rowLength = u32(table + 4)
        dictionaryStart = u32(table + 8)
        lookAheadResultsSize = u32(table + 12)
        eightBitRows = u32(table + 16) & 4 != 0
        tableAt = table + 20
        trie = CodePointTrie(base + trieAt, length: trieLength)
        precondition(statusAt + 4 * statusCount <= bytes.count, "the segmentation data has an unknown format")
        let statusAt = self.statusAt
        isWordLike = (0..<statusCount).contains { Int32(littleEndian: base.loadUnaligned(fromByteOffset: statusAt + 4 * $0, as: Int32.self)) > 100 }
    }

    /// A field of a row: 0 fAccepting, 1 fLookAhead, 2 fTagsIdx, 3 + category fNextState.
    @inline(__always)
    private func field(_ state: Int, _ index: Int) -> Int {
        let at = tableAt + rowLength * state
        if eightBitRows { return Int(base.load(fromByteOffset: at + index, as: UInt8.self)) }
        return Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at + 2 * index, as: UInt16.self)))
    }

    /// The rule status of a set of tags (getRuleStatus of ICU4C: the last, largest value of the set).
    private func status(_ tagsIndex: Int) -> Int {
        func value(_ index: Int) -> Int { Int(Int32(littleEndian: base.loadUnaligned(fromByteOffset: statusAt + 4 * index, as: Int32.self))) }
        guard tagsIndex < statusCount else { return 0 }
        return value(tagsIndex + value(tagsIndex))
    }

    /// The boundaries of a text, as offsets in its code points from 0 to the end, each with its rule status (the status
    /// of the segment that ends there; 0 for the start). As the calls of RuleBasedBreakIterator::next() from the start.
    package func boundaries(_ text: [UInt32]) -> [(offset: Int, status: Int)] {
        // Reserved before the first element: at most one boundary after each scalar (S2).
        var result: [(offset: Int, status: Int)] = []
        result.reserveCapacity(text.count + 1)
        forEachBoundary(text) { result.append(($0, $1)) }
        return result
    }

    /// `boundaries`, each given to `visit` as it is found (for the segmenters, which keep only the indexes: S2,
    /// 2026-11-24, the boundaries were made into an array and mapped into another).
    @inline(__always)
    package func forEachBoundary(_ text: [UInt32], _ visit: (_ offset: Int, _ status: Int) -> Void) {
        var lookAheadMatches = filledArray(-1, count: max(lookAheadResultsSize, 1))
        visit(0, 0)
        var position = 0
        while position < text.count {
            let (next, tags, dictionaryCharacters) = handleNext(text, from: position, &lookAheadMatches)
            // A segment with dictionary characters: the breaks of the dictionaries in it, then its end (BreakCache::
            // populateFollowing and DictionaryCache::following: inside the segment, the status of its end for rules of
            // words, else 0).
            if dictionaryCharacters > 0, next - position > 1, let dictionaries, let engine = icu4s_dictionary_breaks_hook() {
                visitDictionaryBreaks(text, position, next, isWordLike ? status(tags) : 0, dictionaries, engine, visit)
            }
            visit(next, status(tags))
            position = next
        }
    }

    /// The breaks inside a segment of the rules that the app's dictionaries find (DictionaryCache::populateDictionary of
    /// ICU4C; the product SegmentationDictionaries finds the runs of its scripts), each given to `visit` with `status`.
    @inline(never)
    private func visitDictionaryBreaks(_ text: [UInt32], _ start: Int, _ end: Int, _ status: Int,
                                       _ dictionaries: (table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>),
                                       _ engine: icu4s_dictionary_breaks_function, _ visit: (_ offset: Int, _ status: Int) -> Void) {
        var found = [Int32](repeating: 0, count: end - start)
        let count = text.withUnsafeBufferPointer { scalars in
            found.withUnsafeMutableBufferPointer {
                engine(dictionaries.table, dictionaries.locales, scalars.baseAddress!, Int32(text.count), Int32(start), Int32(end), $0.baseAddress!, Int32($0.count))
            }
        }
        for k in 0..<Int(count) { visit(Int(found[k]), status) }
    }

    /// RuleBasedBreakIterator::handleNext of ICU4C: the next boundary after `initial`, the index of its tags, and the
    /// number of dictionary characters read (fDictionaryCharCount).
    private func handleNext(_ text: [UInt32], from initial: Int, _ lookAheadMatches: inout [Int]) -> (Int, Int, Int) {
        var ruleStatusIndex = 0
        var result = initial
        var at = initial
        var c: UInt32? = text[at]
        at += 1
        var state = 1                 // START_STATE
        var atEnd = false             // RBBI_END: the end of the text was read once
        var category = 0
        var dictionaryCharacters = 0
        while true {
            if c == nil {
                if atEnd { break }
                atEnd = true
                category = 1
            } else {
                category = Int(trie.value(c!))
                if category >= dictionaryStart { dictionaryCharacters += 1 }
            }
            state = field(state, 3 + category)
            let accepting = field(state, 0)
            if accepting == 1 {
                result = at
                ruleStatusIndex = field(state, 2)
            } else if accepting > 1 {
                let lookAheadResult = lookAheadMatches[accepting]
                if lookAheadResult >= 0 { return (lookAheadResult, field(state, 2), dictionaryCharacters) }
            }
            let rule = field(state, 1)
            if rule > 1 { lookAheadMatches[rule] = at }
            if state == 0 { break }   // STOP_STATE
            if !atEnd {
                if at < text.count { c = text[at]; at += 1 } else { c = nil }
            }
        }
        if result == initial { return (initial + 1, 0, dictionaryCharacters) }
        return (result, ruleStatusIndex, dictionaryCharacters)
    }
}

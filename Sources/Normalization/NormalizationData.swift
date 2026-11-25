// The data of normalization (the kinds normalization and normalization/compat, DataBuild/kind_normalization.py): tries of
// the values of code points, read in place in the data. From NormalizationData.swift of the user's collation branch of
// swift-foundation, whose lookups this keeps (value, ccc, leadCCC, isInert, hasDecomposition, appendDecomposition,
// quickDecomp); the layout is a smaller one (a trie of 3 levels, the decompositions in UTF-16), and the data is in the
// app's data, not a resource file. Decision 125.
//
// The structs here hold only pointers and numbers: a copy is a copy of their bytes (the rule on types in CLAUDE.md).

import Core

/// Canonical decomposition (full NFD) and the canonical combining class: the kind normalization, key 0. A value is ccc
/// (bits 0..7), lead ccc (8..15), the length of the decomposition in UTF-16 units (16..18; 7: a Hangul syllable, by
/// arithmetic), its offset in the buffer (19..31); 0: inert.
@usableFromInline
package struct NormalizationData: Sendable {
    package let trie: CompactTrie

    package init(trie: CompactTrie) { self.trie = trie }

    /// The packed value of a scalar (see above).
    @inline(__always)
    package func value(_ c: UInt32) -> UInt32 { trie.value(c) }

    /// True if `c` is normalization-inert: ccc 0 and no decomposition.
    @inline(__always)
    func isInert(_ c: UInt32) -> Bool { c < 0xC0 || value(c) == 0 }

    /// The canonical combining class of a scalar.
    @inline(__always)
    package func ccc(_ c: UInt32) -> UInt8 {
        if c < 0x300 { return 0 }  // no combining mark below U+0300
        return UInt8(truncatingIfNeeded: value(c))
    }

    /// True if `c` has a canonical decomposition (Hangul syllables included).
    @inline(__always)
    func hasDecomposition(_ c: UInt32) -> Bool { c >= 0xC0 && (value(c) >> 16) & 7 != 0 }

    // Decision 171.
    /// The ccc of the first and of the last code point of `c`'s full canonical decomposition (`c`'s own ccc twice when it
    /// has none; 0 for a Hangul syllable): ICU4C's FCD16, for FCD and FCC. From one lookup, no buffer.
    @usableFromInline
    func fcd(_ c: UInt32) -> (lead: UInt8, trail: UInt8) {
        if c < 0xC0 { return (0, 0) }
        let v = value(c)
        let length = Int((v >> 16) & 7)
        if length == 0 { let own = c < 0x300 ? 0 : UInt8(truncatingIfNeeded: v); return (own, own) }
        if length == 7 { return (0, 0) }
        // The last code point of the decomposition (UTF-16 in the buffer: a trail surrogate ends a supplementary one).
        let end = Int(v >> 19) + length - 1
        var last = trie.unit(end)
        if last & 0xFC00 == 0xDC00, length > 1 {
            last = 0x10000 + ((trie.unit(end - 1) - 0xD800) << 10) + (last - 0xDC00)
        }
        return (UInt8(truncatingIfNeeded: v >> 8), ccc(last))
    }

    // Decision 170.
    /// The ccc and whether `c` has a canonical decomposition, from one lookup: for the quick check, whose body is emitted
    /// into the app that calls it.
    @usableFromInline
    func cccAndDecomposition(_ c: UInt32) -> (ccc: UInt8, decomposes: Bool) {
        let v = value(c)
        return (c < 0x300 ? 0 : UInt8(truncatingIfNeeded: v), c >= 0xC0 && (v >> 16) & 7 != 0)
    }

    /// The ccc of the first scalar of `c`'s full decomposition (`c`'s own ccc if it has none): "lccc". Not 0: the NFD of
    /// text that starts at `c` can depend on what comes before it.
    @inline(__always)
    package func leadCCC(_ c: UInt32) -> UInt8 {
        if c < 0xC0 { return 0 }
        return UInt8(truncatingIfNeeded: value(c) >> 8)
    }

    /// Appends the full canonical decomposition of `c`. False when it has none (nothing appended).
    @inline(__always)
    package func appendDecomposition(of c: UInt32, to out: inout [UInt32]) -> Bool {
        if c < 0xC0 { return false }
        let v = value(c)
        let length = Int((v >> 16) & 7)
        if length == 0 { return false }
        if length == 7 {
            // A Hangul syllable: L V (T) by arithmetic.
            let s = Int(c) - 0xAC00
            out.append(UInt32(0x1100 + s / 588))
            out.append(UInt32(0x1161 + (s % 588) / 28))
            if s % 28 != 0 { out.append(UInt32(0x11A7 + s % 28)) }
            return true
        }
        trie.appendUnits(Int(v >> 19), length, to: &out)
        return true
    }

    /// The number of scalars of the full canonical decomposition of `c`; 0 when it has none.
    package func fullDecompositionCount(of c: UInt32) -> Int {
        var scalars: [UInt32] = []
        return appendDecomposition(of: c, to: &scalars) ? scalars.count : 0
    }

    /// A decomposition of exactly a starter and one combining mark, both in the BMP (the common Latin case), from one
    /// lookup; nil otherwise.
    @inline(__always)
    func quickDecomp(_ c: UInt32) -> (base: UInt32, mark: UInt32)? {
        let v = value(c)
        guard (v >> 16) & 7 == 2 else { return nil }
        let offset = Int(v >> 19)
        let base = trie.unit(offset), mark = trie.unit(offset + 1)
        guard base & 0xF800 != 0xD800, mark & 0xF800 != 0xD800, ccc(base) == 0, ccc(mark) != 0 else { return nil }
        return (base, mark)
    }
}

/// The full compatibility decomposition (NFKD) where it differs from the canonical one: the kind normalization/compat.
/// A value is the offset (bits 5..31) and the length in UTF-16 units (0..4).
@usableFromInline
package struct CompatibilityData: Sendable {
    package let trie: CompactTrie

    /// True if `c` has a compatibility decomposition of its own.
    @inline(__always)
    func has(_ c: UInt32) -> Bool { c >= 0xA0 && trie.value(c) != 0 }

    /// `has`, for the quick check (see NormalizationData.cccAndDecomposition).
    @usableFromInline
    func hasDecomposition(_ c: UInt32) -> Bool { has(c) }

    /// Appends the full compatibility decomposition of `c`. False when it has none of its own.
    @inline(__always)
    func appendDecomposition(of c: UInt32, to out: inout [UInt32]) -> Bool {
        if c < 0xA0 { return false }
        let v = trie.value(c)
        if v == 0 { return false }
        trie.appendUnits(Int(v >> 5), Int(v & 31), to: &out)
        return true
    }
}

/// The canonical compositions: the kind normalization, key 2 (see DataBuild/kind_normalization.py), and Hangul.
package struct Compositions: @unchecked Sendable {
    let base: UnsafeRawPointer
    let bmpCount: Int
    let otherCount: Int

    init(_ bytes: UnsafeRawBufferPointer) {
        base = bytes.baseAddress!
        bmpCount = Int(UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)))
        otherCount = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
        precondition(8 + 6 * bmpCount + 12 * otherCount == bytes.count, "the normalization data has an unknown format")
    }

    /// The primary composite of 2 scalars, or nil.
    func composite(_ first: UInt32, _ second: UInt32) -> UInt32? {
        // Hangul: L + V, and LV + T.
        if first >= 0x1100 && first <= 0x1112 && second >= 0x1161 && second <= 0x1175 {
            return 0xAC00 + ((first - 0x1100) * 21 + (second - 0x1161)) * 28
        }
        if first >= 0xAC00 && first <= 0xD7A3 && (first - 0xAC00) % 28 == 0 && second >= 0x11A8 && second <= 0x11C2 {
            return first + (second - 0x11A7)
        }
        if first <= 0xFFFF && second <= 0xFFFF {
            // The pairs of the BMP as one key, first << 16 | second, in a binary search without branches (the
            // compare picks the half): S2, 2026-11-24, the search with two compares per step was a quarter of NFC.
            guard bmpCount > 0 else { return nil }
            func u16(_ at: Int) -> UInt32 { UInt32(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }
            func key(_ index: Int) -> UInt32 { u16(8 + 6 * index) << 16 | u16(8 + 6 * index + 2) }
            let wanted = first << 16 | second
            var low = 0, count = bmpCount
            while count > 1 {
                let half = count / 2
                low = key(low + half) <= wanted ? low + half : low
                count -= half
            }
            return key(low) == wanted ? u16(8 + 6 * low + 4) : nil
        }
        return search(count: otherCount, at: 8 + 6 * bmpCount, size: 12, first, second) { at in
            UInt32(littleEndian: self.base.loadUnaligned(fromByteOffset: at, as: UInt32.self))
        }
    }

    /// A binary search for (first, second) in a sorted list of triples; the third of the triple.
    @inline(__always)
    private func search(count: Int, at start: Int, size: Int, _ first: UInt32, _ second: UInt32, _ read: (Int) -> UInt32) -> UInt32? {
        let step = size / 3
        var low = 0, high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let at = start + middle * size
            let a = read(at), b = read(at + step)
            if a == first && b == second { return read(at + 2 * step) }
            if a < first || (a == first && b < second) { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

// Decision 170.
/// The property NFC_QC (the kind normalization, key 3): the code points that are Maybe (a sorted list) and
/// the ranges that are No (sorted); the others are Yes.
@usableFromInline
package struct NFCQuickCheck: @unchecked Sendable {
    @usableFromInline let base: UnsafeRawPointer
    @usableFromInline let maybeCount: Int
    @usableFromInline let noCount: Int

    init(_ bytes: UnsafeRawBufferPointer) {
        base = bytes.baseAddress!
        maybeCount = Int(UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)))
        noCount = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
        precondition(8 + 4 * maybeCount + 8 * noCount == bytes.count, "the normalization data has an unknown format")
    }

    // Emitted into the app that calls the quick check (decision 170).
    @_alwaysEmitIntoClient
    func read(_ at: Int) -> UInt32 { UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }

    /// NFC_QC=Maybe: the code point may compose with the one before it.
    @_alwaysEmitIntoClient
    func isMaybe(_ c: UInt32) -> Bool {
        var low = 0, high = maybeCount - 1
        while low <= high {
            let middle = (low + high) / 2, value = read(8 + 4 * middle)
            if value == c { return true }
            if value < c { low = middle + 1 } else { high = middle - 1 }
        }
        return false
    }

    /// NFC_QC=No: the code point never stays in NFC.
    @_alwaysEmitIntoClient
    func isNo(_ c: UInt32) -> Bool {
        let start = 8 + 4 * maybeCount
        var low = 0, high = noCount - 1
        while low <= high {
            let middle = (low + high) / 2
            if c < read(start + 8 * middle) { high = middle - 1 } else if c > read(start + 8 * middle + 4) { low = middle + 1 } else { return true }
        }
        return false
    }
}

extension CanonicalNormalization: @unchecked @retroactive Sendable {}
extension CompatibilityNormalization: @unchecked @retroactive Sendable {}

/// The bytes of a value of root (key) in a table of the kinds normalization and normalization/compat.
func rootValue(_ table: TableReader, _ key: Int) -> UnsafeRawBufferPointer {
    guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: key) else {
        preconditionFailure("the data table \(table) has no normalization data")
    }
    return table.largeValue(reference)
}

extension CanonicalNormalization {
    /// The canonical data, for normalization and for collation (which needs only NFD).
    package var data: NormalizationData {
        NormalizationData(trie: CompactTrie(rootValue(TableReader(table: self.table, locales: self.locales, kind: 21, name: "normalization"), 0)))
    }

    package var compositions: Compositions {
        Compositions(rootValue(TableReader(table: self.table, locales: self.locales, kind: 21, name: "normalization"), 2))
    }

    package var quickCheck: NFCQuickCheck {
        NFCQuickCheck(rootValue(TableReader(table: self.table, locales: self.locales, kind: 21, name: "normalization"), 3))
    }
}

extension CompatibilityNormalization {
    package var data: NormalizationData {
        NormalizationData(trie: CompactTrie(rootValue(TableReader(table: self.canonical, locales: self.locales, kind: 21, name: "normalization"), 0)))
    }

    package var compositions: Compositions {
        Compositions(rootValue(TableReader(table: self.canonical, locales: self.locales, kind: 21, name: "normalization"), 2))
    }

    package var quickCheck: NFCQuickCheck {
        NFCQuickCheck(rootValue(TableReader(table: self.canonical, locales: self.locales, kind: 21, name: "normalization"), 3))
    }

    package var compatibility: CompatibilityData {
        CompatibilityData(trie: CompactTrie(rootValue(TableReader(table: self.compat, locales: self.locales, kind: 22, name: "normalization/compat"), 0)))
    }
}

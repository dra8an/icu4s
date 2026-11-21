// The data of normalization (the kinds normalization and normalization/compat, DataBuild/kind_normalization.py): tries of
// the values of code points, read in place in the data. From NormalizationData.swift of the user's collation branch of
// swift-foundation, whose lookups this keeps (value, ccc, leadCCC, isInert, hasDecomposition, appendDecomposition,
// quickDecomp); the layout is a smaller one (a trie of 3 levels, the decompositions in UTF-16), and the data is in the
// app's data, not a resource file. Decision 125.
//
// The structs here hold only pointers and numbers: a copy is a copy of their bytes (the rule on types in CLAUDE.md).

import Core

/// A trie of the values of code points, and its buffer of decompositions (see DataBuild/kind_normalization.py).
package struct NormalizationTrie: @unchecked Sendable {
    let base: UnsafeRawPointer
    package let limit: UInt32
    package let topShift: UInt32
    package let dataShift: UInt32
    let valuesAt: Int
    package let topAt: Int
    package let middleAt: Int
    package let dataAt: Int
    let bufferAt: Int

    /// The trie in the bytes of a value of the data.
    init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        self.base = base
        limit = UInt32(u32(0))
        topShift = UInt32(u32(4))
        dataShift = UInt32(u32(8))
        valuesAt = 32
        topAt = valuesAt + 4 * u32(12)
        middleAt = topAt + 2 * u32(16)
        dataAt = middleAt + 2 * u32(20)
        bufferAt = dataAt + 2 * u32(24)
        precondition(bufferAt + 2 * u32(28) == bytes.count, "the normalization data has an unknown format")
    }

    @inline(__always)
    private func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }

    /// The value of a code point; 0 from `limit` on.
    @inline(__always)
    func value(_ c: UInt32) -> UInt32 {
        guard c < limit else { return 0 }
        let top = u16(topAt + 2 * Int(c >> topShift))
        let middle = u16(middleAt + 2 * ((top << Int(topShift - dataShift)) + Int((c >> dataShift) & ((1 << (topShift - dataShift)) - 1))))
        let data = u16(dataAt + 2 * ((middle << Int(dataShift)) + Int(c & ((1 << dataShift) - 1))))
        return UInt32(littleEndian: base.loadUnaligned(fromByteOffset: valuesAt + 4 * data, as: UInt32.self))
    }

    /// Appends the code points of `count` UTF-16 units of the buffer, from `offset` on.
    @inline(__always)
    func appendUnits(_ offset: Int, _ count: Int, to out: inout [UInt32]) {
        var index = offset
        let end = offset + count
        while index < end {
            let unit = UInt32(u16(bufferAt + 2 * index))
            if unit & 0xFC00 == 0xD800, index + 1 < end {
                out.append(0x10000 + ((unit - 0xD800) << 10) + (UInt32(u16(bufferAt + 2 * (index + 1))) - 0xDC00))
                index += 2
            } else {
                out.append(unit)
                index += 1
            }
        }
    }

    /// The UTF-16 unit of the buffer at an offset.
    @inline(__always)
    func unit(_ offset: Int) -> UInt32 { UInt32(u16(bufferAt + 2 * offset)) }
}

/// Canonical decomposition (full NFD) and the canonical combining class: the kind normalization, key 0. A value is ccc
/// (bits 0..7), lead ccc (8..15), the length of the decomposition in UTF-16 units (16..18; 7: a Hangul syllable, by
/// arithmetic), its offset in the buffer (19..31); 0: inert.
package struct NormalizationData: Sendable {
    package let trie: NormalizationTrie

    package init(trie: NormalizationTrie) { self.trie = trie }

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

    /// The ccc of the first scalar of `c`'s full decomposition (`c`'s own ccc if it has none): "lccc". Not 0: the NFD of
    /// text that starts at `c` can depend on what comes before it.
    @inline(__always)
    package func leadCCC(_ c: UInt32) -> UInt8 {
        if c < 0xC0 { return 0 }
        return UInt8(truncatingIfNeeded: value(c) >> 8)
    }

    /// Appends the full canonical decomposition of `c`. False when it has none (nothing appended).
    @inline(__always)
    func appendDecomposition(of c: UInt32, to out: inout [UInt32]) -> Bool {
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
package struct CompatibilityData: Sendable {
    package let trie: NormalizationTrie

    /// True if `c` has a compatibility decomposition of its own.
    @inline(__always)
    func has(_ c: UInt32) -> Bool { c >= 0xA0 && trie.value(c) != 0 }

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
            return search(count: bmpCount, at: 8, size: 6, first, second) { at in
                UInt32(UInt16(littleEndian: self.base.loadUnaligned(fromByteOffset: at, as: UInt16.self)))
            }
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
        NormalizationData(trie: NormalizationTrie(rootValue(TableReader(table: self.table, locales: self.locales, kind: 21, name: "normalization"), 0)))
    }

    package var compositions: Compositions {
        Compositions(rootValue(TableReader(table: self.table, locales: self.locales, kind: 21, name: "normalization"), 2))
    }
}

extension CompatibilityNormalization {
    package var data: NormalizationData {
        NormalizationData(trie: NormalizationTrie(rootValue(TableReader(table: self.canonical, locales: self.locales, kind: 21, name: "normalization"), 0)))
    }

    package var compositions: Compositions {
        Compositions(rootValue(TableReader(table: self.canonical, locales: self.locales, kind: 21, name: "normalization"), 2))
    }

    package var compatibility: CompatibilityData {
        CompatibilityData(trie: NormalizationTrie(rootValue(TableReader(table: self.compat, locales: self.locales, kind: 22, name: "normalization/compat"), 0)))
    }
}

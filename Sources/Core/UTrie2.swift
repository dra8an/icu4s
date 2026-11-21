// ICU4C's UTrie2, read in place in its serialized form: the trie of ICU4C's case properties (16-bit values, the module
// CaseMapping) and of its collation data (32-bit values, the module Collation). Ported from UTrie2.swift of the user's
// collation branch of swift-foundation (itself from ICU4C's utrie2.h, utrie2_impl.h, utrie2.cpp), for both widths and
// without a copy of the data. Decision 127.
//
// Serialized layout (little-endian): u32 signature "Tri2" (0x54726932), u16 options (bits 3..0: 0 for 16-bit values, 1
// for 32-bit), u16 indexLength, u16 shiftedDataLength (dataLength >> 2), u16 index2NullOffset, u16 dataNullOffset, u16
// shiftedHighStart (highStart >> 11); then u16 index[indexLength]; then the data: for 16-bit values u16
// data[dataLength], whose offsets in the index already count the index (one array, as ICU4C has it); for 32-bit values
// u32 data[dataLength].

/// A trie of the values of code points. Only pointers and numbers: a copy is a copy of its bytes.
package struct UTrie2: @unchecked Sendable {
    let base: UnsafeRawPointer
    /// The index starts at 16; the 32-bit data at `dataAt`.
    let dataAt: Int
    let is32: Bool
    let highStart: UInt32
    let highValueIndex: Int
    let badValueIndex: Int

    /// The trie at the start of `bytes`.
    package init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }
        precondition(bytes.count >= 16 && UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)) == 0x5472_6932, "the data has an unknown trie")
        self.base = base
        is32 = u16(4) & 0xF == 1
        let indexLength = u16(6)
        let dataLength = u16(8) << 2
        highStart = UInt32(u16(14)) << 11
        dataAt = 16 + 2 * indexLength
        // For 16-bit values the offsets count the index (UTRIE2_GET16 reads index[], with indexLength as the offset of
        // the data); for 32-bit values they do not.
        highValueIndex = dataLength - 4 + (is32 ? 0 : indexLength)
        badValueIndex = 0x80 + (is32 ? 0 : indexLength)
        precondition(dataAt + dataLength * (is32 ? 4 : 2) <= bytes.count, "the data has an unknown trie")
    }

    @inline(__always)
    private func index(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: 16 + 2 * at, as: UInt16.self))) }

    @inline(__always)
    private func data(_ at: Int) -> UInt32 {
        if is32 { return UInt32(littleEndian: base.loadUnaligned(fromByteOffset: dataAt + 4 * at, as: UInt32.self)) }
        return UInt32(index(at))
    }

    /// The data offset of the block of 32 values that holds a BMP code point: get(c) is dataValue(bmpBlockOffset(c) + c & 0x1F).
    /// For a scan of the data one block at a time (the collator's set-up, from the user's collation branch).
    package func bmpBlockOffset(_ c: UInt32) -> Int {
        let i2 = (0xD800...0xDBFF).contains(c) ? 0x140 + (c >> 5) : c >> 5
        return index(Int(i2)) << 2
    }

    /// The value at an offset of the data.
    @inline(__always)
    package func dataValue(_ at: Int) -> UInt32 { data(at) }

    /// The value of a code point (UTRIE2_GET16 / UTRIE2_GET32, _UTRIE2_INDEX_FROM_CP of ICU4C).
    @inline(__always)
    package func get(_ c: UInt32) -> UInt32 {
        if c < 0xD800 {
            return data((index(Int(c >> 5)) << 2) + Int(c & 0x1F))
        } else if c <= 0xFFFF {
            // Lead-surrogate code points have an index-2 block of their own, after the one of the BMP.
            let i2 = c <= 0xDBFF ? 0x140 + (c >> 5) : c >> 5
            return data((index(Int(i2)) << 2) + Int(c & 0x1F))
        } else if c <= 0x10FFFF {
            if c >= highStart { return data(highValueIndex) }
            let i2 = index(Int(0x820 + (c >> 11))) + Int((c >> 5) & 0x3F)
            return data((index(i2) << 2) + Int(c & 0x1F))
        }
        return data(badValueIndex)
    }
}

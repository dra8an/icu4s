// A trie of 3 levels for the values of code points, read in place (DataBuild/compact_trie.py): the data of normalization
// and of title casing. Moved from the module Normalization when title casing needed it too (decision 127).
//
// Only pointers and numbers: a copy is a copy of its bytes (the rule on types in CLAUDE.md).

/// A trie of the values of code points, and its buffer of UTF-16 units.
package struct CompactTrie: @unchecked Sendable {
    let base: UnsafeRawPointer
    let limit: UInt32
    let topShift: UInt32
    let dataShift: UInt32
    /// The data entries have 4 bits, 2 in a byte (a trie of at most 16 values).
    let nibbles: Bool
    // Decision 145.
    /// The data entries have 8 bits (a trie of at most 256 values).
    let eight: Bool
    let valuesAt: Int
    let topAt: Int
    let middleAt: Int
    let dataAt: Int
    let bufferAt: Int

    /// The trie in the bytes of a value of the data.
    package init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        self.base = base
        limit = UInt32(u32(0))
        topShift = UInt32(u32(4))
        dataShift = UInt32(u32(8) & 0xFF)
        nibbles = u32(8) & 0x100 != 0
        eight = u32(8) & 0x200 != 0
        valuesAt = 32
        topAt = valuesAt + 4 * u32(12)
        middleAt = topAt + 2 * u32(16)
        dataAt = middleAt + 2 * u32(20)
        bufferAt = dataAt + (nibbles ? ((u32(24) + 1) / 2 + 1) & ~1 : eight ? (u32(24) + 1) & ~1 : 2 * u32(24))
        precondition(bufferAt + 2 * u32(28) == bytes.count, "the normalization data has an unknown format")
    }

    @inline(__always)
    private func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }

    /// The value of a code point; 0 from `limit` on.
    @inline(__always)
    package func value(_ c: UInt32) -> UInt32 {
        guard c < limit else { return 0 }
        let top = u16(topAt + 2 * Int(c >> topShift))
        let middle = u16(middleAt + 2 * ((top << Int(topShift - dataShift)) + Int((c >> dataShift) & ((1 << (topShift - dataShift)) - 1))))
        let entry = (middle << Int(dataShift)) + Int(c & ((1 << dataShift) - 1))
        let data = nibbles ? Int(base.load(fromByteOffset: dataAt + entry / 2, as: UInt8.self) >> UInt8(4 * (entry & 1)) & 15)
            : eight ? Int(base.load(fromByteOffset: dataAt + entry, as: UInt8.self)) : u16(dataAt + 2 * entry)
        return UInt32(littleEndian: base.loadUnaligned(fromByteOffset: valuesAt + 4 * data, as: UInt32.self))
    }

    /// Appends the code points of `count` UTF-16 units of the buffer, from `offset` on.
    @inline(__always)
    package func appendUnits(_ offset: Int, _ count: Int, to out: inout [UInt32]) {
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
    package func unit(_ offset: Int) -> UInt32 { UInt32(u16(bufferAt + 2 * offset)) }
}

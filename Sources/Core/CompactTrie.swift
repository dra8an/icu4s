// A trie of 3 levels for the values of code points, read in place (DataBuild/compact_trie.py): the data of normalization
// and of title casing. Moved from the module Normalization when title casing needed it too (decision 127).
//
// Only pointers and numbers: a copy is a copy of its bytes (the rule on types in CLAUDE.md).

/// A trie of the values of code points, and its buffer of UTF-16 units.
@usableFromInline
package struct CompactTrie: @unchecked Sendable {
    // @usableFromInline: read by `forEachRun`, which is emitted into the modules that call it.
    @usableFromInline let base: UnsafeRawPointer
    @usableFromInline let limit: UInt32
    @usableFromInline let topShift: UInt32
    @usableFromInline let dataShift: UInt32
    /// The data entries have 4 bits, 2 in a byte (a trie of at most 16 values).
    @usableFromInline let nibbles: Bool
    // Decision 145.
    /// The data entries have 8 bits (a trie of at most 256 values).
    @usableFromInline let eight: Bool
    @usableFromInline let valuesAt: Int
    @usableFromInline let topAt: Int
    @usableFromInline let middleAt: Int
    @usableFromInline let dataAt: Int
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

    @_alwaysEmitIntoClient @inline(__always)
    func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }

    /// The index into the values of a data entry.
    @_alwaysEmitIntoClient @inline(__always)
    func dataIndex(_ entry: Int) -> Int {
        nibbles ? Int(base.load(fromByteOffset: dataAt + entry / 2, as: UInt8.self) >> UInt8(4 * (entry & 1)) & 15)
            : eight ? Int(base.load(fromByteOffset: dataAt + entry, as: UInt8.self)) : u16(dataAt + 2 * entry)
    }

    /// The value at an index of the values.
    @_alwaysEmitIntoClient @inline(__always)
    func value(atIndex data: Int) -> UInt32 { UInt32(littleEndian: base.loadUnaligned(fromByteOffset: valuesAt + 4 * data, as: UInt32.self)) }

    /// The first data entry of the block of a code point below `limit`.
    @_alwaysEmitIntoClient @inline(__always)
    func blockEntry(_ c: UInt32) -> Int {
        let top = u16(topAt + 2 * Int(c >> topShift))
        let middle = u16(middleAt + 2 * ((top << Int(topShift - dataShift)) + Int((c >> dataShift) & ((1 << (topShift - dataShift)) - 1))))
        return middle << Int(dataShift)
    }

    /// The value of a code point; 0 from `limit` on.
    @usableFromInline @inline(__always)
    package func value(_ c: UInt32) -> UInt32 {
        guard c < limit else { return 0 }
        return value(atIndex: dataIndex(blockEntry(c) + Int(c & ((1 << dataShift) - 1))))
    }

    /// The runs of code points of the same value, in order, all of 0...0x10FFFF (ICU4C's ucptrie_getRange): a data block
    /// whose entries all have one value is one step (a block that repeats the one before is not checked again) (S2, 2026-11-24: a set of a property was
    /// made by a lookup of every code point, 15 ms).
    @_alwaysEmitIntoClient
    package func forEachRun(_ visit: (_ first: UInt32, _ last: UInt32, _ value: UInt32) -> Void) {
        let blockSize = 1 << Int(dataShift)
        // The last block seen and its one data index (-1: several): the blocks that repeat (whole planes of one value)
        // come one after another.
        var lastEntry = -1, lastKnown = -1
        var start: UInt32 = 0, current = value(0)
        func step(_ c: UInt32, _ value: UInt32) {
            if value != current {
                visit(start, c - 1, current)
                (start, current) = (c, value)
            }
        }
        var c: UInt32 = 0
        while c < limit {
            if c + UInt32(blockSize) > limit {
                // A last block that `limit` cuts: the code points from `limit` on have 0.
                for x in c..<limit { step(x, value(x)) }
                c = limit
                break
            }
            let entry = blockEntry(c)
            let known: Int
            if entry == lastEntry {
                known = lastKnown
            } else {
                let first = dataIndex(entry)
                var same = true
                for k in 1..<blockSize where dataIndex(entry + k) != first {
                    same = false
                    break
                }
                known = same ? first : -1
                (lastEntry, lastKnown) = (entry, known)
            }
            if known >= 0 {
                step(c, value(atIndex: known))
            } else {
                for k in 0..<UInt32(blockSize) { step(c + k, value(atIndex: dataIndex(entry + Int(k)))) }
            }
            c += UInt32(blockSize)
        }
        if c <= 0x10FFFF { step(c, 0) }
        visit(start, 0x10FFFF, current)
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

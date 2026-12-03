// The values of an enumerated property in the data (the kinds properties/*, decision 173), read in place: a CompactTrie,
// or a sorted list of ranges when that is at most half the trie's bytes (DataBuild/kind_properties.py). A module of its
// own (overnight T9), so that a module that needs one property (PersonNames: the Script; StringPrep: the Bidi_Class)
// reads it without the module UnicodeProperties, whose CodePointMap wraps this; not in Core, which every app links.

import Core

/// The bytes of the root value (locale "und", key 0) of a property kind: where every reader of the property data
/// starts (the property tables, the names of properties, the character names).
package func propertyRootValue(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) -> UnsafeRawBufferPointer {
    let reader = TableReader(table: table, locales: locales, kind: kind, name: name)
    guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: 0) else {
        preconditionFailure("the data has no \(name)")
    }
    return reader.largeValue(reference)
}

/// The values of an enumerated property, with ICU4C's numbers. Not inlinable: a call into Core, where the trie's lookup
/// is inlined, is 2 to 3 times as fast as the inlined code of CodePointMap was (property.gc.trie 22.4 -> 7.3 ns), and smaller.
@usableFromInline
package struct CodePointValues: @unchecked Sendable {
    /// The trie, or nil for the list of ranges.
    @usableFromInline package let trie: CompactTrie?
    @usableFromInline let ranges: UnsafeRawPointer?
    /// The number of ranges of the list.
    @usableFromInline package let rangeCount: Int

    /// The value of root, key 0, of a property's table.
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = propertyRootValue(table, locales, kind: kind, name: name)
        let base = bytes.baseAddress!
        if UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)) == 0xFFFF_FFFF {
            // The list of ranges: u32 FFFFFFFF, u32 count, then u32 (first << 11 | value) each.
            rangeCount = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
            precondition(8 + 4 * rangeCount == bytes.count, "the property data has an unknown format")
            (trie, ranges) = (nil, base + 8)
        } else {
            (trie, ranges, rangeCount) = (CompactTrie(bytes), nil, 0)
        }
    }

    /// The entry of a range of the list: its first code point and its value.
    @usableFromInline @inline(__always)
    package func range(_ i: Int) -> (first: UInt32, value: Int) {
        let entry = UInt32(littleEndian: ranges!.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self))
        return (entry >> 11, Int(entry & 0x7FF))
    }

    /// The value of a code point.
    @usableFromInline @inline(__always)
    package func value(_ c: UInt32) -> Int {
        if let trie { return Int(trie.value(c)) }
        // The last range that starts at or before the code point, by a binary search without branches (S2, 2026-11-24).
        guard rangeCount > 0 else { return 0 }
        var low = 0, n = rangeCount
        while n > 1 {
            let half = n / 2
            low = range(low + half).first <= c ? low + half : low
            n -= half
        }
        return range(low).value
    }
}

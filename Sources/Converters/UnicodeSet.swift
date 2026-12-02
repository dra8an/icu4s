// The Unicode set of a converter (ICU4C: ucnv_getUnicodeSet, with each converter's getUnicodeSet): the code points,
// and the strings, that the converter can write and read back; with fallbacks, also those that it only writes.

/// The set that ucnv_getUnicodeSet fills: code points as ranges in rising order, and strings (of the extension
/// tables: more than one code point that are one character of the charset), sorted.
public struct ConverterUnicodeSet: Sendable, Equatable {
    /// The code points of the set, as ranges in rising order.
    public var ranges: [ClosedRange<UInt32>]
    /// The strings of the set, in UTF-16, sorted: more than one code point that are one character of the charset.
    public var strings: [[UInt16]]

    package init(ranges: [ClosedRange<UInt32>], strings: [[UInt16]]) { (self.ranges, self.strings) = (ranges, strings) }
}

/// Which set: ICU4C's UCNV_ROUNDTRIP_SET and UCNV_ROUNDTRIP_AND_FALLBACK_SET.
public enum UnicodeSetKind: Sendable {
    /// What the converter writes and reads back the same (UCNV_ROUNDTRIP_SET).
    case roundtrip
    /// Also what it only writes, with a fallback mapping (UCNV_ROUNDTRIP_AND_FALLBACK_SET).
    case roundtripAndFallback
}

/// The filters of ICU4C (UConverterSetFilter): which mappings of a table go to the set of a converter with states.
package enum SetFilter {
    case none, dbcsOnly, iso2022CN, shiftJIS, gr94DBCS, hz
}

/// A set being filled (ICU4C's USetAdder).
package struct UnicodeSetBuilder {
    package var bits = [UInt64](repeating: 0, count: 0x110000 / 64)
    package var strings = Set<[UInt16]>()

    package init() {}

    package mutating func add(_ c: UInt32) { bits[Int(c >> 6)] |= 1 << (c & 63) }
    package mutating func add(_ range: ClosedRange<UInt32>) { for c in range { add(c) } }
    package mutating func remove(_ c: UInt32) { bits[Int(c >> 6)] &= ~(1 << (c & 63)) }
    package mutating func remove(_ range: ClosedRange<UInt32>) { for c in range { remove(c) } }
    package mutating func addString(_ s: [UInt16]) { strings.insert(s) }

    package var set: ConverterUnicodeSet {
        var ranges: [ClosedRange<UInt32>] = []
        var start: UInt32?
        for c in UInt32(0)...0x110000 {
            let has = c < 0x110000 && bits[Int(c >> 6)] & (1 << (c & 63)) != 0
            if has && start == nil { start = c }
            if !has, let s = start {
                ranges.append(s...(c - 1))
                start = nil
            }
        }
        // ICU4C's UnicodeSet adds a string of one code point as the code point; the rest sort by code units.
        var codePoints = ranges
        var rest: [[UInt16]] = []
        for s in strings {
            if s.count == 1 || (s.count == 2 && s[0] & 0xFC00 == 0xD800 && s[1] & 0xFC00 == 0xDC00) {
                let c = s.count == 1 ? UInt32(s[0]) : (UInt32(s[0]) << 10) + UInt32(s[1]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                if !codePoints.contains(where: { $0.contains(c) }) { codePoints.append(c...c) }
            } else {
                rest.append(s)
            }
        }
        if codePoints.count != ranges.count {
            var merged = UnicodeSetBuilder()
            for range in codePoints { merged.add(range) }
            codePoints = merged.set.ranges
        }
        return ConverterUnicodeSet(ranges: codePoints, strings: rest.sorted { $0.lexicographicallyPrecedes($1) })
    }
}

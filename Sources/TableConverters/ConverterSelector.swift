// The converter selector (ICU4C: ucnvsel_open, ucnvsel_selectForString, ucnvsel_selectForUTF8): which of some
// converters can convert all of a text.
//
// ICU4C puts the Unicode sets of the converters into one trie of bit vectors. Here each converter keeps its own
// ranges, and a text is checked against each of them; the answers are the same. ucnvsel_serialize has no
// counterpart: a selector is made again from the converters, which an app has anyway.

import Converters
import Core

/// Which of some converters can convert all of a text (ICU4C's UConverterSelector): made from the converters and the
/// code points to leave out, it gives, for a text, the names of the converters whose sets hold all its code points.
public struct ConverterSelector: Sendable {
    /// The names of the converters, as they were given, in their order.
    public let names: [String]
    /// For each converter: the ranges of its set, with the excluded code points, sorted and joined.
    let ranges: [[ClosedRange<UInt32>]]
    /// For each code point below U+0800: the converters that have it, a bit for each (with at most 64 converters; else
    /// empty). ICU4C's selector has such a mask for every code point in a trie (S2, 2026-11-24: each converter's ranges
    /// were searched for each distinct code point).
    let lowMasks: [UInt64]
    static let lowLimit: UInt32 = 0x800

    /// The selector of the names with the data given (the tests).
    @usableFromInline
    package init?(names given: [String]? = nil, excluding excluded: [ClosedRange<UInt32>] = [], kind: UnicodeSetKind = .roundtrip,
                  converterNames: ConverterNames, tables: ConverterTables?) {
        let names = given ?? Converter.available(names: converterNames, tables: tables)
        var sets: [[ClosedRange<UInt32>]] = []
        for name in names {
            guard let converter = Converter(named: name, names: converterNames, tables: tables) else { return nil }
            sets.append(converter.unicodeSet(kind).ranges)
        }
        self.init(names: names, sets: sets, excluding: excluded)
    }

    /// A selector from the sets of the converters, made already.
    package init(names: [String], sets: [[ClosedRange<UInt32>]], excluding excluded: [ClosedRange<UInt32>]) {
        let ranges = sets.map { ConverterSelector.joined($0 + excluded) }
        (self.names, self.ranges) = (names, ranges)
        lowMasks = names.count > 64 ? [] : (0..<ConverterSelector.lowLimit).map { c in
            var mask: UInt64 = 0
            for i in ranges.indices where ConverterSelector.contains(ranges[i], c) { mask |= 1 << UInt64(i) }
            return mask
        }
    }

    static func joined(_ ranges: [ClosedRange<UInt32>]) -> [ClosedRange<UInt32>] {
        var out: [ClosedRange<UInt32>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = out.last, range.lowerBound <= last.upperBound &+ 1 {
                out[out.count - 1] = last.lowerBound...max(last.upperBound, range.upperBound)
            } else {
                out.append(range)
            }
        }
        return out
    }

    static func contains(_ ranges: [ClosedRange<UInt32>], _ c: UInt32) -> Bool {
        var low = 0, high = ranges.count
        while low < high {
            let middle = (low + high) / 2
            if ranges[middle].upperBound < c { low = middle + 1 } else { high = middle }
        }
        return low < ranges.count && ranges[low].contains(c)
    }

    /// The converters (by their names, in their order) whose sets have all these code points.
    func select<S: Sequence<UInt32>>(codePoints: S) -> [String] {
        guard !lowMasks.isEmpty else {
            let distinct = Array(Set(codePoints))
            return names.indices.filter { i in distinct.allSatisfy { ConverterSelector.contains(ranges[i], $0) } }.map { names[$0] }
        }
        // The converters that are left: a code point removes those that do not have it; none left ends the search.
        var left: UInt64 = names.count == 64 ? ~0 : (1 << UInt64(names.count)) - 1
        for c in codePoints {
            if c < ConverterSelector.lowLimit {
                left &= lowMasks[Int(c)]
            } else {
                var each = left
                while each != 0 {
                    let i = each.trailingZeroBitCount
                    if !ConverterSelector.contains(ranges[i], c) { left &= ~(1 << UInt64(i)) }
                    each &= each - 1
                }
            }
            if left == 0 { break }
        }
        // The names of the converters left, in their order, in one array (S2, 2026-11-24: a filter and a map).
        var result: [String] = []
        result.reserveCapacity(left.nonzeroBitCount)
        while left != 0 {
            result.append(names[left.trailingZeroBitCount])
            left &= left - 1
        }
        return result
    }

    /// ucnvsel_selectForString: the converters that can convert all of the UTF-16 text. A lone surrogate is taken as
    /// its code point.
    public func select(units: [UInt16]) -> [String] {
        var codePoints: [UInt32] = [], i = 0
        while i < units.count {
            let unit = UInt32(units[i])
            i += 1
            if (0xD800...0xDBFF).contains(unit), i < units.count, (0xDC00...0xDFFF).contains(units[i]) {
                codePoints.append(0x10000 + ((unit - 0xD800) << 10) + UInt32(units[i]) - 0xDC00)
                i += 1
            } else {
                codePoints.append(unit)
            }
        }
        return select(codePoints: codePoints)
    }

    /// The converters that can convert all of the text.
    public func select(_ text: String) -> [String] { select(codePoints: text.unicodeScalars.lazy.map(\.value)) }

    /// ucnvsel_selectForUTF8: the converters that can convert all of the UTF-8 text. Bytes that are not well-formed
    /// UTF-8 are left out, as in ICU4C (its trie gives them a value with all converters).
    public func select(utf8 bytes: [UInt8]) -> [String] {
        var codePoints: [UInt32] = []
        var decoder = UTF8()
        var iterator = bytes.makeIterator()
        loop: while true {
            switch decoder.decode(&iterator) {
            case .scalarValue(let scalar): codePoints.append(scalar.value)
            case .emptyInput: break loop
            case .error: continue
            }
        }
        return select(codePoints: codePoints)
    }
}

extension ConverterSelector {
    /// ucnvsel_open: a selector for the converters of these names (all available converters, if nil), with their
    /// round-trip sets or their sets with fallbacks. Excluded code points are taken to be in every set. Strings in a
    /// set are not used, as in ICU4C. Nil if a name does not open.
    @_alwaysEmitIntoClient
    public init?(names: [String]? = nil, excluding excluded: [ClosedRange<UInt32>] = [], kind: UnicodeSetKind = .roundtrip) {
        self.init(names: names, excluding: excluded, kind: kind, converterNames: ConverterNames.table, tables: ConverterTables.table)
    }
}

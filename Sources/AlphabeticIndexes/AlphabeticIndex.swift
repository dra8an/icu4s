// The alphabetic index (decision 136): the labels of an index of names in a locale ("A", "B", ... for English; the
// stroke counts for Chinese of Taiwan) and the bucket of a name, as ICU4C's AlphabeticIndex. The buckets of each locale
// are ICU4C's (the kind alphaindex: exported with ICU4C's own steps); the bucket of a name is ICU4C's binary search over
// their lower boundaries with the collator of the locale at primary strength (the module Collation). The public API is a
// draft for the user's review (Docs: "New components 2026-11-21").

import Core
import Collation

extension AlphabeticIndexData: @unchecked @retroactive Sendable {}

/// The index of names of a locale (ICU4C's AlphabeticIndex with its defaults: the labels of the locale, "…" for
/// underflow, inflow and overflow, at most 99 labels). One class reference: no copy code (the rule of CLAUDE.md).
public struct AlphabeticIndex: Sendable {
    public enum LabelType: Int, Sendable, Hashable {
        case normal = 0, underflow, inflow, overflow
    }

    final class State: Sendable {
        let labels: [String]
        let labelTypes: [LabelType]
        /// All the buckets (also the invisible ones): the sort keys of their lower boundaries at primary strength (ICU4C's),
        /// with the index of their visible bucket.
        let boundaries: [[UInt8]]
        let displayIndexes: [Int]
        let collator: Collator

        init(labels: [String], labelTypes: [LabelType], boundaries: [[UInt8]], displayIndexes: [Int], collator: Collator) {
            (self.labels, self.labelTypes, self.boundaries, self.displayIndexes, self.collator) = (labels, labelTypes, boundaries, displayIndexes, collator)
        }
    }

    let state: State

    /// The labels of the visible buckets, in order.
    public var labels: [String] { state.labels }
    public var labelTypes: [LabelType] { state.labelTypes }

    /// The index of the visible bucket of a name (ICU4C's getBucketIndex: a binary search over the lower boundaries at
    /// primary strength, here by sort keys, which order as the comparison does).
    public func bucketIndex(of name: String) -> Int {
        let key = state.collator.sortKey(name).dropLast()   // without the final 00, as the keys of the data
        var start = 0, limit = state.boundaries.count
        while start + 1 < limit {
            let i = (start + limit) / 2
            if key.lexicographicallyPrecedes(state.boundaries[i]) { limit = i } else { start = i }
        }
        return state.displayIndexes[start]
    }

    /// The label of the bucket of a name.
    public func label(of name: String) -> String { state.labels[bucketIndex(of: name)] }
}

extension AlphabeticIndexData {
    /// The index of a locale that the code names.
    public func index(in locale: LocaleIdentifier) -> AlphabeticIndex { index(String(cString: locale.identifier)) }

    /// The index of a locale that is known only at run time.
    public func index(inLocaleIdentifier identifier: String) -> AlphabeticIndex { index(identifier) }

    func index(_ locale: String) -> AlphabeticIndex {
        let table = TableReader(table: self.buckets, locales: self.locales, kind: 35, name: "alphaindex")
        // The buckets follow the fallback of collation data: the identifier without its extensions, then each truncation.
        var candidate = LocaleKeywords(LocaleStart(table: table, kind: "alphaindex", identifier: locale).requested).base
        var bytes: UnsafeRawBufferPointer?
        while bytes == nil {
            if let index = table.locales.locale(candidate.utf8), let reference = table.reference(locale: index, key: 0) {
                bytes = table.largeValue(reference)
            } else if candidate == "und" {
                preconditionFailure("the data has no alphabetic index for root")
            } else {
                candidate = candidate.lastIndex(of: "-").map { String(candidate[..<$0]) } ?? "und"
            }
        }
        var labels: [String] = [], types: [AlphabeticIndex.LabelType] = [], boundaries: [[UInt8]] = [], displayIndexes: [Int] = []
        for line in String(decoding: bytes!, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false) {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let head = line[..<tab], text = String(line[line.index(after: tab)...])
            let number = Int(head.dropFirst()) ?? 0
            if head.first == "L" {
                labels.append(text)
                types.append(AlphabeticIndex.LabelType(rawValue: number) ?? .normal)
            } else {
                var key: [UInt8] = []
                var hex = text.utf8.makeIterator()
                while let high = hex.next(), let low = hex.next() {
                    func value(_ c: UInt8) -> UInt8 { c <= 0x39 ? c - 0x30 : c - 0x37 }
                    key.append(value(high) << 4 | value(low))
                }
                boundaries.append(key)
                displayIndexes.append(number)
            }
        }
        let collator = CollationTables(collation: self.collation, normalization: self.normalization, locales: self.locales)
            .collator(Collator.Options(strength: .primary), inLocaleIdentifier: locale)
        return AlphabeticIndex(state: AlphabeticIndex.State(labels: labels, labelTypes: types, boundaries: boundaries, displayIndexes: displayIndexes, collator: collator))
    }
}

// One form of each initializer (decision 112).

extension AlphabeticIndex {
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = AlphabeticIndexData.tables.index(in: locale) }

    @_alwaysEmitIntoClient
    public init(locale: String) { self = AlphabeticIndexData.tables.index(inLocaleIdentifier: locale) }
}

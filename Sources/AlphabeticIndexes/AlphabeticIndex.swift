// The alphabetic index (decision 136): the labels of an index of names in a locale ("A", "B", ... for English; the
// stroke counts for Chinese of Taiwan) and the bucket of a name, as ICU4C's AlphabeticIndex. The buckets of each locale
// are ICU4C's (the kind alphaindex: exported with ICU4C's own steps); the bucket of a name is ICU4C's binary search over
// their lower boundaries with the collator of the locale at primary strength (the module Collation). The API was a draft
// of the unattended run, reviewed with the user on 2026-11-23: the labels of English added (the kind alphaindex/english)
// and the sections of a list of items (decision 155).

import Core
import Collation

extension AlphabeticIndexData: @unchecked @retroactive Sendable {}
extension AlphabeticIndexEnglishData: @unchecked @retroactive Sendable {}

/// The index of names of a locale (ICU4C's AlphabeticIndex with its defaults: the labels of the locale, "…" for
/// underflow, inflow and overflow, at most 99 labels). One class reference, so that an app has no copy code for it.
public struct AlphabeticIndex: Sendable {
    /// What a bucket holds (ICU4C's UAlphabeticIndexLabelType).
    public enum LabelType: Int, Sendable, Hashable {
        /// The names that start with the bucket's letter: "A".
        case normal = 0
        /// The names that sort before the first letter ("…").
        case underflow
        /// The names between the letters of two scripts ("…").
        case inflow
        /// The names that sort after the last letter ("…").
        case overflow
    }

    @usableFromInline
    final class State: Sendable {
        @usableFromInline let labels: [String]
        let labelTypes: [LabelType]
        /// All the buckets (also the invisible ones): the sort keys of their lower boundaries at primary strength (ICU4C's),
        /// with the index of their visible bucket.
        let boundaries: [[UInt8]]
        let displayIndexes: [Int]
        /// At primary strength: the bucket of a name.
        let collator: Collator
        /// With the locale's own options: the order of the items in a section (as ICU4C sorts its records).
        @usableFromInline let sorting: Collator

        init(labels: [String], labelTypes: [LabelType], boundaries: [[UInt8]], displayIndexes: [Int], collator: Collator, sorting: Collator) {
            (self.labels, self.labelTypes, self.boundaries, self.displayIndexes, self.collator, self.sorting) = (labels, labelTypes, boundaries, displayIndexes, collator, sorting)
        }
    }

    @usableFromInline let state: State

    /// The labels of the visible buckets, in order.
    public var labels: [String] { state.labels }
    /// What each visible bucket holds, in the order of `labels`.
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

    // Decision 155.
    /// The items in sections, one for each label (also the empty ones, so that an index bar can show every label): the
    /// items of a section sorted by their names with the collator of the locale, items of equal names in their order
    /// (ICU4C's AlphabeticIndex with records: addRecord, then its buckets with their records). Emitted into
    /// the app that calls it, so that an app that only finds buckets does not keep its generic code.
    @_alwaysEmitIntoClient
    public func sections<Item>(of items: some Sequence<Item>, name: (Item) -> String) -> [(label: String, items: [Item])] {
        var keyed: [(key: [UInt8], position: Int, bucket: Int, item: Item)] = []
        for (position, item) in items.enumerated() {
            let text = name(item)
            keyed.append((state.sorting.sortKey(text), position, bucketIndex(of: text), item))
        }
        keyed.sort { $0.key.lexicographicallyPrecedes($1.key) || ($0.key == $1.key && $0.position < $1.position) }
        var sections = state.labels.map { (label: $0, items: [Item]()) }
        for entry in keyed { sections[entry.bucket].items.append(entry.item) }
        return sections
    }
}

extension AlphabeticIndexData {
    /// The index of a locale that the code names.
    @usableFromInline
    package func index(in locale: LocaleIdentifier) -> AlphabeticIndex { index(String(cString: locale.identifier)) }

    /// The index of a locale that is known only at run time.
    @usableFromInline
    package func index(inLocaleIdentifier identifier: String) -> AlphabeticIndex { index(identifier) }

    func index(_ locale: String) -> AlphabeticIndex {
        makeIndex(locale, buckets: buckets, collation: collation, normalization: normalization, locales: locales, kind: 35, name: "alphaindex")
    }
}

extension AlphabeticIndexEnglishData {
    /// The index of a locale that the code names, with the labels of English added.
    @usableFromInline
    package func index(in locale: LocaleIdentifier) -> AlphabeticIndex { index(String(cString: locale.identifier)) }

    /// The index of a locale that is known only at run time, with the labels of English added.
    @usableFromInline
    package func index(inLocaleIdentifier identifier: String) -> AlphabeticIndex { index(identifier) }

    func index(_ locale: String) -> AlphabeticIndex {
        makeIndex(locale, buckets: buckets, collation: collation, normalization: normalization, locales: locales, kind: 53, name: "alphaindex/english")
    }
}

/// The index of a locale from the buckets of a kind (alphaindex, or alphaindex/english with the labels of English).
func makeIndex(_ locale: String, buckets: UnsafePointer<UInt8>, collation: UnsafePointer<UInt8>, normalization: UnsafePointer<UInt8>,
           locales: UnsafePointer<UInt8>, kind: Int, name: String) -> AlphabeticIndex {
    let table = TableReader(table: buckets, locales: locales, kind: kind, name: name)
    // The buckets follow the fallback of collation data: the identifier without its extensions, then each truncation.
    var candidate = LocaleKeywords(LocaleStart(table: table, kind: name, identifier: locale).requested).base
    var bytes: UnsafeRawBufferPointer?
    while bytes == nil {
        if let index = table.locales.locale(candidate.utf8), let reference = table.reference(locale: index, key: 0) {
            bytes = table.largeValue(reference)
        } else if candidate == "und" {
            preconditionFailure("the data has no \(name) for root")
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
    let tables = CollationTables(collation: collation, normalization: normalization, locales: locales)
    let collator = tables.collator(Collator.Options(strength: .primary), inLocaleIdentifier: locale)
    let sorting = tables.collator(Collator.Options(), inLocaleIdentifier: locale)
    return AlphabeticIndex(state: AlphabeticIndex.State(labels: labels, labelTypes: types, boundaries: boundaries, displayIndexes: displayIndexes,
                                                        collator: collator, sorting: sorting))
}

// One form of each initializer (decision 112).

extension AlphabeticIndex {
    /// The index of a locale that the code names (`.de`): the data tool gives the app that locale's data.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = AlphabeticIndexData.tables.index(in: locale) }

    /// The index of a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self = AlphabeticIndexData.tables.index(inLocaleIdentifier: locale) }

    // Decision 155.
    /// The index of a locale with the labels of English added (ICU4C's addLabels(Locale::getEnglish())): for a locale
    /// of another script, names in Latin letters get the buckets A to Z, not one "…" bucket. Its own data (the kind
    /// alphaindex/english), which only an app that calls this ships.
    @_alwaysEmitIntoClient
    public init(addingEnglishLabelsTo locale: LocaleIdentifier) { self = AlphabeticIndexEnglishData.tables.index(in: locale) }

    /// The index of a locale that is known only at run time (an identifier such as "de-AT"), with the labels of English added; see `init(addingEnglishLabelsTo:)`.
    @_alwaysEmitIntoClient
    public init(addingEnglishLabelsTo locale: String) { self = AlphabeticIndexEnglishData.tables.index(inLocaleIdentifier: locale) }
}

// The bidi skeleton of spoof checking (UTS #39 section 4; ICU4C's uspoof_getBidiSkeleton, uspoof_areBidiConfusable;
// decision 154): identifiers that look the same only once they are shown in a paragraph of a direction, as "A1<שׂ"
// and "Αשֺ>1" from left to right. The identifier is put in visual order by the module Bidi as ICU4C's
// ubidi_writeReordered does with UBIDI_KEEP_BASE_COMBINING | UBIDI_DO_MIRRORING, then its skeleton is taken.
//
// A module of its own, so that an app that checks identifiers without bidi skeletons does not link Bidi. Its data: the
// kind bidi, and the general category (properties/gc), with which ICU4C decides which characters are combining.

import Core
import Bidi
import Spoof
internal import Synchronization

extension SpoofBidiData: @unchecked @retroactive Sendable {}

extension SpoofChecker {
    /// The direction of the paragraph in which identifiers are shown, for their bidi skeletons.
    public enum ParagraphDirection: Sendable, Hashable {
        /// A left-to-right paragraph.
        case leftToRight
        /// A right-to-left paragraph.
        case rightToLeft
    }

    /// The bidi skeleton of an identifier (uspoof_getBidiSkeleton): the skeleton of its text in visual order, in a
    /// paragraph of the direction.
    @_alwaysEmitIntoClient
    public func bidiSkeleton(_ id: String, direction: ParagraphDirection) -> String {
        SpoofBidiData.tables.bidiSkeleton(id, direction: direction, checker: self)
    }

    /// uspoof_areBidiConfusable: as `areConfusable(_:_:)`, with the bidi skeletons in a paragraph of the direction.
    @_alwaysEmitIntoClient
    public func areBidiConfusable(_ id1: String, _ id2: String, direction: ParagraphDirection) -> Checks {
        SpoofBidiData.tables.areBidiConfusable(id1, id2, direction: direction, checker: self)
    }
}

/// The resolver and the general categories of the data, made once: both were made for each skeleton, each with a search
/// of the root locale in the list of locales (S2, 2026-11-29: 6% of a bidi skeleton). Kept for the last data used, found
/// by the address of its bidi table (the library's data stays where it is for the life of the program).
final class PreparedBidiSkeleton: Sendable {
    let data: Int
    let resolver: BidiResolver
    let categories: CompactTrie

    init(data: Int, resolver: BidiResolver, categories: CompactTrie) {
        (self.data, self.resolver, self.categories) = (data, resolver, categories)
    }

    static let last = Mutex<PreparedBidiSkeleton?>(nil)
}

extension SpoofBidiData {
    /// The prepared resolver and categories of this data.
    var prepared: PreparedBidiSkeleton {
        let key = Int(bitPattern: UnsafeRawPointer(bidi))
        return PreparedBidiSkeleton.last.withLock { last in
            if let last, last.data == key { return last }
            let made = PreparedBidiSkeleton(data: key, resolver: BidiResolver(properties: BidiProperties(table: bidi, locales: locales)),
                                            categories: generalCategories)
            last = made
            return made
        }
    }

    /// The bidi skeleton of an identifier, with a checker's confusable data (uspoof_getBidiSkeleton).
    public func bidiSkeleton(_ id: String, direction: SpoofChecker.ParagraphDirection, checker: SpoofChecker) -> String {
        let prepared = self.prepared
        let text = prepared.resolver.resolve(id, direction: direction == .leftToRight ? .leftToRight : .rightToLeft)
        let categories = prepared.categories
        // ICU4C's IS_COMBINING: Mn, Me, Mc (U_NON_SPACING_MARK 6, U_ENCLOSING_MARK 7, U_COMBINING_SPACING_MARK 8).
        // As ICU4C: the whole identifier as one line, also when it has paragraph separators.
        let visual = text.reordered(0..<text.count, mirroring: true, isCombining: { (6...8).contains(categories.value($0)) },
                                    acrossParagraphs: true)
        return checker.skeleton(visual)
    }

    /// Whether two identifiers look alike in a paragraph of the direction (uspoof_areBidiConfusable): the confusable
    /// checks that they fail.
    public func areBidiConfusable(_ id1: String, _ id2: String, direction: SpoofChecker.ParagraphDirection, checker: SpoofChecker) -> SpoofChecker.Checks {
        let same = bidiSkeleton(id1, direction: direction, checker: checker).unicodeScalars
            .elementsEqual(bidiSkeleton(id2, direction: direction, checker: checker).unicodeScalars)
        return checker.confusability(id1, id2, sameSkeletons: same)
    }

    /// The general category of each code point (the kind properties/gc, ICU4C's numbers).
    var generalCategories: CompactTrie {
        let reader = TableReader(table: generalCategory, locales: locales, kind: 181, name: "properties/gc")
        guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: 0) else { preconditionFailure("no general category data") }
        // A trie: the data build never stores gc as a list of ranges (TRIE_ONLY in DataBuild/kind_properties.py), which
        // only UnicodeProperties' CodePointMap reads (code review, 2026-11-29); a list would start with FFFFFFFF.
        let bytes = reader.largeValue(reference)
        precondition(bytes.count >= 4 && bytes.loadUnaligned(as: UInt32.self) != 0xFFFF_FFFF, "properties/gc is a list of ranges, not a trie")
        return CompactTrie(bytes)
    }
}

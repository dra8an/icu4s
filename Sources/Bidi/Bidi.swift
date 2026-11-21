// The public face of the bidirectional algorithm (decision 131): the levels of a text, its paragraphs, and the visual
// order of a line. As ICU4C's ubidi in its default mode (ubidi_setPara, ubidi_setLine, ubidi_getVisualMap,
// ubidi_writeReordered with UBIDI_DO_MIRRORING) and ICU4X's unicode_bidi (BidiInfo). Positions are offsets of Unicode
// scalars in the text. The public API is a draft for the user's review (Docs: "New components 2026-11-21").

import Core

extension BidiData: @unchecked @retroactive Sendable {}

/// The properties of code points that the algorithm reads (the kind bidi, DataBuild/kind_bidi.py).
package struct BidiProperties: @unchecked Sendable {
    let trie: CompactTrie

    package init(_ bytes: UnsafeRawBufferPointer) { trie = CompactTrie(bytes) }

    @inline(__always)
    package func bidiClass(_ c: UInt32) -> BidiClass { BidiClass(rawValue: UInt8(trie.value(c) & 0x1F)) ?? .L }

    /// 0 none, 1 opening, 2 closing.
    @inline(__always)
    package func bracketType(_ c: UInt32) -> UInt8 { UInt8((trie.value(c) >> 5) & 3) }

    /// Bidi_Mirroring_Glyph, else the code point itself.
    @inline(__always)
    package func mirror(_ c: UInt32) -> UInt32 {
        let delta = Int32(bitPattern: trie.value(c)) >> 8
        return UInt32(Int32(bitPattern: c) &+ delta)
    }

    package func isMirrored(_ c: UInt32) -> Bool { trie.value(c) & 0x80 != 0 }
}

/// The direction of the paragraphs of a text.
public enum BidiDirection: Sendable, Hashable {
    case leftToRight, rightToLeft
    /// From the first strong letter of each paragraph (rules P2, P3); left to right when there is none.
    case auto
}

/// A paragraph: its range of Unicode scalars (with its separator) and its level (0 left to right, 1 right to left).
public struct BidiParagraph: Sendable, Hashable {
    public let range: Range<Int>
    public let level: UInt8
    public var isRightToLeft: Bool { level & 1 == 1 }
}

/// A run of a line in visual order: a range of Unicode scalars with one level; odd levels are shown right to left.
public struct BidiRun: Sendable, Hashable {
    public let range: Range<Int>
    public let level: UInt8
    public var isRightToLeft: Bool { level & 1 == 1 }
}

/// Resolves the levels of texts. ICU4C's ubidi, ICU4X's BidiInfo.
public struct BidiResolver: Sendable {
    let properties: BidiProperties

    package init(properties: BidiProperties) { self.properties = properties }

    /// The levels of a text and its paragraphs (rules P1 to I2).
    public func resolve(_ text: String, direction: BidiDirection = .auto) -> BidiText {
        let scalars = Array(text.unicodeScalars)
        var classes: [BidiClass] = []
        var types: [UInt8] = []
        var keys: [UInt32] = []
        classes.reserveCapacity(scalars.count)
        for scalar in scalars {
            let c = scalar.value
            classes.append(properties.bidiClass(c))
            let type = properties.bracketType(c)
            types.append(type)
            // The key of a pair: the closing bracket, with U+2329, U+232A as U+3008, U+3009 (their canonical equivalents).
            var key = type == 1 ? properties.mirror(c) : c
            if key == 0x2329 { key = 0x3008 } else if key == 0x232A { key = 0x3009 }
            keys.append(key)
        }
        let level: UInt8? = direction == .leftToRight ? 0 : direction == .rightToLeft ? 1 : nil
        let resolved = resolveBidi(classes, brackets: BidiBrackets(types: types, keys: keys), paragraphLevel: level)
        return BidiText(scalars: scalars, classes: classes, levels: resolved.levels,
                        paragraphs: resolved.paragraphs.map { BidiParagraph(range: $0.start..<$0.end, level: $0.level) },
                        properties: properties)
    }
}

/// A text with its resolved levels. Made once, then only read.
public final class BidiText: Sendable {
    let scalars: [Unicode.Scalar]
    let classes: [BidiClass]
    let properties: BidiProperties
    /// The level of each Unicode scalar of the text (before the line rules L1, L2).
    public let levels: [UInt8]
    public let paragraphs: [BidiParagraph]

    init(scalars: [Unicode.Scalar], classes: [BidiClass], levels: [UInt8], paragraphs: [BidiParagraph], properties: BidiProperties) {
        (self.scalars, self.classes, self.levels, self.paragraphs, self.properties) = (scalars, classes, levels, paragraphs, properties)
    }

    /// The levels of a line after rule L1 (trailing whitespace and separators at the paragraph level). A line that
    /// crosses paragraphs is taken paragraph by paragraph.
    public func lineLevels(_ line: Range<Int>) -> [UInt8] {
        var result: [UInt8] = []
        for paragraph in paragraphs where paragraph.range.overlaps(line) {
            let part = max(line.lowerBound, paragraph.range.lowerBound)..<min(line.upperBound, paragraph.range.upperBound)
            result += Bidi.lineLevels(levels[part], classes[part], paragraphLevel: paragraph.level)
        }
        return result
    }

    /// The offsets of the Unicode scalars of a line in visual order, from left to right (rule L2). Each paragraph of the
    /// line is ordered by itself; paragraphs keep their order.
    public func visualOrder(_ line: Range<Int>) -> [Int] {
        var result: [Int] = []
        for paragraph in paragraphs where paragraph.range.overlaps(line) {
            let part = max(line.lowerBound, paragraph.range.lowerBound)..<min(line.upperBound, paragraph.range.upperBound)
            let levels = Bidi.lineLevels(self.levels[part], classes[part], paragraphLevel: paragraph.level)
            result += Bidi.visualOrder(levels).map { $0 + part.lowerBound }
        }
        return result
    }

    /// The runs of a line in visual order, from left to right.
    public func runs(_ line: Range<Int>) -> [BidiRun] {
        let order = visualOrder(line)
        let levels = lineLevels(line)
        var runs: [BidiRun] = []
        var k = 0
        while k < order.count {
            let level = levels[order[k] - line.lowerBound]
            var j = k + 1
            // A run: consecutive offsets in the same direction, with the same level.
            let step = level & 1 == 1 ? -1 : 1
            while j < order.count && order[j] == order[j - 1] + step && levels[order[j] - line.lowerBound] == level { j += 1 }
            let low = min(order[k], order[j - 1]), high = max(order[k], order[j - 1])
            runs.append(BidiRun(range: low..<(high + 1), level: level))
            k = j
        }
        return runs
    }

    /// The text of a line in visual order; with mirroring, the characters at odd levels that have a mirror image are
    /// replaced by it (rule L4; ICU4C's UBIDI_DO_MIRRORING).
    public func reordered(_ line: Range<Int>, mirroring: Bool = true) -> String {
        let levels = lineLevels(line)
        var out = String.UnicodeScalarView()
        for i in visualOrder(line) {
            var scalar = scalars[i]
            if mirroring && levels[i - line.lowerBound] & 1 == 1, let mirrored = Unicode.Scalar(properties.mirror(scalar.value)) {
                scalar = mirrored
            }
            out.append(scalar)
        }
        return String(out)
    }

    /// The number of Unicode scalars of the text.
    public var count: Int { scalars.count }
}

extension BidiData {
    package var properties: BidiProperties {
        let table = TableReader(table: self.table, locales: self.locales, kind: 32, name: "bidi")
        guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: 0) else { preconditionFailure("no bidi data") }
        return BidiProperties(table.largeValue(reference))
    }

    public func resolver() -> BidiResolver { BidiResolver(properties: properties) }
}

// One form of each initializer (decision 112). The data does not depend on the locale.

extension BidiResolver {
    @_alwaysEmitIntoClient
    public init() { self = BidiData.table.resolver() }
}

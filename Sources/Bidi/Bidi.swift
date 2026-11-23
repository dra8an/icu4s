// The public face of the bidirectional algorithm (decision 131): the levels of a text, its paragraphs, and the visual
// order of a line. As ICU4C's ubidi in its default mode (ubidi_setPara, ubidi_setLine, ubidi_getVisualMap,
// ubidi_writeReordered with UBIDI_DO_MIRRORING) and ICU4X's unicode_bidi (BidiInfo). Positions are indices of the text
// (String.Index, decision 150). The API was a draft of the unattended run (Docs: "New components 2026-11-21"), reviewed
// with the user on 2026-11-23.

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

/// A paragraph: its range in the text (with its separator) and its level (0 left to right, 1 right to left).
public struct BidiParagraph: Sendable, Hashable {
    public let range: Range<String.Index>
    public let level: UInt8
    public var isRightToLeft: Bool { level & 1 == 1 }
}

/// A run of a line in visual order: a range of the text with one level; odd levels are shown right to left.
public struct BidiRun: Sendable, Hashable {
    public let range: Range<String.Index>
    public let level: UInt8
    public var isRightToLeft: Bool { level & 1 == 1 }
}

/// Resolves the levels of texts. ICU4C's ubidi, ICU4X's BidiInfo.
public struct BidiResolver: Sendable {
    let properties: BidiProperties

    package init(properties: BidiProperties) { self.properties = properties }

    /// The levels of a text and its paragraphs (rules P1 to I2).
    public func resolve(_ text: String, direction: BidiDirection = .auto) -> BidiText {
        var starts: [String.Index] = []
        var classes: [BidiClass] = []
        var types: [UInt8] = []
        var keys: [UInt32] = []
        let scalars = text.unicodeScalars
        var i = scalars.startIndex
        while i < scalars.endIndex {
            starts.append(i)
            let c = scalars[i].value
            classes.append(properties.bidiClass(c))
            let type = properties.bracketType(c)
            types.append(type)
            // The key of a pair: the closing bracket, with U+2329, U+232A as U+3008, U+3009 (their canonical equivalents).
            var key = type == 1 ? properties.mirror(c) : c
            if key == 0x2329 { key = 0x3008 } else if key == 0x232A { key = 0x3009 }
            keys.append(key)
            scalars.formIndex(after: &i)
        }
        starts.append(scalars.endIndex)
        let level: UInt8? = direction == .leftToRight ? 0 : direction == .rightToLeft ? 1 : nil
        let resolved = resolveBidi(classes, brackets: BidiBrackets(types: types, keys: keys), paragraphLevel: level)
        return BidiText(text: text, starts: starts, classes: classes, levels: resolved.levels,
                        paragraphs: resolved.paragraphs.map { ($0.start..<$0.end, $0.level) }, properties: properties)
    }
}

/// A text with its resolved levels. Made once, then only read.
///
/// Positions are indices of the text (`String.Index`), as ICU4X's BidiInfo has byte offsets and ICU4C's ubidi UTF-16
/// offsets: the ranges of runs and paragraphs slice the text directly, and `text.utf16` turns them into UTF-16
/// offsets. An index inside a Unicode scalar counts as that scalar's start.
public final class BidiText: Sendable {
    /// The text that was resolved.
    public let text: String
    public let paragraphs: [BidiParagraph]
    /// The start of each Unicode scalar, and the end of the text.
    let starts: [String.Index]
    let classes: [BidiClass]
    let properties: BidiProperties
    /// The level of each Unicode scalar (before the line rules L1, L2).
    package let levels: [UInt8]
    /// The paragraphs as offsets of Unicode scalars.
    package let paragraphOffsets: [(range: Range<Int>, level: UInt8)]

    init(text: String, starts: [String.Index], classes: [BidiClass], levels: [UInt8], paragraphs: [(Range<Int>, UInt8)],
         properties: BidiProperties) {
        (self.text, self.starts, self.classes, self.levels, self.properties) = (text, starts, classes, levels, properties)
        paragraphOffsets = paragraphs.map { (range: $0.0, level: $0.1) }
        self.paragraphs = paragraphs.map { BidiParagraph(range: starts[$0.0.lowerBound]..<starts[$0.0.upperBound], level: $0.1) }
    }

    /// The level of the Unicode scalar at an index, before the line rules (as ICU4C's ubidi_getLevelAt on a paragraph).
    public func level(at index: String.Index) -> UInt8 { levels[offset(index)] }

    /// The indices of the Unicode scalars of a line in visual order, from left to right (rule L2). Each paragraph of
    /// the line is ordered by itself; paragraphs keep their order.
    public func visualOrder(_ line: Range<String.Index>) -> [String.Index] { visualOrder(offsets(line)).map { starts[$0] } }

    /// The runs of a line in visual order, from left to right, with their levels after rule L1.
    public func runs(_ line: Range<String.Index>) -> [BidiRun] {
        let line = offsets(line)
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
            runs.append(BidiRun(range: starts[low]..<starts[high + 1], level: level))
            k = j
        }
        return runs
    }

    /// The text of a line in visual order; with mirroring, the characters at odd levels that have a mirror image are
    /// replaced by it (rule L4; ICU4C's UBIDI_DO_MIRRORING).
    public func reordered(_ line: Range<String.Index>, mirroring: Bool = true) -> String {
        let line = offsets(line)
        let levels = lineLevels(line)
        var out = String.UnicodeScalarView()
        for i in visualOrder(line) {
            var scalar = text.unicodeScalars[starts[i]]
            if mirroring && levels[i - line.lowerBound] & 1 == 1, let mirrored = Unicode.Scalar(properties.mirror(scalar.value)) {
                scalar = mirrored
            }
            out.append(scalar)
        }
        return String(out)
    }

    // The same on offsets of Unicode scalars: the conformance tests and the comparison with ICU4C.

    /// The number of Unicode scalars of the text.
    package var count: Int { starts.count - 1 }

    /// The offset of the Unicode scalar that contains an index (the number of scalars for the end of the text).
    package func offset(_ index: String.Index) -> Int {
        // The last start at or before the index.
        var low = 0, high = starts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= index { low = middle } else { high = middle - 1 }
        }
        return low
    }

    package func offsets(_ range: Range<String.Index>) -> Range<Int> { offset(range.lowerBound)..<offset(range.upperBound) }

    /// The levels of a line after rule L1 (trailing whitespace and separators at the paragraph level). A line that
    /// crosses paragraphs is taken paragraph by paragraph.
    package func lineLevels(_ line: Range<Int>) -> [UInt8] {
        var result: [UInt8] = []
        for paragraph in paragraphOffsets where paragraph.range.overlaps(line) {
            let part = max(line.lowerBound, paragraph.range.lowerBound)..<min(line.upperBound, paragraph.range.upperBound)
            result += Bidi.lineLevels(levels[part], classes[part], paragraphLevel: paragraph.level)
        }
        return result
    }

    /// The offsets of the Unicode scalars of a line in visual order.
    package func visualOrder(_ line: Range<Int>) -> [Int] {
        var result: [Int] = []
        for paragraph in paragraphOffsets where paragraph.range.overlaps(line) {
            let part = max(line.lowerBound, paragraph.range.lowerBound)..<min(line.upperBound, paragraph.range.upperBound)
            let levels = Bidi.lineLevels(self.levels[part], classes[part], paragraphLevel: paragraph.level)
            result += Bidi.visualOrder(levels).map { $0 + part.lowerBound }
        }
        return result
    }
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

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
    /// The class, the paired-bracket type and Bidi_Mirroring_Glyph of a code point, from one lookup.
    func classBracketTypeAndMirror(_ c: UInt32) -> (BidiClass, UInt8, UInt32) {
        let value = trie.value(c)
        return (BidiClass(rawValue: UInt8(value & 0x1F)) ?? .L, UInt8((value >> 5) & 3), UInt32(Int32(bitPattern: c) &+ (Int32(bitPattern: value) >> 8)))
    }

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
    /// Every paragraph left to right (level 0).
    case leftToRight
    /// Every paragraph right to left (level 1).
    case rightToLeft
    /// From the first strong letter of each paragraph (rules P2, P3); left to right when there is none.
    case auto
}

/// A paragraph: its range in the text (with its separator) and its level (0 left to right, 1 right to left).
public struct BidiParagraph: Sendable, Hashable {
    /// The paragraph in the text, with its separator.
    public let range: Range<String.Index>
    /// The paragraph's level: 0 left to right, 1 right to left.
    public let level: UInt8
    /// Whether the paragraph is right to left (an odd level).
    public var isRightToLeft: Bool { level & 1 == 1 }
}

/// A run of a line in visual order: a range of the text with one level; odd levels are shown right to left.
public struct BidiRun: Sendable, Hashable {
    /// The run in the text.
    public let range: Range<String.Index>
    /// The run's embedding level: even levels are shown left to right, odd ones right to left.
    public let level: UInt8
    /// Whether the run is shown right to left (an odd level).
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
        // At most one scalar for each byte of UTF-8: the arrays do not grow on the way (S2).
        let bound = text.utf8.count
        starts.reserveCapacity(bound + 1)
        classes.reserveCapacity(bound)
        types.reserveCapacity(bound)
        keys.reserveCapacity(bound)
        let scalars = text.unicodeScalars
        var i = scalars.startIndex
        var crlf: [Int] = [], previous: UInt32 = 0
        while i < scalars.endIndex {
            starts.append(i)
            let c = scalars[i].value
            if c == 0x0A && previous == 0x0D { crlf.append(starts.count - 2) }
            previous = c
            // The class, the paired-bracket type and the mirror from one lookup (S2, 2026-11-24: up to three of the
            // same value).
            let (bidiClass, type, mirrored) = properties.classBracketTypeAndMirror(c)
            classes.append(bidiClass)
            types.append(type)
            // The key of a pair: the closing bracket, with U+2329, U+232A as U+3008, U+3009 (their canonical equivalents).
            var key = type == 1 ? mirrored : c
            if key == 0x2329 { key = 0x3008 } else if key == 0x232A { key = 0x3009 }
            keys.append(key)
            scalars.formIndex(after: &i)
        }
        starts.append(scalars.endIndex)
        let level: UInt8? = direction == .leftToRight ? 0 : direction == .rightToLeft ? 1 : nil
        let resolved = resolveBidi(classes, brackets: BidiBrackets(types: types, keys: keys), paragraphLevel: level, carriageReturnsBeforeLineFeeds: crlf)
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
    /// The paragraphs of the text, in order.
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
        runOffsets(offsets(line)).map { BidiRun(range: starts[$0.range.lowerBound]..<starts[$0.range.upperBound], level: $0.level) }
    }

    /// The text of a line in visual order; with mirroring, the characters at odd levels that have a mirror image are
    /// replaced by it (rule L4; ICU4C's UBIDI_DO_MIRRORING).
    public func reordered(_ line: Range<String.Index>, mirroring: Bool = true) -> String {
        reordered(offsets(line), mirroring: mirroring)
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

    /// The runs of a line in visual order as offsets of Unicode scalars. Across paragraphs, the line is ordered as one
    /// (ICU4C's runs of a paragraph object of several paragraphs); else each paragraph by itself.
    package func runOffsets(_ line: Range<Int>, acrossParagraphs: Bool = false) -> [(range: Range<Int>, level: UInt8)] {
        var visual: [(range: Range<Int>, level: UInt8)] = []
        if acrossParagraphs {
            visualRuns(lineLevels(line)[...], offset: line.lowerBound, into: &visual)
        } else {
            for paragraph in paragraphOffsets where paragraph.range.overlaps(line) {
                let part = max(line.lowerBound, paragraph.range.lowerBound)..<min(line.upperBound, paragraph.range.upperBound)
                visualRuns(Bidi.lineLevels(levels[part], classes[part], paragraphLevel: paragraph.level)[...], offset: part.lowerBound, into: &visual)
            }
        }
        // A run: consecutive offsets in the same direction, with the same level (the runs of two paragraphs may join).
        var runs: [(range: Range<Int>, level: UInt8)] = []
        runs.reserveCapacity(visual.count)
        for run in visual {
            if let last = runs.last, last.level == run.level,
               run.level & 1 == 0 ? last.range.upperBound == run.range.lowerBound : run.range.upperBound == last.range.lowerBound {
                runs[runs.count - 1].range = min(last.range.lowerBound, run.range.lowerBound)..<max(last.range.upperBound, run.range.upperBound)
            } else {
                runs.append(run)
            }
        }
        return runs
    }

    // Decision 154.
    /// The text of a line in visual order, as ICU4C's ubidi_writeReordered: the runs at even levels as they are, the runs
    /// at odd levels reversed, with mirroring each character's mirror image (UBIDI_DO_MIRRORING). With `isCombining`
    /// (ICU4C's UBIDI_KEEP_BASE_COMBINING, which it decides with the general categories Mn, Mc and Me), a reversed run
    /// keeps the combining characters after their base character, and only the base is mirrored. `acrossParagraphs`
    /// orders a text of several paragraphs as one line, as ubidi_writeReordered on a paragraph object. For the bidi
    /// skeleton of spoof checking.
    package func reordered(_ line: Range<Int>, mirroring: Bool, isCombining: ((UInt32) -> Bool)? = nil,
                           acrossParagraphs: Bool = false) -> String {
        let scalars = text.unicodeScalars
        // The code points, then the String in one pass (S2: appending to a UnicodeScalarView one at a time is slow).
        var out: [UInt32] = []
        out.reserveCapacity(line.count)
        // As ICU4C: when all levels of the line have the same parity, its direction is plain LTR or RTL and the line is
        // one run (the visual order is the same), so a combining character at the start of a higher run keeps its base
        // in the run before it ("\u{2068}\u{308}..." right to left, found 2026-11-26 by the spoof monkey with other seeds).
        var runs = runOffsets(line, acrossParagraphs: acrossParagraphs)
        if runs.count > 1, isCombining != nil {
            let parity = runs[0].level & 1
            var same = true
            for run in runs where run.level & 1 != parity { same = false }
            if same { runs = [(line, parity)] }
        }
        for run in runs {
            if run.level & 1 == 0 {
                for i in run.range { out.append(scalars[starts[i]].value) }
                continue
            }
            var end = run.range.upperBound
            while end > run.range.lowerBound {
                // A base character and the combining characters after it (one character without isCombining).
                var start = end - 1
                if let isCombining {
                    while start > run.range.lowerBound && isCombining(scalars[starts[start]].value) { start -= 1 }
                }
                for i in start..<end {
                    var scalar = scalars[starts[i]]
                    if mirroring && i == start, let mirrored = Unicode.Scalar(properties.mirror(scalar.value)) { scalar = mirrored }
                    out.append(scalar.value)
                }
                end = start
            }
        }
        return string(fromScalars: out)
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

extension BidiProperties {
    /// The properties in the kind bidi of a data (also for other modules' data values, as spoof checking's).
    package init(table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>) {
        let reader = TableReader(table: table, locales: locales, kind: 32, name: "bidi")
        guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: 0) else { preconditionFailure("no bidi data") }
        self.init(reader.largeValue(reference))
    }
}

extension BidiData {
    package var properties: BidiProperties { BidiProperties(table: table, locales: locales) }

    /// A resolver over this data.
    @usableFromInline
    package func resolver() -> BidiResolver { BidiResolver(properties: properties) }
}

// One form of each initializer (decision 112). The data does not depend on the locale.

extension BidiResolver {
    /// A resolver. The bidi data is the same in every locale.
    @_alwaysEmitIntoClient
    public init() { self = BidiData.table.resolver() }
}

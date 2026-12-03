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
        // On the text's UTF-8, decoded once: the code points and the offsets where they start (S2, 2026-11-29: the
        // scalars were read by String.Index, checked at each step, and decoded again to reorder them). A string whose
        // UTF-8 is not contiguous (bridged): a copy of it.
        let scanned = text.utf8.withContiguousStorageIfAvailable { scan($0) } ?? Array(text.utf8).withUnsafeBufferPointer { scan($0) }
        let (utf8Offsets, values, classes, types, crlf) = scanned
        let level: UInt8? = direction == .leftToRight ? 0 : direction == .rightToLeft ? 1 : nil
        let resolved = resolveBidi(classes, brackets: BidiBrackets(types: types, values: values, properties: properties), paragraphLevel: level, carriageReturnsBeforeLineFeeds: crlf)
        return BidiText(text: text, utf8Offsets: utf8Offsets, values: values, classes: classes, levels: resolved.levels,
                        paragraphs: resolved.paragraphs.map { (range: $0.start..<$0.end, level: $0.level) }, properties: properties)
    }
}

extension BidiResolver {
    /// The code points of UTF-8 with their offsets (and the end's), their classes and paired-bracket types, and the
    /// places of CR before LF. The arrays are local here, so that their appends need no check of uniqueness.
    func scan(_ bytes: UnsafeBufferPointer<UInt8>)
        -> (utf8Offsets: [Int32], values: [UInt32], classes: [BidiClass], types: [UInt8], crlf: [Int]) {
        var utf8Offsets: [Int32] = [], values: [UInt32] = []
        var classes: [BidiClass] = []
        var types: [UInt8] = []
        var crlf: [Int] = []
        // At most one scalar for each byte of UTF-8: the arrays do not grow on the way (S2).
        utf8Offsets.reserveCapacity(bytes.count + 1)
        values.reserveCapacity(bytes.count)
        classes.reserveCapacity(bytes.count)
        types.reserveCapacity(bytes.count)
        var i = 0, previous: UInt32 = 0
        while i < bytes.count {
            let (c, length) = decodeValidUTF8(bytes, i)
            utf8Offsets.append(Int32(i))
            values.append(c)
            if c == 0x0A && previous == 0x0D { crlf.append(values.count - 2) }
            previous = c
            // The class and the paired-bracket type from one lookup (S2, 2026-11-24: two of the same value).
            let (bidiClass, type, _) = properties.classBracketTypeAndMirror(c)
            classes.append(bidiClass)
            types.append(type)
            i += length
        }
        utf8Offsets.append(Int32(bytes.count))
        return (utf8Offsets, values, classes, types, crlf)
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
    /// The paragraphs of the text, in order. Made when asked for (S2, 2026-11-29: they were made for every text,
    /// as most callers do not read them).
    public var paragraphs: [BidiParagraph] {
        paragraphOffsets.map { BidiParagraph(range: index($0.range.lowerBound)..<index($0.range.upperBound), level: $0.level) }
    }
    /// The UTF-8 offset of each Unicode scalar, and of the end of the text.
    let utf8Offsets: [Int32]
    /// The code point of each Unicode scalar.
    let values: [UInt32]
    let classes: [BidiClass]
    let properties: BidiProperties
    /// The level of each Unicode scalar (before the line rules L1, L2).
    package let levels: [UInt8]
    /// The paragraphs as offsets of Unicode scalars.
    package let paragraphOffsets: [(range: Range<Int>, level: UInt8)]

    init(text: String, utf8Offsets: [Int32], values: [UInt32], classes: [BidiClass], levels: [UInt8],
         paragraphs: [(range: Range<Int>, level: UInt8)], properties: BidiProperties) {
        (self.text, self.utf8Offsets, self.values, self.classes, self.levels, self.properties) = (text, utf8Offsets, values, classes, levels, properties)
        paragraphOffsets = paragraphs
    }

    /// The index of the Unicode scalar at an offset (the end of the text for `count`).
    func index(_ i: Int) -> String.Index { text.utf8.index(text.utf8.startIndex, offsetBy: Int(utf8Offsets[i])) }

    /// The level of the Unicode scalar at an index, before the line rules (as ICU4C's ubidi_getLevelAt on a paragraph).
    /// The end of the text, which is no scalar, gives 0, as ubidi_getLevelAt gives for an index outside the text.
    public func level(at index: String.Index) -> UInt8 {
        // The end gave a trap: `offset` is the count of scalars there (code review, 2026-11-29).
        let i = offset(index)
        return i < levels.count ? levels[i] : 0
    }

    /// The indices of the Unicode scalars of a line in visual order, from left to right (rule L2). Each paragraph of
    /// the line is ordered by itself; paragraphs keep their order.
    public func visualOrder(_ line: Range<String.Index>) -> [String.Index] { visualOrder(offsets(line)).map { index($0) } }

    /// The runs of a line in visual order, from left to right, with their levels after rule L1.
    public func runs(_ line: Range<String.Index>) -> [BidiRun] {
        runOffsets(offsets(line)).map { BidiRun(range: index($0.range.lowerBound)..<index($0.range.upperBound), level: $0.level) }
    }

    /// The text of a line in visual order; with mirroring, the characters at odd levels that have a mirror image are
    /// replaced by it (rule L4; ICU4C's UBIDI_DO_MIRRORING).
    public func reordered(_ line: Range<String.Index>, mirroring: Bool = true) -> String {
        reordered(offsets(line), mirroring: mirroring)
    }

    // The same on offsets of Unicode scalars: the conformance tests and the comparison with ICU4C.

    /// The number of Unicode scalars of the text.
    package var count: Int { values.count }

    /// The offset of the Unicode scalar that contains an index (the number of scalars for the end of the text).
    package func offset(_ index: String.Index) -> Int {
        // The last start at or before the index, by UTF-8 offsets (an index inside a scalar has the offset of a byte of
        // it, or of its start when it is in the middle of a UTF-16 pair).
        let at = text.utf8.distance(from: text.utf8.startIndex, to: index)
        var low = 0, high = utf8Offsets.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if Int(utf8Offsets[middle]) <= at { low = middle } else { high = middle - 1 }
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
        visual.reserveCapacity(8)   // a few runs: no regrowing on the way (S2, 2026-11-29)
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
        // As ICU4C: when all levels of the line have the same parity, its direction is plain LTR or RTL and the line is
        // one run (the visual order is the same), so a combining character at the start of a higher run keeps its base
        // in the run before it ("\u{2068}\u{308}..." right to left, found 2026-11-26 by the spoof monkey with other seeds).
        var runs = runOffsets(line, acrossParagraphs: acrossParagraphs)
        if runs.count > 1, isCombining != nil {
            let parity = runs[0].level & 1
            var same = true
            for run in runs where run.level & 1 != parity { same = false }
            if same && !isMixedDirection(line) { runs = [(line, parity)] }
        }
        // The UTF-8 of the line written into the String: a run at an even level is its bytes of the text, copied at once;
        // a reversed run character by character (S2, 2026-11-29: the code points were collected in an array, read from
        // the text again by String.Index). A text whose UTF-8 is not contiguous (bridged): from the code points.
        func write(_ bytes: UnsafeBufferPointer<UInt8>?) -> String {
            String(unsafeUninitializedCapacity: max(1, 4 * line.count)) { buffer in
                let out = buffer.baseAddress!
                var n = 0
                for run in runs {
                    if run.level & 1 == 0 {
                        let from = Int(utf8Offsets[run.range.lowerBound]), to = Int(utf8Offsets[run.range.upperBound])
                        if let bytes, to > from {
                            (out + n).update(from: bytes.baseAddress! + from, count: to - from)
                            n += to - from
                        } else {
                            for i in run.range { n = encodeUTF8(values[i], out, n) }
                        }
                        continue
                    }
                    var end = run.range.upperBound
                    while end > run.range.lowerBound {
                        // A base character and the combining characters after it (one character without isCombining).
                        var start = end - 1
                        if let isCombining {
                            while start > run.range.lowerBound && isCombining(values[start]) { start -= 1 }
                        }
                        for i in start..<end {
                            var c = values[i]
                            if mirroring && i == start {
                                let mirrored = properties.mirror(c)
                                if Unicode.Scalar(mirrored) != nil { c = mirrored }
                            }
                            n = encodeUTF8(c, out, n)
                        }
                        end = start
                    }
                }
                return n
            }
        }
        return text.utf8.withContiguousStorageIfAvailable { write($0) } ?? write(nil)
    }

    /// ICU4C's directionFromFlags after resolveExplicitLevels: UBIDI_MIXED, when the paragraphs of a line have characters
    /// of both directions, counting an isolate initiator as the direction it opens (an FSI by P2 and P3: an empty one is
    /// LRI) and an explicit code also as the side of its level, and the paragraph's side when there is one. ICU4C writes
    /// a text that is not mixed as one run whatever its levels; the seed 20261218 of the spoof monkey (overnight
    /// 2026-12-03) found a text whose levels all have one parity (1 and 3) that ICU4C calls mixed, as its last FSI is
    /// empty (an LRI): ICU4C then keeps the runs apart, so a combining character at the start of a run does not take the
    /// character before the run as its base. Overflowing levels (more than 125) are not counted.
    func isMixedDirection(_ line: Range<Int>) -> Bool {
        var ltr = false, rtl = false, arabicNumber = false, neutral = false
        func side(_ level: UInt8) { if level & 1 == 0 { ltr = true } else { rtl = true } }
        for paragraph in paragraphOffsets where paragraph.range.overlaps(line) {
            var explicit = false
            for i in paragraph.range {
                switch classes[i] {
                case .L, .EN: ltr = true
                case .AN: ltr = true; arabicNumber = true
                case .R, .AL: rtl = true
                case .LRE, .LRO, .LRI: ltr = true; explicit = true; side(levels[i])
                case .RLE, .RLO, .RLI: rtl = true; explicit = true; side(levels[i])
                case .FSI:
                    var end = paragraph.range.upperBound, depth = 0
                    for k in (i + 1)..<paragraph.range.upperBound {
                        if classes[k].isIsolateInitiator { depth += 1 } else if classes[k] == .PDI { if depth == 0 { end = k; break }; depth -= 1 }
                    }
                    if firstStrong(classes, i + 1, end, stopAtPDI: true) == .R { rtl = true } else { ltr = true }
                    explicit = true
                    side(levels[i])
                case .PDF, .PDI: explicit = true; neutral = true; side(levels[i])
                case .ON, .CS, .ES, .ET, .WS, .S, .B, .BN: neutral = true
                default: break
                }
            }
            // MASK_POSSIBLE_N counts the explicit codes and isolates too (MASK_WS: MASK_BN_EXPLICIT, MASK_ISO).
            if explicit { side(paragraph.level); neutral = true }
        }
        let isLTR = !(rtl || (arabicNumber && neutral)), isRTL = !ltr
        return !isLTR && !isRTL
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

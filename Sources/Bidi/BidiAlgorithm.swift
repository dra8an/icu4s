// The bidirectional algorithm of UAX #9 (Unicode 18.0): the paragraphs (P1-P3), the explicit levels (X1-X10), the weak
// and neutral types (W1-W7, N0-N2), the implicit levels (I1-I2), and for a line the reset of L1 and the order of L2.
// Written from the text of UAX #9; checked with Unicode's BidiTest.txt and BidiCharacterTest.txt and against ICU4C's
// ubidi (decision 131). The characters that X9 removes (BN and the explicit embeddings and overrides) keep a level here,
// as ICU4C's ubidi gives them (its adjustWSLevels): the level of the character after them, and at the end of a paragraph
// or before a separator the paragraph level (L1). UAX #9 leaves their levels open (5.2), but they decide where these
// characters go in a reordered text, as the bidi skeletons of spoof checking read it (decision 154).

import Core

/// The bidi classes, in the order of ICU4C's UCharDirection (the values of the data, DataBuild/kind_bidi.py).
package enum BidiClass: UInt8, Sendable {
    case L = 0, R, EN, ES, ET, AN, CS, B, S, WS, ON, LRE, LRO, AL, RLE, RLO, PDF, NSM, BN, FSI, LRI, RLI, PDI

    /// The classes that X9 removes.
    @inline(__always)
    package var isRemovedByX9: Bool {
        switch self {
        case .BN, .LRE, .RLE, .LRO, .RLO, .PDF: return true
        default: return false
        }
    }

    @inline(__always)
    var isIsolateInitiator: Bool { self == .LRI || self == .RLI || self == .FSI }
}

/// The highest explicit level (BD2).
let maxDepth: UInt8 = 125

/// What the algorithm needs of the text besides the classes: the paired bracket type of each character (0 none, 1 open,
/// 2 close) and a key that is the same for an opening bracket and its closing bracket (the closing bracket's code point,
/// with U+2329 and U+232A as their canonical equivalents U+3008 and U+3009).
package struct BidiBrackets {
    package let types: [UInt8]
    /// The code points, whose keys are made when a bracket is met (S2, 2026-11-29: an array of the keys of all
    /// characters was made for every text); empty: no brackets are paired.
    let values: [UInt32]
    let properties: BidiProperties?

    package init(types: [UInt8], values: [UInt32], properties: BidiProperties?) {
        (self.types, self.values, self.properties) = (types, values, properties)
    }

    package static func none(_ count: Int) -> BidiBrackets { BidiBrackets(types: filledArray(UInt8(0), count: count), values: [], properties: nil) }

    /// The key of the bracket at a place: for an opening bracket its closing bracket (Bidi_Paired_Bracket, which the data
    /// gives as the mirror), with U+2329 and U+232A as their canonical equivalents U+3008 and U+3009.
    @inline(__always)
    func key(_ i: Int) -> UInt32 {
        var key = types[i] == 1 ? properties?.mirror(values[i]) ?? values[i] : values[i]
        if key == 0x2329 { key = 0x3008 } else if key == 0x232A { key = 0x3009 }
        return key
    }
}

/// The resolved levels of a text and its paragraphs (start, end, level).
/// `carriageReturnsBeforeLineFeeds`: the offsets of the CRs that an LF follows, in order; as ICU4C, such a CR does not end a
/// paragraph (CR LF is one paragraph separator).
package func resolveBidi(_ original: [BidiClass], brackets: BidiBrackets, paragraphLevel: UInt8?,
                         carriageReturnsBeforeLineFeeds: [Int] = []) -> (levels: [UInt8], paragraphs: [(start: Int, end: Int, level: UInt8)]) {
    var levels = filledArray(UInt8(0), count: original.count)
    var paragraphs: [(start: Int, end: Int, level: UInt8)] = []
    var start = 0, nextCR = 0
    // P1: a paragraph ends after each paragraph separator.
    while start < original.count {
        var end = start
        while end < original.count {
            if original[end] == .B {
                while nextCR < carriageReturnsBeforeLineFeeds.count && carriageReturnsBeforeLineFeeds[nextCR] < end { nextCR += 1 }
                if nextCR == carriageReturnsBeforeLineFeeds.count || carriageReturnsBeforeLineFeeds[nextCR] != end { break }
            }
            end += 1
        }
        if end < original.count { end += 1 }
        let level = paragraphLevel ?? (firstStrong(original, start, end, stopAtPDI: false) == .R ? 1 : 0)
        resolveParagraph(original, brackets, start, end, level, &levels)
        paragraphs.append((start, end, level))
        start = end
    }
    return (levels, paragraphs)
}

/// P2, P3 (and X5c): the first strong type from `start` on, skipping the characters between an isolate initiator and its
/// matching PDI; R for R and AL. With stopAtPDI, a PDI that matches no initiator of the range ends the search.
func firstStrong(_ classes: [BidiClass], _ start: Int, _ end: Int, stopAtPDI: Bool) -> BidiClass? {
    var depth = 0
    var i = start
    while i < end {
        switch classes[i] {
        case .LRI, .RLI, .FSI: depth += 1
        case .PDI:
            if depth > 0 { depth -= 1 } else if stopAtPDI { return nil }
        case .B: return nil
        case .L: if depth == 0 { return .L }
        case .R, .AL: if depth == 0 { return .R }
        default: break
        }
        i += 1
    }
    return nil
}

private func resolveParagraph(_ original: [BidiClass], _ brackets: BidiBrackets, _ start: Int, _ end: Int, _ paragraphLevel: UInt8, _ levels: inout [UInt8]) {
    var types = Array(original[start..<end])
    let count = end - start
    func orig(_ i: Int) -> BidiClass { original[start + i] }

    // Without explicit formatting characters (embeddings, overrides, PDF, isolates, BN), as most text is: every
    // character has the paragraph level (X1-X8), X9 removes none, and the paragraph is one isolating run sequence with
    // sos and eos from the paragraph level. The same steps as below, without their stack, runs and sequences (S2,
    // 2026-11-24).
    if !original[start..<end].contains(where: { $0.isRemovedByX9 || $0.isIsolateInitiator || $0 == .PDI }) {
        let edge: BidiClass = paragraphLevel & 1 == 1 ? .R : .L
        types.withUnsafeMutableBufferPointer { resolveTypes($0, nil, level: paragraphLevel, sos: edge, eos: edge, orig, brackets, start) }
        for i in 0..<count { levels[start + i] = implicitLevel(types[i], paragraphLevel) }
        return
    }

    // BD9: the matching PDI of each isolate initiator, and which PDIs match one.
    var matchingPDI = filledArray(-1, count: count)
    var matched = filledArray(false, count: count)
    var openers: [Int] = []
    for i in 0..<count {
        let c = orig(i)
        if c.isIsolateInitiator {
            openers.append(i)
        } else if c == .PDI, let opener = openers.popLast() {
            matchingPDI[opener] = i
            matched[i] = true
        } else if c == .B {
            openers.removeAll()
        }
    }

    // X1-X8: the explicit levels, with the directional status stack.
    struct Entry { var level: UInt8; var override: UInt8; var isolate: Bool }  // override: 0 none, 1 L, 2 R
    var stack: [Entry] = [Entry(level: paragraphLevel, override: 0, isolate: false)]
    stack.reserveCapacity(Int(maxDepth) + 2)
    var overflowIsolates = 0, overflowEmbeddings = 0, validIsolates = 0
    func overridden(_ i: Int) {
        switch stack[stack.count - 1].override {
        case 1: types[i] = .L
        case 2: types[i] = .R
        default: break
        }
    }
    func nextLevel(odd: Bool) -> UInt8 {
        let level = stack[stack.count - 1].level
        return odd ? (level + 1) | 1 : (level + 2) & ~1
    }
    var levelsHere = filledArray(paragraphLevel, count: count)
    for i in 0..<count {
        let c = orig(i)
        switch c {
        case .RLE, .LRE, .RLO, .LRO:
            let level = nextLevel(odd: c == .RLE || c == .RLO)
            if level <= maxDepth && overflowIsolates == 0 && overflowEmbeddings == 0 {
                stack.append(Entry(level: level, override: c == .LRO ? 1 : c == .RLO ? 2 : 0, isolate: false))
            } else if overflowIsolates == 0 {
                overflowEmbeddings += 1
            }
            levelsHere[i] = stack[stack.count - 1].level
        case .RLI, .LRI, .FSI:
            levelsHere[i] = stack[stack.count - 1].level
            overridden(i)
            var rtl = c == .RLI
            if c == .FSI {
                rtl = firstStrong(original, start + i + 1, start + (matchingPDI[i] >= 0 ? matchingPDI[i] : count), stopAtPDI: true) == .R
            }
            let level = nextLevel(odd: rtl)
            if level <= maxDepth && overflowIsolates == 0 && overflowEmbeddings == 0 {
                validIsolates += 1
                stack.append(Entry(level: level, override: 0, isolate: true))
            } else {
                overflowIsolates += 1
            }
        case .PDI:
            if overflowIsolates > 0 {
                overflowIsolates -= 1
            } else if validIsolates > 0 {
                overflowEmbeddings = 0
                while !stack[stack.count - 1].isolate { stack.removeLast() }
                stack.removeLast()
                validIsolates -= 1
            }
            levelsHere[i] = stack[stack.count - 1].level
            overridden(i)
        case .PDF:
            if overflowIsolates > 0 {
            } else if overflowEmbeddings > 0 {
                overflowEmbeddings -= 1
            } else if !stack[stack.count - 1].isolate && stack.count >= 2 {
                stack.removeLast()
            }
            levelsHere[i] = stack[stack.count - 1].level
        case .B:
            levelsHere[i] = paragraphLevel
        case .BN:
            levelsHere[i] = stack[stack.count - 1].level
        default:
            levelsHere[i] = stack[stack.count - 1].level
            overridden(i)
        }
    }

    // X9, X10: the level runs of the characters that are left, and the isolating run sequences (BD13).
    var runs: [[Int]] = []
    var current: [Int] = []
    for i in 0..<count where !orig(i).isRemovedByX9 {
        if let last = current.last, levelsHere[last] != levelsHere[i] {
            runs.append(current)
            current = []
        }
        current.append(i)
    }
    if !current.isEmpty { runs.append(current) }
    var runOfStart: [Int: Int] = [:]
    for (index, run) in runs.enumerated() { runOfStart[run[0]] = index }
    var sequences: [[Int]] = []
    for run in runs {
        // A run that starts with a matching PDI continues the sequence of its initiator.
        if orig(run[0]) == .PDI && matched[run[0]] { continue }
        var sequence = run
        while let last = sequence.last, orig(last).isIsolateInitiator, matchingPDI[last] >= 0, let next = runOfStart[matchingPDI[last]] {
            sequence += runs[next]
        }
        sequences.append(sequence)
    }

    // The previous and next characters that X9 leaves, for sos and eos.
    var previousKept = filledArray(-1, count: count)
    var nextKept = filledArray(-1, count: count)
    var last = -1
    for i in 0..<count {
        previousKept[i] = last
        if !orig(i).isRemovedByX9 { last = i }
    }
    last = -1
    for i in stride(from: count - 1, through: 0, by: -1) {
        nextKept[i] = last
        if !orig(i).isRemovedByX9 { last = i }
    }

    // sos and eos read the explicit levels: the implicit levels of a sequence already resolved must not count.
    let explicit = levelsHere
    for sequence in sequences {
        let level = explicit[sequence[0]]
        let before = previousKept[sequence[0]] >= 0 ? explicit[previousKept[sequence[0]]] : paragraphLevel
        let lastIndex = sequence[sequence.count - 1]
        let after = orig(lastIndex).isIsolateInitiator || nextKept[lastIndex] < 0 ? paragraphLevel : explicit[nextKept[lastIndex]]
        let sos: BidiClass = max(level, before) & 1 == 1 ? .R : .L
        let eos: BidiClass = max(level, after) & 1 == 1 ? .R : .L
        resolveSequence(sequence, level: level, sos: sos, eos: eos, &types, orig, brackets, start)
        // I1, I2.
        for i in sequence { levelsHere[i] = implicitLevel(types[i], level) }
    }

    // The characters that X9 removed: the level of the character after them, else (at the end) the paragraph level, as
    // ICU4C's adjustWSLevels; L1 (lineLevels) then resets them before separators and at the end of a line.
    var next = paragraphLevel
    for i in stride(from: count - 1, through: 0, by: -1) {
        if orig(i).isRemovedByX9 { levelsHere[i] = next } else { next = levelsHere[i] }
    }
    for i in 0..<count { levels[start + i] = levelsHere[i] }
}

/// I1, I2: the level of a character of a resolved type in a sequence of a level.
@inline(__always)
private func implicitLevel(_ t: BidiClass, _ level: UInt8) -> UInt8 {
    if level & 1 == 0 { return t == .R ? level + 1 : t == .AN || t == .EN ? level + 2 : level }
    return t == .L || t == .EN || t == .AN ? level + 1 : level
}

/// W1-W7, N0-N2 on an isolating run sequence (indices into the paragraph): its types gathered into one buffer, the
/// rules applied there, and written back (S2, 2026-11-29: each rule read and wrote `types[sequence[k]]`, two checked
/// accesses for each step of nine passes).
private func resolveSequence(_ sequence: [Int], level: UInt8, sos: BidiClass, eos: BidiClass, _ types: inout [BidiClass],
                             _ orig: (Int) -> BidiClass, _ brackets: BidiBrackets, _ paragraphStart: Int) {
    var local = sequence.map { types[$0] }
    sequence.withUnsafeBufferPointer { order in
        local.withUnsafeMutableBufferPointer { resolveTypes($0, order, level: level, sos: sos, eos: eos, orig, brackets, paragraphStart) }
    }
    for (k, i) in sequence.enumerated() { types[i] = local[k] }
}

/// The rules of `resolveSequence` on the sequence's types `buf`; `sequence` gives each one's index in the paragraph (for
/// the bracket data and the original classes), nil when it is the index itself (a paragraph that is one sequence).
private func resolveTypes(_ buf: UnsafeMutableBufferPointer<BidiClass>, _ sequence: UnsafeBufferPointer<Int>?, level: UInt8,
                          sos: BidiClass, eos: BidiClass, _ orig: (Int) -> BidiClass, _ brackets: BidiBrackets, _ paragraphStart: Int) {
    let n = buf.count
    @inline(__always) func at(_ k: Int) -> Int { sequence?[k] ?? k }
    // The classes of the sequence (and sos), and whether it has a paired-bracket character: a rule that changes only
    // classes it does not have is left out (S2, 2026-11-29: nine passes for every sequence). The rules make no class but
    // ON, R, AN (from EN after AL), EN (from ES, CS, ET next to EN) and the copies of W1, so the classes at the start
    // decide each rule.
    var present: UInt32 = 1 << UInt32(sos.rawValue)
    var hasBracket = false
    for k in 0..<n {
        present |= 1 << UInt32(buf[k].rawValue)
        if !brackets.types.isEmpty && brackets.types[paragraphStart + at(k)] != 0 { hasBracket = true }
    }
    @inline(__always) func has(_ c: BidiClass) -> Bool { present & (1 << UInt32(c.rawValue)) != 0 }
    // W1.
    if has(.NSM) {
        for k in 0..<n where buf[k] == .NSM {
            if k == 0 {
                buf[k] = sos
            } else {
                let previous = buf[k - 1]
                buf[k] = previous == .LRI || previous == .RLI || previous == .FSI || previous == .PDI ? .ON : previous
            }
        }
    }
    // W2, W3.
    var strong = sos
    if has(.AL) {
        for k in 0..<n {
            let t = buf[k]
            if t == .L || t == .R || t == .AL { strong = t }
            if t == .EN && strong == .AL { buf[k] = .AN }
        }
        for k in 0..<n where buf[k] == .AL { buf[k] = .R }
    }
    // W4.
    if n >= 3 && (has(.ES) || has(.CS)) && (has(.EN) || has(.AN)) {
        for k in 1..<(n - 1) {
            let t = buf[k], before = buf[k - 1], after = buf[k + 1]
            if t == .ES && before == .EN && after == .EN { buf[k] = .EN }
            else if t == .CS && before == .EN && after == .EN { buf[k] = .EN }
            else if t == .CS && before == .AN && after == .AN { buf[k] = .AN }
        }
    }
    // W5.
    var k = 0
    while has(.ET) && has(.EN) && k < n {
        if buf[k] == .ET {
            let runStart = k
            while k < n && buf[k] == .ET { k += 1 }
            if (runStart > 0 && buf[runStart - 1] == .EN) || (k < n && buf[k] == .EN) {
                for j in runStart..<k { buf[j] = .EN }
            }
        } else {
            k += 1
        }
    }
    // W6.
    if has(.ES) || has(.ET) || has(.CS) {
        for k in 0..<n {
            let t = buf[k]
            if t == .ES || t == .ET || t == .CS { buf[k] = .ON }
        }
    }
    // W7.
    strong = sos
    if has(.EN) {
        for k in 0..<n {
            let t = buf[k]
            if t == .L || t == .R { strong = t }
            if t == .EN && strong == .L { buf[k] = .L }
        }
    }

    let embedding: BidiClass = level & 1 == 1 ? .R : .L
    func strongType(_ t: BidiClass) -> BidiClass? {
        switch t {
        case .L: return .L
        case .R, .AL, .EN, .AN: return .R
        default: return nil
        }
    }

    // N0: the paired brackets (BD16), in the order of their opening brackets.
    if !brackets.values.isEmpty && hasBracket {
        var pairs: [(open: Int, close: Int)] = []
        var stack: [(key: UInt32, position: Int)] = []
        scan: for k in 0..<n {
            let i = at(k)
            guard buf[k] == .ON else { continue }
            switch brackets.types[paragraphStart + i] {
            case 1:
                if stack.count == 63 { break scan }
                stack.append((brackets.key(paragraphStart + i), k))
            case 2:
                let key = brackets.key(paragraphStart + i)
                if let found = stack.lastIndex(where: { $0.key == key }) {
                    pairs.append((stack[found].position, k))
                    stack.removeSubrange(found...)
                }
            default: break
            }
        }
        pairs.sort { $0.open < $1.open }
        for pair in pairs {
            var foundEmbedding = false, foundOpposite = false
            for k in (pair.open + 1)..<pair.close {
                if let s = strongType(buf[k]) {
                    if s == embedding { foundEmbedding = true; break }
                    foundOpposite = true
                }
            }
            var resolved: BidiClass?
            if foundEmbedding {
                resolved = embedding
            } else if foundOpposite {
                var context = sos
                var k = pair.open - 1
                while k >= 0 {
                    if let s = strongType(buf[k]) { context = s; break }
                    k -= 1
                }
                resolved = context != embedding ? context : embedding
            }
            if let resolved {
                for position in [pair.open, pair.close] {
                    buf[position] = resolved
                    // The characters that were NSM before W1 and follow the bracket take its type.
                    var k = position + 1
                    while k < n && orig(at(k)) == .NSM {
                        buf[k] = resolved
                        k += 1
                    }
                }
            }
        }
    }

    // N1, N2.
    func isNeutral(_ t: BidiClass) -> Bool {
        switch t {
        case .B, .S, .WS, .ON, .LRI, .RLI, .FSI, .PDI: return true
        default: return false
        }
    }
    k = 0
    while k < n {
        if isNeutral(buf[k]) {
            let runStart = k
            while k < n && isNeutral(buf[k]) { k += 1 }
            let leading = runStart == 0 ? sos : strongType(buf[runStart - 1]) ?? embedding
            let trailing = k == n ? eos : strongType(buf[k]) ?? embedding
            let resolved = leading == trailing ? leading : embedding
            for j in runStart..<k { buf[j] = resolved }
        } else {
            k += 1
        }
    }
}

/// L1 on a line of one paragraph: the levels of the line, with segment and paragraph separators, and the whitespace and
/// isolate formatting characters before them or at the end of the line, at the paragraph level.
package func lineLevels(_ levels: ArraySlice<UInt8>, _ classes: ArraySlice<BidiClass>, paragraphLevel: UInt8) -> [UInt8] {
    var result = Array(levels)
    var trailing = true
    var j = result.count - 1
    for c in classes.reversed() {
        switch c {
        case .B, .S:
            result[j] = paragraphLevel
            trailing = true
        case .WS, .FSI, .LRI, .RLI, .PDI, .BN, .LRE, .RLE, .LRO, .RLO, .PDF:
            if trailing { result[j] = paragraphLevel }
        default:
            trailing = false
        }
        j -= 1
    }
    return result
}

/// L2: the logical indices of a line in visual order, from its levels.
/// The runs of a line's levels in visual order, appended to `runs`: rule L2 on the runs of one level, as ICU4C's
/// ubidi_getRuns (S2, 2026-11-24: the visual order of every offset was made, and the runs found again in it). Each run is
/// a range of offsets (from `offset`) and its level; a run at an odd level is read backwards.
package func visualRuns(_ levels: ArraySlice<UInt8>, offset: Int, into runs: inout [(range: Range<Int>, level: UInt8)]) {
    guard !levels.isEmpty else { return }
    // The runs in logical order, written at the end of `runs`, then reordered there.
    let base = runs.count
    var highest: UInt8 = 0, lowestOdd: UInt8 = .max
    var start = levels.startIndex
    for i in levels.indices where i + 1 == levels.endIndex || levels[i + 1] != levels[i] {
        let level = levels[i]
        runs.append(((start - levels.startIndex + offset)..<(i + 1 - levels.startIndex + offset), level))
        highest = max(highest, level)
        if level & 1 == 1 { lowestOdd = min(lowestOdd, level) }
        start = i + 1
    }
    // From the highest level to the lowest odd one: each sequence of runs at that level or higher reversed.
    var level = highest
    while level >= lowestOdd && level > 0 {
        var i = base
        while i < runs.count {
            if runs[i].level >= level {
                var low = i
                while i < runs.count && runs[i].level >= level { i += 1 }
                var high = i - 1
                while low < high {
                    runs.swapAt(low, high)
                    low += 1
                    high -= 1
                }
            } else {
                i += 1
            }
        }
        level -= 1
    }
}

package func visualOrder(_ levels: [UInt8]) -> [Int] {
    var order = Array(0..<levels.count)
    guard let highest = levels.max() else { return order }
    let lowestOdd = levels.filter { $0 & 1 == 1 }.min() ?? highest + 1
    var level = highest
    while level >= lowestOdd && level > 0 {
        var i = 0
        while i < order.count {
            if levels[order[i]] >= level {
                let runStart = i
                while i < order.count && levels[order[i]] >= level { i += 1 }
                order[runStart..<i].reverse()
            } else {
                i += 1
            }
        }
        level -= 1
    }
    return order
}

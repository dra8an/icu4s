//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//
// Ported from the user's collation branch of swift-foundation (origin/port/collation), as the user asked (decision 129).
// The changes for icu4s are listed in decision 129.

import Core
import Collation
import Normalization

// Collation-aware substring search: finds the first occurrence of a pattern string within a target string, respecting collation strength (e.g., case-insensitive or accent-insensitive matching).
//
// Forward search uses lazy CE production — CEs are produced on demand and matched incrementally, stopping as soon as a match is found. Backwards search pre-produces all CEs then scans from the end.


struct CollationSearch {
    let storage: RootCollator.Storage
    let options: CollationOptions
    let numeric: Bool
    /// Highest variable primary + 1 when alternate=shifted, else 0 — the same convention as CollationCompare, so `primary < variableTop` tests variable-ness and primary ignorables test out early.
    let variableTop: UInt32

    var data: CollationData { storage.data }
    var base: CollationData? { storage.base }
    var norm: NormalizationData { storage.norm }

    init(storage: RootCollator.Storage,
         options: CollationOptions, variableTopValue: UInt32 = 0) {
        self.storage = storage
        self.options = options
        self.numeric = options.numeric
        self.variableTop = options.alternate == .shifted ? variableTopValue + 1 : 0
    }

    /// Applies the strength mask to one CE, honoring alternate=shifted (UTS #10 S3.4, mirroring CollationCompare): a variable CE is shifted to the quaternary level — below every search mask — and drags any directly following primary-ignorable CEs (e.g. combining marks on a space) down with it. Returns nil when the CE contributes nothing at this strength (the caller skips it; it never enters the match buffer).
    @inline(__always)
    private func maskedCE(_ ce: Int64, mask: Int64, afterVariable: inout Bool) -> Int64? {
        if variableTop != 0 {
            let primary = UInt32(truncatingIfNeeded: ce >> 32)
            if primary < variableTop && primary > CollationConstants.mergeSeparatorPrimary {
                afterVariable = true
                // At quaternary and identical strength ICU4C keeps the primary as the quaternary weight: the low 32 bits,
                // with the primary 1 (ICU4C's level separator, the primary of no CE) as the mark.
                return keepsIgnorables ? Self.quaternaryMark | Int64(primary) : nil
            }
            if primary == 0 && afterVariable { return nil }
            // ICU4C compares the second 32-bit half of a CE (CollationElementIterator) with the variable top as a CE of
            // its own: when it is below, the half is variable and the primary-ignorable CEs after it are ignorable.
            afterVariable = continuationIsVariable(ce)
        }
        let masked = ce & mask
        // At quaternary and identical strength ICU4C keeps every CE, the ignorable ones too (UCollationPCE::processCE gives
        // them the quaternary weight FFFF; decision 169).
        return masked != 0 || keepsIgnorables ? masked : nil
    }

    /// ICU4C's search keeps the CEs of completely ignorable characters at quaternary and identical strength.
    private var keepsIgnorables: Bool { options.strength.rawValue >= CollationOptions.Strength.quaternary.rawValue }

    /// The second 32-bit half of a CE (ICU4C's CollationElementIterator), 0 when there is none.
    @inline(__always)
    private static func secondHalf(_ ce: Int64) -> UInt32 {
        let p = UInt32(truncatingIfNeeded: ce >> 32), lower = UInt32(truncatingIfNeeded: ce)
        return (p << 16) | ((lower >> 8) & 0xFF00) | (lower & 0x3F)
    }

    /// True when, with alternate shifted below quaternary strength, ICU4C takes the second half of the CE as variable
    /// (UCollationPCE::processCE: "variableTop > ce" on the half with its continuation mark C0).
    @inline(__always)
    private func continuationIsVariable(_ ce: Int64) -> Bool {
        let half = Self.secondHalf(ce)
        return variableTop != 0 && !keepsIgnorables && half >> 16 != 0 && variableTop - 1 > (half | 0xC0)
    }

    /// ICU4C's test of a pattern with no CEs (its old getCE): with alternate shifted, a CE counts only when its primary is
    /// not variable (at quaternary and identical strength, when it is not 0); a pattern of accents alone has none.
    private func patternIsIgnorable(masked: [Int64], raw: borrowing CEBuffer) -> Bool {
        if masked.isEmpty { return true }
        guard variableTop != 0 else { return false }
        for i in 0..<raw.count {
            let ce = raw[i]
            if ce == CollationConstants.noCE { break }
            let primary = UInt32(truncatingIfNeeded: ce >> 32)
            if primary >= variableTop || (keepsIgnorables && primary != 0) { return false }
        }
        return true
    }

    /// The mark of a variable CE kept as a quaternary weight (alternate shifted, quaternary or identical strength).
    static let quaternaryMark: Int64 = 1 << 32

    /// True when the CE has a primary weight (ICU4C: the processed CE's top 16 bits are not 0): not the end, not a
    /// variable CE kept as a quaternary weight.
    @inline(__always)
    private static func hasPrimary(_ ce: Int64) -> Bool {
        // Unsigned: a primary from 0x80000000 on makes the CE negative (the code review of 2026-11-29: Han and other
        // scripts with such primaries had "no primary", so the end inside a cluster of ICU-11750 was refused).
        ce != endCE && UInt64(bitPattern: ce) >> 32 > 1
    }

    // Decision 169.
    /// The CE as the last of a match. ICU4C's search splits a 64-bit CE into two 32-bit ones (CollationElementIterator); the
    /// second, when it is not ignorable at the strength, has the offsets low == high, the end of the character
    ///: a match that ends with it ends differently (a Han character before ignorable characters).
    @inline(__always)
    private func asLast(_ e: AnnotatedCE) -> AnnotatedCE {
        // Not the end, not a variable CE kept as a quaternary weight; the half is there and not ignorable at the strength.
        guard e.ce != Self.endCE, e.ce >> 32 != 1, Self.secondHalf(e.ce) != 0, !continuationIsVariable(e.ce) else { return e }
        return AnnotatedCE(ce: e.ce, nfdStart: e.nfdEnd, nfdEnd: e.nfdEnd)
    }

    // Decision 169.
    /// The byte-scan fast paths are sound only when every clean-ASCII byte is guaranteed a nonzero collation element and
    /// byte equality is collation equality: strength at least tertiary (case differences stay significant), numeric off
    /// (digit runs would collapse into single elements), alternate=nonIgnorable (shifted drops spaces/punctuation below the
    /// mask), and no tailoring (a tailoring can make contractions of ASCII letters: cs "ch", da "aa"; found by the
    /// comparison with ICU4C).
    private var byteScanEligible: Bool {
        options.strength.rawValue >= CollationOptions.Strength.tertiary.rawValue
            && !numeric
            && options.alternate == .nonIgnorable
            && base == nil
    }

    /// The first match at or after the scalar offset `from` (ICU4C's usearch_search with its default attributes), or with
    /// `backwards` the last match (usearch_searchBackwards from the end of the text): scalar offsets in the text. A
    /// pattern with no CEs at this strength (only ignorable characters) matches with length 0 at each scalar, as ICU4C's.
    func match(
        _ pattern: String, in text: String, from: Int, backwards: Bool, scratch: ScratchBuffers,
        boundaries: TextBoundaries
    ) -> Range<Int>? {
        let scalarCount = text.unicodeScalars.count
        if scalarCount == 0 || from >= scalarCount { return nil }

        if from == 0, byteScanEligible {
            let found = backwards ? byteScanSearchBackwards(for: pattern, in: text) : byteScanSearch(for: pattern, in: text)
            if let found {
                // A byte-scan match is in clean ASCII: before it (forwards) or after it (backwards) a byte is a scalar.
                guard let range = found else { return nil }
                let utf8 = text.utf8, count = utf8.count
                let start = utf8.distance(from: utf8.startIndex, to: range.lowerBound), end = utf8.distance(from: utf8.startIndex, to: range.upperBound)
                return backwards ? (scalarCount - (count - start))..<(scalarCount - (count - end)) : start..<end
            }
        }

        let mask = strengthMask(for: options.strength)
        produceMaskedCEs(for: pattern, bytes: nil, mask: mask, iter: &scratch.left.pointee, into: &scratch.search.patternCEs)
        if patternIsIgnorable(masked: scratch.search.patternCEs, raw: scratch.left.pointee.ces) {
            return backwards ? (scalarCount - 1)..<(scalarCount - 1) : from..<from
        }
        let source = from == 0 ? text : String(text.unicodeScalars[text.unicodeScalars.index(text.unicodeScalars.startIndex, offsetBy: from)...])
        return matchCEs(
            pattern: pattern, text: text, source: source, base: from, scalarCount: scalarCount, backwards: backwards, mask: mask,
            iter: &scratch.left.pointee, buffers: &scratch.search, boundaries: boundaries)
    }

    /// Returns true if `pattern` appears anywhere in `text` (ICU4C's usearch_first finds a match). The scan in CE space
    /// with no position tracking answers no; a yes is confirmed by the match with ICU4C's boundaries.
    func contains(
        pattern: String, in text: String, scratch: ScratchBuffers
    ) -> Bool {
        if pattern.isEmpty { return true }
        if text.isEmpty { return false }

        let mask = strengthMask(for: options.strength)
        let candidate = Self.withPinnedUTF8(pattern, text) { patternBytes, textBytes in
            containsFused(
                pattern: pattern, in: text, mask: mask, patternBytes: patternBytes, textBytes: textBytes,
                iter: &scratch.left.pointee, buffers: &scratch.search)
        }
        // No CEs in the pattern (masked empty): ICU4C's match of length 0, which `match` gives. A pattern that is ignorable
        // otherwise is a candidate from `containsFused`.
        if !candidate && !scratch.search.patternCEs.isEmpty { return false }
        let boundaries = TextBoundaries()
        return match(pattern, in: text, from: 0, backwards: false, scratch: scratch, boundaries: boundaries) != nil
    }

    /// Runs `body` with the pinned UTF-8 bytes of both strings when both are contiguous, else with (nil, nil): the scans then read their input through a bytes ScalarSource instead of a String iterator, which retains its string and costs a branch per scalar in the fallback.
    @inline(__always)
    private static func withPinnedUTF8<R>(
        _ a: String, _ b: String,
        _ body: (UnsafeBufferPointer<UInt8>?, UnsafeBufferPointer<UInt8>?) -> R
    ) -> R {
        if let outer = a.utf8.withContiguousStorageIfAvailable({ pa in
            b.utf8.withContiguousStorageIfAvailable { pb in body(pa, pb) }
        }), let result = outer {
            return result
        }
        return body(nil, nil)
    }

    /// Resets `iter` onto `string`: its pinned bytes when given, else its String iterator.
    @inline(__always)
    private func reset(_ iter: inout CEIterator, _ string: String, bytes: UnsafeBufferPointer<UInt8>?) {
        if let bytes {
            iter.reset(numeric: numeric, utf8: bytes)
        } else {
            iter.reset(numeric: numeric, scalars: string.unicodeScalars)
        }
    }

    /// Out of line on purpose: inlined into its caller, the caller grows so large that `CEIterator.appendMore` — `@inline(__always)` — stays an out-of-line call per character in the scan loop.
    @inline(never)
    private func containsScan(
        pattern: String, in text: String, textBytes: UnsafeBufferPointer<UInt8>?, mask: Int64, patternCEs: [Int64],
        iter: inout CEIterator, textCEs buffer: inout [Int64]
    ) -> Bool {
        let patCount = patternCEs.count

        reset(&iter, text, bytes: textBytes)
        let textUTF8Count = text.utf8.count
        if textUTF8Count <= 32 {
            iter.ces.reserveCapacity(textUTF8Count + 1)
        }

        if !buffer.isEmpty { buffer.removeAll(keepingCapacity: true) }
        if textUTF8Count <= 32 {
            buffer.reserveCapacity(textUTF8Count)
        }
        var prevCECount = 0
        var nextMatchStart = 0
        var afterVariable = false

        do {
            while try iter.appendMore() {
                for i in prevCECount..<iter.ces.count {
                    let ce = iter.ces[i]
                    if ce == CollationConstants.noCE { break }
                    if let masked = maskedCE(ce, mask: mask, afterVariable: &afterVariable) {
                        buffer.append(masked)

                        while nextMatchStart + patCount <= buffer.count {
                            var matched = true
                            for patIx in 0..<patCount {
                                if buffer[nextMatchStart + patIx] != patternCEs[patIx] {
                                    matched = false
                                    break
                                }
                            }
                            if matched { return true }
                            nextMatchStart += 1
                        }
                    }
                }
                prevCECount = iter.ces.count
            }
        } catch {
            return false
        }

        return false
    }

    // MARK: - Byte-scan fast path

    /// True for ASCII bytes that are guaranteed a nonzero collation element at tertiary strength with alternate=nonIgnorable: printable ASCII plus the TAB..CR whitespace controls. The other C0 controls and DEL are completely ignorable in the CLDR root (they produce no CE at all), so no byte-level conclusion is sound in their vicinity — "ab" collation- matches "a\u{01}b" even though the bytes differ.
    @inline(__always)
    /// Not CR and LF: CR LF is one grapheme cluster, so a match next to one of them can split it, which ICU4C's search
    /// does not allow (the code review of 2026-11-29: "\n" was found in "a\r\nb").
    private func isCleanASCIIByte(_ b: UInt8) -> Bool {
        (b >= 0x20 && b <= 0x7E) || b == 0x09 || b == 0x0B || b == 0x0C
    }

    /// Direct UTF-8 byte scan (see `byteScanEligible` for the option gates). Within a clean-ASCII region, byte equality is equivalent to collation equality (each clean byte maps to exactly one nonzero CE), so:
    /// - a byte match lying entirely inside the clean *prefix* of the text is definitively the FIRST collation match;
    /// - "no byte match" over an entirely clean text and pattern is a definitive no-match. Everything else falls through to the CE path — including byte matches past the first non-clean byte: such a match is real, but an *earlier* occurrence can hide in a different normalization form, so it is not provably first.
    private func byteScanSearch(for pattern: String, in text: String) -> Range<String.Index>?? {
        guard text.isContiguousUTF8, pattern.isContiguousUTF8 else { return nil }

        let patLen = pattern.utf8.count
        let textLen = text.utf8.count

        return text.utf8.withContiguousStorageIfAvailable { textBuf -> Range<String.Index>?? in
            pattern.utf8.withContiguousStorageIfAvailable { patBuf -> Range<String.Index>?? in
                for j in 0..<patLen where !isCleanASCIIByte(patBuf[j]) {
                    return nil  // pattern not clean — CE path
                }

                // Single pass: cleanliness is checked as the scan advances, so a match is only ever returned from an all-clean prefix (bytes before it were checked at earlier positions; the window itself equals the clean pattern). A dirty byte ends the fast path — any remaining match would start beyond it and would not be provably first.
                if patLen <= textLen {
                    for i in 0...(textLen - patLen) {
                        let b = textBuf[i]
                        if b == patBuf[0] {
                            // b equals a clean pattern byte, so it is clean — no explicit check needed on this branch.
                            var matched = true
                            for j in 1..<patLen {
                                if textBuf[i + j] != patBuf[j] { matched = false; break }
                            }
                            if matched {
                                // End boundary: the byte after the match must be clean ASCII (or absent). A non-ASCII byte there could open a combining mark belonging to the match's last character — the CE path rejects such splits, so let it decide.
                                if i + patLen < textLen, !isCleanASCIIByte(textBuf[i + patLen]) {
                                    return nil
                                }
                                let startIdx = text.utf8.index(text.startIndex, offsetBy: i)
                                let endIdx = text.utf8.index(startIdx, offsetBy: patLen)
                                return .some(startIdx..<endIdx)
                            }
                        } else if !isCleanASCIIByte(b) {
                            return nil
                        }
                    }
                }
                // No match; conclusive only if the tail bytes (never visited as window starts) are clean too.
                let tailStart = patLen <= textLen ? textLen - patLen + 1 : 0
                for k in tailStart..<textLen where !isCleanASCIIByte(textBuf[k]) {
                    return nil
                }
                return .some(nil)
            }!
        }!
    }

    /// Mirror of `byteScanSearch` for backward search: scans from the end of the text down to the last non-clean byte. A byte match entirely above that point is definitively the LAST collation match (no later match can hide in the clean suffix); "no byte match" over an entirely clean text and pattern is a definitive no-match. Everything else falls through to the CE path.
    private func byteScanSearchBackwards(for pattern: String, in text: String) -> Range<String.Index>?? {
        guard text.isContiguousUTF8, pattern.isContiguousUTF8 else { return nil }

        let patLen = pattern.utf8.count
        let textLen = text.utf8.count

        return text.utf8.withContiguousStorageIfAvailable { textBuf -> Range<String.Index>?? in
            pattern.utf8.withContiguousStorageIfAvailable { patBuf -> Range<String.Index>?? in
                for j in 0..<patLen where !isCleanASCIIByte(patBuf[j]) {
                    return nil  // pattern not clean — CE path
                }

                // Single pass from the end: cleanliness is checked as the scan descends, so a match is only ever returned from an all-clean suffix (no later match can hide in it). A dirty byte ends the fast path.
                var i = textLen - 1
                while i >= 0 {
                    let b = textBuf[i]
                    if i <= textLen - patLen, b == patBuf[0] {
                        // b equals a clean pattern byte, so it is clean.
                        var matched = true
                        for j in 1..<patLen {
                            if textBuf[i + j] != patBuf[j] { matched = false; break }
                        }
                        if matched {
                            let startIdx = text.utf8.index(text.startIndex, offsetBy: i)
                            let endIdx = text.utf8.index(startIdx, offsetBy: patLen)
                            return .some(startIdx..<endIdx)
                        }
                    } else if !isCleanASCIIByte(b) {
                        return nil
                    }
                    i -= 1
                }
                // Whole text clean, no byte match — conclusive.
                return .some(nil)
            }!
        }!
    }

    // MARK: - ICU4C's matching (decision 169)

    /// The end of the text in the list of the text's CEs (ICU4C's UCOL_PROCESSED_NULLORDER).
    static let endCE: Int64 = -1

    /// usearch_search and usearch_searchBackwards of ICU4C 80 (i18n/usearch.cpp), ported with the element comparison
    /// "standard" (CEs equal after the strength mask). The CEs of the text carry ICU4C's offsets (UCollationPCE): the
    /// source scalars [low, high) of the character (or contraction) that made the CE; the CEs of a character after its
    /// first (an expansion, a decomposition, a Hangul syllable) have low == high, the end of the character. In
    /// AnnotatedCE, nfdStart and nfdEnd hold low and high, in scalar offsets of the whole text.
    private func matchCEs(
        pattern: String, text: String, source: String, base: Int, scalarCount: Int, backwards: Bool, mask: Int64,
        iter: inout CEIterator, buffers: inout ScratchBuffers.SearchBuffers, boundaries: TextBoundaries
    ) -> Range<Int>? {
        let patternCEs = buffers.patternCEs, patCount = patternCEs.count
        iter.reset(numeric: numeric, scalars: source.unicodeScalars)
        if !buffers.annotatedCEs.isEmpty { buffers.annotatedCEs.removeAll(keepingCapacity: true) }
        var prevCECount = 0, done = false, mapBuilt = false, afterVariable = false
        let end = AnnotatedCE(ce: Self.endCE, nfdStart: scalarCount, nfdEnd: scalarCount)

        // Produces the CEs of the text until there are `count` (or the end, which is then the last).
        func fill(_ count: Int) {
            while !done && buffers.annotatedCEs.count < count {
                guard (try? iter.appendMore()) == true else {
                    done = true
                    buffers.annotatedCEs.append(end)
                    return
                }
                // The NFD of the text is the source until the iterator decomposes something.
                if iter.sawDecomposition && !mapBuilt {
                    buildNFDSourceMap(for: source, into: &buffers.nfdSourceMap)
                    mapBuilt = true
                }
                let nfdStart = iter.spanStart, nfdEnd = iter.spanEnd
                var low = nfdStart, high = nfdEnd
                if mapBuilt {
                    let map = buffers.nfdSourceMap
                    high = map[min(nfdEnd, map.count) - 1] + 1
                    // Not the first NFD scalar of a source scalar: the rest of a decomposition.
                    low = nfdStart < map.count && (nfdStart == 0 || map[nfdStart - 1] != map[nfdStart]) ? map[nfdStart] : high
                }
                for i in prevCECount..<iter.ces.count {
                    let ce = iter.ces[i]
                    if ce == CollationConstants.noCE { break }
                    if let masked = maskedCE(ce, mask: mask, afterVariable: &afterVariable) {
                        buffers.annotatedCEs.append(AnnotatedCE(ce: masked, nfdStart: base + (i == prevCECount ? low : high), nfdEnd: base + high))
                    }
                }
                prevCECount = iter.ces.count
            }
        }

        // ICU4C's test of the end of a match that is not the end of the text: may it end inside a grapheme cluster
        // (Indic prefix search, ICU-11750)?
        func allowsMidClusterEnd(last: AnnotatedCE, next: AnnotatedCE, maxLimit: Int) -> Bool {
            guard scalarCount > maxLimit, Self.hasPrimary(next.ce),
                  maxLimit >= last.nfdEnd, next.nfdEnd > maxLimit else { return false }
            return norm.leadCCC(boundaries.scalar(maxLimit, in: text)) == 0
                || (maxLimit > 0 && norm.trailCCC(boundaries.scalar(maxLimit - 1, in: text)) == 0)
        }

        // ICU4C's checkIdentical: at identical strength, the match and the pattern have the same NFD.
        func identical(_ start: Int, _ limit: Int) -> Bool {
            guard options.strength == .identical else { return true }
            boundaries.prepare(text, through: limit)
            return norm.nfd(boundaries.scalars[start..<limit]) == norm.nfd(pattern.unicodeScalars.map(\.value))
        }

        if !backwards {
            var targetIx = 0
            while true {
                fill(targetIx + patCount + 1)
                let ces = buffers.annotatedCEs
                func at(_ i: Int) -> AnnotatedCE { i < ces.count ? ces[i] : end }
                var found = true, compared = end
                for p in 0..<patCount {
                    compared = at(targetIx + p)
                    if compared.ce != patternCEs[p] { found = false; break }
                }
                if !found {
                    // Past the end of the text: no match at all.
                    if compared.ce == Self.endCE { return nil }
                    targetIx += 1
                    continue
                }
                let first = at(targetIx), last = asLast(at(targetIx + patCount - 1)), next = at(targetIx + patCount)
                let mStart = first.nfdStart, minLimit = last.nfdStart, maxLimit = next.nfdStart
                // The next CE is the rest of the character of the last CE of the match.
                if next.nfdStart == next.nfdEnd && next.ce != Self.endCE { found = false }
                // The start inside a grapheme cluster, or inside the CEs of a character.
                if !boundaries.isBoundary(mStart, in: text) || mStart == first.nfdEnd { found = false }
                let allowMidCluster = allowsMidClusterEnd(last: last, next: next, maxLimit: maxLimit)
                var mLimit = maxLimit
                if minLimit < maxLimit {
                    if minLimit == last.nfdEnd && boundaries.isBoundary(minLimit, in: text) {
                        mLimit = minLimit
                    } else {
                        let nba = boundaries.following(minLimit, in: text)
                        if nba >= last.nfdEnd && (!allowMidCluster || nba < maxLimit) { mLimit = nba }
                    }
                }
                if !allowMidCluster && (mLimit > maxLimit || !boundaries.isBoundary(mLimit, in: text)) { found = false }
                if found && identical(mStart, mLimit) { return mStart..<mLimit }
                targetIx += 1
            }
        }

        // Backwards: every CE of the text, then the match from the end (targetIx 0: the last CE).
        fill(Int.max)
        let ces = buffers.annotatedCEs, count = ces.count - 1
        let before = AnnotatedCE(ce: Self.endCE, nfdStart: -1, nfdEnd: -1)
        func previous(_ i: Int) -> AnnotatedCE { count - 1 - i >= 0 ? ces[count - 1 - i] : before }
        var targetIx = 0
        while true {
            let last = asLast(previous(targetIx))
            var found = true, compared = previous(targetIx)
            for p in stride(from: patCount - 1, through: 0, by: -1) {
                compared = previous(targetIx + patCount - 1 - p)
                if compared.ce != patternCEs[p] { found = false; break }
            }
            if !found {
                if compared.ce == Self.endCE { return nil }
                targetIx += 1
                continue
            }
            let first = previous(targetIx + patCount - 1)
            let mStart = first.nfdStart, minLimit = last.nfdStart
            if !boundaries.isBoundary(mStart, in: text) || mStart == first.nfdEnd { found = false }
            var mLimit: Int
            if targetIx > 0 {
                let next = previous(targetIx - 1), maxLimit = next.nfdStart
                if next.nfdStart == next.nfdEnd && next.ce != Self.endCE { found = false }
                mLimit = maxLimit
                let allowMidCluster = allowsMidClusterEnd(last: last, next: next, maxLimit: maxLimit)
                if minLimit < maxLimit {
                    let nba = boundaries.following(minLimit, in: text)
                    if nba >= last.nfdEnd && (!allowMidCluster || nba < maxLimit) { mLimit = nba }
                }
                if !allowMidCluster && (mLimit > maxLimit || !boundaries.isBoundary(mLimit, in: text)) { found = false }
            } else {
                // No CE after the match: it ends at the boundary after the start of its last CE. icu4s: never before the
                // end of the last CE's characters (ICU4C ends cs "Ch" at the end of a text at "C", da "aa" at "a":
                // decision 169, Docs/ICU4C-bugs).
                let nba = boundaries.following(minLimit, in: text)
                mLimit = nba > 0 && scalarCount > nba ? nba : scalarCount
                if mLimit < last.nfdEnd {
                    mLimit = boundaries.isBoundary(last.nfdEnd, in: text) ? last.nfdEnd : boundaries.following(last.nfdEnd, in: text)
                    if mLimit < 0 { mLimit = scalarCount }
                }
            }
            if found && identical(mStart, mLimit) { return mStart..<mLimit }
            targetIx += 1
        }
    }

    /// The contains body; same scope accounting. Pattern CEs first, reusing the iterator, which is then reset onto the text inside containsScan.
    private func containsFused(
        pattern: String, in text: String, mask: Int64,
        patternBytes: UnsafeBufferPointer<UInt8>?, textBytes: UnsafeBufferPointer<UInt8>?,
        iter: inout CEIterator, buffers: inout ScratchBuffers.SearchBuffers
    ) -> Bool {
        produceMaskedCEs(for: pattern, bytes: patternBytes, mask: mask, iter: &iter, into: &buffers.patternCEs)
        if buffers.patternCEs.isEmpty { return false }
        // Ignorable by ICU4C's test, with the pattern's own CEs, which the scan replaces with the text's (the code review
        // of 2026-11-29: the test read the text's after the scan): a candidate, which `match` confirms with length 0.
        if patternIsIgnorable(masked: buffers.patternCEs, raw: iter.ces) { return true }

        return containsScan(
            pattern: pattern, in: text, textBytes: textBytes, mask: mask,
            patternCEs: buffers.patternCEs,
            iter: &iter, textCEs: &buffers.maskedTextCEs)
    }

    /// Produces the masked CEs of `string` into the caller-owned `result` (cleared first, capacity retained) — no per-call allocation. Empties `result` on pipeline errors; callers treat empty as no-match.
    private func produceMaskedCEs(
        for string: String, bytes: UnsafeBufferPointer<UInt8>?, mask: Int64, iter: inout CEIterator,
        into result: inout [Int64]
    ) {
        reset(&iter, string, bytes: bytes)
        if !result.isEmpty { result.removeAll(keepingCapacity: true) }
        var afterVariable = false
        do {
            // A pattern is short: one character at a time is cheaper than the ASCII run.
            try iter.collectAll(wholeString: false)
            for i in 0..<iter.ces.count {
                let ce = iter.ces[i]
                if ce == CollationConstants.noCE { break }
                if let masked = maskedCE(ce, mask: mask, afterVariable: &afterVariable) {
                    result.append(masked)
                }
            }
        } catch {
            result.removeAll(keepingCapacity: true)
        }
    }

    /// Fills `map` with each NFD scalar position's original source scalar index. Allocation-free: the expansion counts come straight from the trie (`fullDecompositionCount`, the count-only twin of `appendDecomposition`) and the map is a scratch-owned buffer, so a matching search on accented text allocates nothing, per call or per decomposing scalar. The reserve uses the UTF-8 count, not `unicodeScalars.count`, which would walk the whole string.
    private func buildNFDSourceMap(for text: String, into map: inout [Int]) {
        if !map.isEmpty { map.removeAll(keepingCapacity: true) }
        map.reserveCapacity(min(text.utf8.count, 1024))
        var i = 0
        for scalar in text.unicodeScalars {
            let n = norm.fullDecompositionCount(of: scalar.value)
            if n == 0 {
                map.append(i)
            } else {
                for _ in 0..<n { map.append(i) }
            }
            i += 1
        }
    }

    // MARK: - Strength mask

    private func strengthMask(for strength: CollationOptions.Strength) -> Int64 {
        // A 64-bit CE is the primary weight (32 bits), the secondary (16) and the tertiary with the case bits (16). The
        // branch had ICU4C's masks of 32-bit CEs moved up (0xFFFF0000...), which made secondary search primary and tertiary
        // search secondary (found by the comparison with ICU4C's usearch, decision 169).
        switch strength {
        case .primary:
            return Int64(bitPattern: 0xFFFF_FFFF_0000_0000)
        case .secondary:
            return Int64(bitPattern: 0xFFFF_FFFF_FFFF_0000)
        case .tertiary, .quaternary, .identical:
            // ICU4C's two 32-bit halves keep the high byte of the tertiary weight and the 6 low bits.
            return Int64(bitPattern: 0xFFFF_FFFF_FFFF_FF3F)
        }
    }
}

// What the search needs of the normalization data (here, so that an app that only compares does not carry it).
extension NormalizationData {
    /// The ccc of the last scalar of `c`'s full decomposition (`c`'s own ccc if it has none): "tccc". 0: the NFD of text
    /// that ends with `c` does not depend on what comes after it (ICU4C's hasBoundaryAfter of NFD).
    func trailCCC(_ c: UInt32) -> UInt8 {
        if c < 0xC0 { return 0 }
        var scalars: [UInt32] = []
        return appendDecomposition(of: c, to: &scalars) ? ccc(scalars[scalars.count - 1]) : ccc(c)
    }

    /// The NFD of the scalars: the full decompositions, then the canonical order of the marks.
    func nfd(_ input: some Sequence<UInt32>) -> [UInt32] {
        var out: [UInt32] = []
        for c in input where !appendDecomposition(of: c, to: &out) { out.append(c) }
        // The canonical order: a stable sort of each run of marks by ccc (insertion sort; runs are short).
        var i = 1
        while i < out.count {
            let c = ccc(out[i])
            var j = i
            while c != 0, j > 0, ccc(out[j - 1]) > c { out.swapAt(j, j - 1); j -= 1 }
            i += 1
        }
        return out
    }
}

// The grapheme cluster boundaries of a text (ICU4C's search uses its character break iterator), with its scalars: found
// as far into the text as a match needs, from its first candidate match on.
// A class, made once for each search call (the project's rule: a struct with arrays gets copy code; the code review of
// 2026-11-29).
package final class TextBoundaries {
    package init() {}
    private(set) var scalars: [UInt32] = []
    private var marks: [Bool] = []
    private var characters: String.Index?
    private var complete = false

    /// Finds the boundaries up to the scalar offset (and the boundary at the end of its grapheme cluster).
    func prepare(_ text: String, through offset: Int) {
        if characters == nil { characters = text.startIndex }
        while !complete && marks.count <= offset {
            guard let index = characters, index < text.endIndex else {
                complete = true
                marks.append(true)  // the end of the text
                return
            }
            let next = text.index(after: index)
            var first = true
            for scalar in text.unicodeScalars[index..<next] {
                scalars.append(scalar.value)
                marks.append(first)
                first = false
            }
            characters = next
        }
    }

    /// ICU4C's isBreakBoundary (after prepare through the offset).
    func isBoundary(_ offset: Int, in text: String) -> Bool {
        guard offset >= 0 else { return false }
        prepare(text, through: offset)
        return offset < marks.count && marks[offset]
    }

    /// ICU4C's ubrk_following: the first boundary after the offset; -1 when there is none.
    func following(_ offset: Int, in text: String) -> Int {
        var next = max(offset + 1, 0)
        while true {
            prepare(text, through: next)
            if next >= marks.count { return -1 }
            if marks[next] { return next }
            next += 1
        }
    }

    /// The scalar at the offset.
    func scalar(_ offset: Int, in text: String) -> UInt32 {
        prepare(text, through: offset)
        return scalars[offset]
    }
}

// The search functions of the collator (icu4s: from RootCollator.swift of the user's branch, decision 129; the matching of
// ICU4C's usearch, decision 169).
extension RootCollator {
    /// The first match at or after the scalar offset `from`, or the last match: scalar offsets (see CollationSearch.match).
    package func match(
        _ pattern: String, in text: String, from: Int = 0, backwards: Bool = false, options: CollationOptions,
        boundaries: TextBoundaries
    ) -> Range<Int>? {
        let scratch = takeScratch()
        defer { giveScratch(scratch) }
        let searcher = CollationSearch(storage: storage, options: options, variableTopValue: variableTopValue(options))
        return searcher.match(pattern, in: text, from: from, backwards: backwards, scratch: scratch, boundaries: boundaries)
    }

    /// Searches for `pattern` in `text`. Returns the range of the first match, or nil if not found.
    package func search(for pattern: String, in text: String, options: CollationOptions) -> Range<String.Index>? {
        if pattern.isEmpty { return text.startIndex..<text.startIndex }
        let boundaries = TextBoundaries()
        return match(pattern, in: text, options: options, boundaries: boundaries).map { text.scalarRange($0) }
    }

    /// Searches backwards for `pattern` in `text`. Returns the range of the last match, or nil if not found.
    package func searchBackwards(for pattern: String, in text: String, options: CollationOptions) -> Range<String.Index>? {
        if pattern.isEmpty { return text.startIndex..<text.startIndex }
        let boundaries = TextBoundaries()
        return match(pattern, in: text, backwards: true, options: options, boundaries: boundaries).map { text.scalarRange($0) }
    }

    /// Returns true if `text` contains `pattern` at the given collation strength.
    package func contains(pattern: String, in text: String, options: CollationOptions) -> Bool {
        // Reuse the thread-local scratch iterator across calls — searching one pattern over many strings (the localizedStandardContains case) then allocates no per-call CEIterator or CE buffer.
        let scratch = takeScratch()
        defer { giveScratch(scratch) }
        let searcher = CollationSearch(storage: storage, options: options, variableTopValue: variableTopValue(options))
        return searcher.contains(pattern: pattern, in: text, scratch: scratch)
    }
}

extension String {
    /// The range of the scalar offsets.
    func scalarRange(_ range: Range<Int>) -> Range<String.Index> {
        let scalars = unicodeScalars
        let lower = scalars.index(scalars.startIndex, offsetBy: range.lowerBound)
        return lower..<scalars.index(lower, offsetBy: range.count)
    }
}

// The public API (decision 169): a collator finds a text in another by its equality ("muller" finds "Müller" at primary
// strength), as ICU4C's usearch with its default attributes. In this module, so that an app that only compares does not
// carry the search.

extension Collator {
    /// The first place where the pattern is in the text by this collator's equality (ICU4C's usearch_first); nil when
    /// it is not there. An empty pattern is found at the start.
    public func firstRange(of pattern: String, in text: String) -> Range<String.Index>? {
        engine.search(for: pattern, in: text, options: options)
    }

    /// The last place where the pattern is in the text (ICU4C's usearch_last).
    public func lastRange(of pattern: String, in text: String) -> Range<String.Index>? {
        engine.searchBackwards(for: pattern, in: text, options: options)
    }

    /// True when the pattern is in the text by this collator's equality.
    public func contains(_ pattern: String, in text: String) -> Bool {
        engine.contains(pattern: pattern, in: text, options: options)
    }

    /// Every place where the pattern is in the text, from the start, each after the end of the one before (no overlap:
    /// ICU4C's usearch_first and usearch_next). An empty pattern gives none.
    public func ranges(of pattern: String, in text: String) -> [Range<String.Index>] {
        guard !pattern.isEmpty else { return [] }
        var result: [Range<Int>] = []
        let boundaries = TextBoundaries()
        var from = 0
        while let found = engine.match(pattern, in: text, from: from, options: options, boundaries: boundaries) {
            result.append(found)
            // The next search starts at the end of this match (a match of length 0, of a pattern of ignorable
            // characters only: at the next scalar).
            from = found.isEmpty ? found.lowerBound + 1 : found.upperBound
        }
        return result.map { text.scalarRange($0) }
    }
}

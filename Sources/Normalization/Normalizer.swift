// The 4 normalization forms of Unicode (UAX #15): NFD and NFKD decompose, NFC and NFKC decompose and compose again.
// As ICU4X's DecomposingNormalizer and ComposingNormalizer; checked with Unicode's NormalizationTest.txt and against ICU4C's
// Normalizer2. The decomposition is the NFD iterator of the user's collation branch (NFDIterator.swift). Decision 125;
// the public API is a draft for the user's review (Docs: "New components 2026-11-20").

import Core

/// The result of a quick check (UAX #15's quick check; ICU4C's UNormalizationCheckResult): `yes` and `no` are
/// certain; `maybe` means that only normalizing the text tells (a character that may compose with the one before it).
public enum QuickCheckResult: Sendable, Hashable {
    /// The text is in the form.
    case yes
    /// The text is not in the form.
    case no
    /// Only normalizing the text tells.
    case maybe
}

/// Writes text in NFD or NFKD: every character decomposed, the combining marks in canonical order.
/// ICU4X's DecomposingNormalizer.
public struct DecomposingNormalizer: Sendable {
    @usableFromInline package let data: NormalizationData
    @usableFromInline let compat: CompatibilityData?

    package init(data: NormalizationData, compat: CompatibilityData?) {
        (self.data, self.compat) = (data, compat)
    }

    /// The text in the normalization form.
    public func normalize(_ text: String) -> String {
        // A text the quick check says is in the form already is the result (ICU4C's normalize copies such a text too).
        if checkText(text) == .yes { return text }
        return string(fromScalars: decomposed(text))
    }

    /// The scalars of a text in this form: each character's full decomposition (for NFKD the compatibility one where it
    /// has one), and each run of combining marks in canonical order, a stable sort by class (UAX #15). Written straight
    /// into one array, each mark moved back past the marks of a higher class, as ICU4C's ReorderingBuffer (S2,
    /// 2026-11-24: the NFD iterator, made for the collation's compares, made and freed four arrays for each text).
    func decomposed(_ text: String) -> [UInt32] {
        var out: [UInt32] = []
        out.reserveCapacity(text.utf8.count)
        for scalar in text.unicodeScalars {
            let c = scalar.value
            // The conjoining jamo of Hangul (U+1100...U+11FF): class 0, no decomposition (canonical or compatibility), no
            // lookup (S2, 2026-11-25: the lookups were a fifth of NFC of decomposed Korean).
            if c >= 0x1100 && c <= 0x11FF { out.append(c); continue }
            let start = out.count
            if let compat, compat.has(c) {
                _ = compat.appendDecomposition(of: c, to: &out)
            } else {
                // One lookup gives the decomposition and the class (S2, 2026-11-24: up to 3 lookups of it).
                let value = c < 0xC0 ? 0 : data.value(c)
                if (value >> 16) & 7 != 0 {
                    _ = data.appendDecomposition(of: c, to: &out)
                } else {
                    out.append(c)
                    // No decomposition: class 0 needs no order; a mark moves back past those of a higher class.
                    let markClass = c < 0x300 ? 0 : UInt8(truncatingIfNeeded: value)
                    if markClass != 0 { moveBack(&out, start, markClass) }
                    continue
                }
            }
            for k in start..<out.count {
                let markClass = data.ccc(out[k])
                if markClass != 0 { moveBack(&out, k, markClass) }
            }
        }
        return out
    }

    /// Moves the mark at `k` back past the marks before it of a higher class (a stable sort by class).
    @inline(__always)
    private func moveBack(_ out: inout [UInt32], _ k: Int, _ markClass: UInt8) {
        let mark = out[k]
        var j = k
        while j > 0 && data.ccc(out[j - 1]) > markClass {
            out[j] = out[j - 1]
            j -= 1
        }
        out[j] = mark
    }

    /// True when the text is in the normalization form already: the quick check, which is certain for NFD and NFKD.
    // Emitted into the app that calls it, as quickCheck: an app that only normalizes does not carry the check (decision 170).
    @_alwaysEmitIntoClient
    public func isNormalized(_ text: String) -> Bool {
        checkText(text) == .yes
    }

    /// The quick check of UAX #15 (ICU4C's unorm2_quickCheck): `no` when a character has a decomposition or the marks are
    /// not in canonical order, else `yes`. Never `maybe` for these forms.
    @_alwaysEmitIntoClient
    public func quickCheck(_ text: String) -> QuickCheckResult {
        checkText(text)
    }

    @_alwaysEmitIntoClient
    func checkText(_ text: String) -> QuickCheckResult {
        var lastClass: UInt8 = 0
        for scalar in text.unicodeScalars {
            let c = scalar.value
            // Below U+00A0 nothing decomposes (and from U+00A0 on, a few have a compatibility decomposition).
            if c < 0xA0 { lastClass = 0; continue }
            let (ccc, decomposes, _) = data.cccAndDecomposition(c)
            if ccc != 0 && lastClass > ccc { return .no }
            if decomposes || (compat?.hasDecomposition(c) ?? false) { return .no }
            lastClass = ccc
        }
        return .yes
    }
}

/// Writes text in NFC or NFKC: decomposed, then composed again where Unicode composes. ICU4X's ComposingNormalizer.
public struct ComposingNormalizer: Sendable {
    @usableFromInline package let decomposing: DecomposingNormalizer
    let compositions: Compositions
    @usableFromInline let quickChecks: NFCQuickCheck
    // Decision 171.
    /// FCC: a mark composes only with the character right before it (ICU4C's UNORM2_COMPOSE_CONTIGUOUS).
    @usableFromInline let contiguous: Bool

    package init(data: NormalizationData, compat: CompatibilityData?, compositions: Compositions, quickChecks: NFCQuickCheck,
                 contiguous: Bool = false) {
        decomposing = DecomposingNormalizer(data: data, compat: compat)
        self.compositions = compositions
        self.quickChecks = quickChecks
        self.contiguous = contiguous
    }

    /// The same form with contiguous composition only: FCC from NFC.
    @usableFromInline
    package func withContiguousComposition() -> ComposingNormalizer {
        ComposingNormalizer(data: decomposing.data, compat: decomposing.compat, compositions: compositions, quickChecks: quickChecks,
                            contiguous: true)
    }

    /// The text in the normalization form.
    public func normalize(_ text: String) -> String {
        // A text the quick check says is in the form already is the result (ICU4C's normalize copies such a text too).
        if checkText(text, stopAtMaybe: true) == .yes { return text }
        return string(fromScalars: composed(text))
    }

    /// True when the text is in the normalization form already: the quick check, and when it says `maybe`, the
    /// normalization.
    // Emitted into the app that calls it, as quickCheck: an app that only normalizes does not carry the check (decision 170).
    @_alwaysEmitIntoClient
    public func isNormalized(_ text: String) -> Bool {
        switch checkText(text) {
        case .yes: return true
        case .no: return false
        case .maybe: return isNormalizedByComposing(text)
        }
    }

    /// The quick check of UAX #15 (ICU4C's unorm2_quickCheck): `no` when a character never stays in this form (it
    /// decomposes and does not compose again; for NFKC, it has a compatibility decomposition) or the marks are not in
    /// canonical order, `maybe` when a character may compose with the one before it (NFC_QC=Maybe), else `yes`.
    @_alwaysEmitIntoClient
    public func quickCheck(_ text: String) -> QuickCheckResult {
        checkText(text)
    }

    @_alwaysEmitIntoClient
    /// `stopAtMaybe`: `maybe` at the first Maybe (for `normalize`, which only asks whether the text is all Yes: the
    /// rest of the text need not be read; S2, 2026-11-24).
    func checkText(_ text: String, stopAtMaybe: Bool = false) -> QuickCheckResult {
        checkScalars(text.unicodeScalars, stopAtMaybe: stopAtMaybe)
    }

    /// `checkText` of code points (for IDNA, which has a label's code points: S2, 2026-11-24).
    @_alwaysEmitIntoClient
    package func checkScalars<Scalars: Sequence>(_ scalars: Scalars, stopAtMaybe: Bool = false) -> QuickCheckResult where Scalars.Element: CodePointValue {
        let data = decomposing.data
        var lastClass: UInt8 = 0
        // FCC: the trail ccc of the character before, when its own ccc is 0 (a mark below it does not compose with it).
        var lastTrail: UInt8 = 0
        var result = QuickCheckResult.yes
        for element in scalars {
            let c = element.codePoint
            // Below U+0300 every code point stays in NFC (no mark; the letters with a decomposition compose again), and in
            // NFKC but the few with a compatibility decomposition.
            if c < 0x300 {
                if c >= 0xA0, decomposing.compat?.hasDecomposition(c) ?? false { return .no }
                lastClass = 0
                if contiguous { lastTrail = data.fcd(c).trail }
                continue
            }
            // A Hangul syllable stays in NFC and NFKC, and never composes with the one before it.
            if c >= 0xAC00 && c <= 0xD7A3 { lastClass = 0; lastTrail = 0; continue }
            let (ccc, decomposes, maybe) = data.cccAndDecomposition(c)
            if ccc != 0 && lastClass > ccc { return .no }
            // FCC (ICU4C's composeQuickCheck with onlyContiguous): out of order with the trail of the character before.
            if contiguous && ccc != 0 && lastTrail > ccc { return .no }
            lastClass = ccc
            if contiguous { lastTrail = ccc == 0 ? data.fcd(c).trail : 0 }
            if decomposing.compat?.hasDecomposition(c) ?? false { return .no }
            // NFC_QC of the data: No (a decomposition that does not compose back), Maybe (may compose with the one before).
            if decomposes && quickChecks.isNo(c) { return .no }
            if maybe {
                if stopAtMaybe { return .maybe }
                result = .maybe
            }
        }
        return result
    }

    /// isNormalized by normalizing (also for the comparison of speed in icu4s-verify).
    @usableFromInline
    package func isNormalizedByComposing(_ text: String) -> Bool {
        let result = composed(text)
        var given = text.unicodeScalars.makeIterator()
        for c in result { if given.next()?.value != c { return false } }
        return given.next() == nil
    }

    /// The canonical composition of the decomposed text (the reference algorithm of UAX #15): a mark composes with the
    /// last starter when nothing between them blocks it (a mark of the same or a higher combining class).
    func composed(_ text: String) -> [UInt32] {
        // Composed in place: the scalars kept are written over the decomposed ones, never ahead of the one read.
        var result = decomposing.decomposed(text)
        // In the array's buffer: no check of uniqueness at each write (S2, 2026-11-25).
        let kept = result.withUnsafeMutableBufferPointer { result -> Int in
        var kept = 0
        // The last starter, and the class of the last scalar kept after it (0: the starter itself; -1: none yet).
        var starter = -1
        var lastClass = -1
        for index in result.indices {
            let c = result[index]
            // The conjoining jamo of Hangul have class 0 (no lookup). One lookup gives the class and NFC_QC=Maybe (bit 31;
            // overnight T2: Maybe was a search of a list).
            let value = c < 0x300 || (c >= 0x1100 && c <= 0x11FF) ? 0 : decomposing.data.value(c)
            let chClass = Int(UInt8(truncatingIfNeeded: value))
            // Only a character that may combine with the one before (NFC_QC=Maybe, all from U+0300; the same set for
            // NFKC) is ever the second of a composite: the others skip the search (S2, 2026-11-24; a test checks that
            // every second of the data's composites is Maybe).
            // The vowels and trailing consonants of Hangul (all Maybe) by their ranges, before the search of the Maybe list.
            if starter >= 0, lastClass < chClass || lastClass == 0, c >= 0x300,
               (c >= 0x1161 && c <= 0x1175) || (c >= 0x11A8 && c <= 0x11C2) || value >> 31 != 0,
               let composite = compositions.composite(result[starter], c) {
                result[starter] = composite
                continue
            }
            if chClass == 0 {
                starter = kept
            } else if contiguous {
                // FCC: a mark that stays blocks the starter (ICU4C's recompose with onlyContiguous).
                starter = -1
            }
            lastClass = chClass
            result[kept] = c
            kept += 1
        }
        return kept
        }
        result.removeLast(result.count - kept)
        return result
    }
}

// Decision 171.
/// Writes text in FCD: "fast C or D", a text that canonical closure does not need to decompose; the
/// pieces that are out of canonical order are decomposed and put in order, the rest stays as it is. ICU4C's
/// Normalizer2 with UNORM2_FCD (makeFCD). Not a normalization form: two canonically equivalent texts can have different
/// FCD texts. ICU4X has none.
public struct FCDNormalizer: Sendable {
    @usableFromInline let decomposing: DecomposingNormalizer

    @usableFromInline
    package init(decomposing: DecomposingNormalizer) { self.decomposing = decomposing }

    // The bodies are emitted into the app that calls them: an app that only uses NFC does not carry FCD.

    /// The text in FCD: ICU4C's makeFCD.
    @_alwaysEmitIntoClient
    public func normalize(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        var out: [Unicode.Scalar] = []
        out.reserveCapacity(scalars.count)
        // The last FCD boundary in the text: before a character with lead ccc 0 whose trail ccc is above 1, else after it;
        // after a mark in order whose trail ccc is at most 1. The output ends with the text from the boundary, unchanged
        // (a decomposed piece ends at a boundary).
        var boundary = 0
        var lastTrail: UInt8 = 0
        var i = 0
        while i < scalars.count {
            let (lead, trail) = decomposing.data.fcd(scalars[i].value)
            if lead == 0 {
                boundary = trail > 1 ? i : i + 1
            } else if lastTrail <= lead {
                if trail <= 1 { boundary = i + 1 }
            } else {
                // Out of order: decompose and put in order from the boundary to the next character with lead ccc 0.
                var end = i + 1
                while end < scalars.count && decomposing.data.fcd(scalars[end].value).lead != 0 { end += 1 }
                out.removeLast(i - boundary)
                var piece = String.UnicodeScalarView()
                piece.append(contentsOf: scalars[boundary..<end])
                out.append(contentsOf: decomposing.normalize(String(piece)).unicodeScalars)
                boundary = end
                lastTrail = 0
                i = end
                continue
            }
            out.append(scalars[i])
            lastTrail = trail
            i += 1
        }
        var result = String.UnicodeScalarView()
        result.append(contentsOf: out)
        return String(result)
    }

    /// True when the text is in FCD: no character starts with a mark of a lower class than the end of the one before.
    @_alwaysEmitIntoClient
    public func isNormalized(_ text: String) -> Bool { quickCheck(text) == .yes }

    /// The quick check of FCD (ICU4C's FCDNormalizer2): `yes` or `no`, never `maybe`.
    @_alwaysEmitIntoClient
    public func quickCheck(_ text: String) -> QuickCheckResult {
        var lastTrail: UInt8 = 0
        for scalar in text.unicodeScalars {
            let (lead, trail) = decomposing.data.fcd(scalar.value)
            if lead != 0 && lastTrail > lead { return .no }
            lastTrail = trail
        }
        return .yes
    }
}

extension CanonicalNormalization {
    // Decision 171.
    /// FCD.
    @_alwaysEmitIntoClient
    @usableFromInline
    package func fcdNormalizer() -> FCDNormalizer {
        FCDNormalizer(decomposing: decomposingNormalizer())
    }

    // Decision 171.
    /// FCC: NFC with contiguous composition only.
    @_alwaysEmitIntoClient
    @usableFromInline
    package func contiguousComposingNormalizer() -> ComposingNormalizer {
        composingNormalizer().withContiguousComposition()
    }

    /// NFC.
    @usableFromInline
    package func composingNormalizer() -> ComposingNormalizer {
        ComposingNormalizer(data: data, compat: nil, compositions: compositions, quickChecks: quickCheck)
    }

    /// NFD.
    @usableFromInline
    package func decomposingNormalizer() -> DecomposingNormalizer {
        DecomposingNormalizer(data: data, compat: nil)
    }
}

extension CompatibilityNormalization {
    /// NFKC.
    @usableFromInline
    package func composingNormalizer() -> ComposingNormalizer {
        ComposingNormalizer(data: data, compat: compatibility, compositions: compositions, quickChecks: quickCheck)
    }

    /// NFKD.
    @usableFromInline
    package func decomposingNormalizer() -> DecomposingNormalizer {
        DecomposingNormalizer(data: data, compat: compatibility)
    }
}

extension ComposingNormalizer {
    // One form each (decision 112): the data tool sees which forms the app uses, so an app with only NFC does not get
    // the compatibility data.

    /// NFC: canonical decomposition, then canonical composition.
    @_alwaysEmitIntoClient
    public static func nfc() -> ComposingNormalizer { CanonicalNormalization.table.composingNormalizer() }

    /// NFKC: compatibility decomposition, then canonical composition.
    @_alwaysEmitIntoClient
    public static func nfkc() -> ComposingNormalizer { CompatibilityNormalization.tables.composingNormalizer() }

    // Decision 171.
    /// FCC: canonical decomposition, then canonical composition of a mark only with the character right
    /// before it. ICU4C's Normalizer2 "nfc" with UNORM2_COMPOSE_CONTIGUOUS.
    @_alwaysEmitIntoClient
    public static func fcc() -> ComposingNormalizer { CanonicalNormalization.table.contiguousComposingNormalizer() }
}

extension FCDNormalizer {
    // Decision 171.
    /// FCD.
    @_alwaysEmitIntoClient
    public static func fcd() -> FCDNormalizer { CanonicalNormalization.table.fcdNormalizer() }
}

extension DecomposingNormalizer {
    /// NFD: canonical decomposition.
    @_alwaysEmitIntoClient
    public static func nfd() -> DecomposingNormalizer { CanonicalNormalization.table.decomposingNormalizer() }

    /// NFKD: compatibility decomposition.
    @_alwaysEmitIntoClient
    public static func nfkd() -> DecomposingNormalizer { CompatibilityNormalization.tables.decomposingNormalizer() }
}

/// A scalar or a code point, for the quick check of a String's scalars and of an array of code points (S2, 2026-11-24).
@usableFromInline
package protocol CodePointValue {
    var codePoint: UInt32 { get }
}

extension Unicode.Scalar: CodePointValue {
    @inlinable
    package var codePoint: UInt32 { value }
}

extension UInt32: CodePointValue {
    @inlinable
    package var codePoint: UInt32 { self }
}

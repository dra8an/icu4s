// The 4 normalization forms of Unicode (UAX #15): NFD and NFKD decompose, NFC and NFKC decompose and compose again.
// As ICU4X's DecomposingNormalizer and ComposingNormalizer; checked with Unicode's NormalizationTest.txt and against ICU4C's
// Normalizer2. The decomposition is the NFD iterator of the user's collation branch (NFDIterator.swift). Decision 125;
// the public API is a draft for the user's review (Docs: "New components 2026-11-20").

import Core

/// The result of a quick check (UAX #15's quick check; ICU4C's UNormalizationCheckResult): `yes` and `no` are
/// certain; `maybe` means that only normalizing the text tells (a character that may compose with the one before it).
public enum QuickCheckResult: Sendable, Hashable {
    case yes, no, maybe
}

/// Writes text in NFD or NFKD: every character decomposed, the combining marks in canonical order.
/// ICU4X's DecomposingNormalizer.
public struct DecomposingNormalizer: Sendable {
    @usableFromInline let data: NormalizationData
    @usableFromInline let compat: CompatibilityData?

    package init(data: NormalizationData, compat: CompatibilityData?) {
        (self.data, self.compat) = (data, compat)
    }

    /// The text in the normalization form.
    public func normalize(_ text: String) -> String {
        var iterator = NFDIterator(norm: data, compat: compat, scalars: text.unicodeScalars)
        var out = String.UnicodeScalarView()
        while let c = iterator.next() { out.append(Unicode.Scalar(c).unsafelyUnwrapped) }
        return String(out)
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
            let (ccc, decomposes) = data.cccAndDecomposition(c)
            if ccc != 0 && lastClass > ccc { return .no }
            if decomposes || (compat?.hasDecomposition(c) ?? false) { return .no }
            lastClass = ccc
        }
        return .yes
    }
}

/// Writes text in NFC or NFKC: decomposed, then composed again where Unicode composes. ICU4X's ComposingNormalizer.
public struct ComposingNormalizer: Sendable {
    @usableFromInline let decomposing: DecomposingNormalizer
    let compositions: Compositions
    @usableFromInline let quickChecks: NFCQuickCheck

    package init(data: NormalizationData, compat: CompatibilityData?, compositions: Compositions, quickChecks: NFCQuickCheck) {
        decomposing = DecomposingNormalizer(data: data, compat: compat)
        self.compositions = compositions
        self.quickChecks = quickChecks
    }

    /// The text in the normalization form.
    public func normalize(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for c in composed(text) { out.append(Unicode.Scalar(c).unsafelyUnwrapped) }
        return String(out)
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
    func checkText(_ text: String) -> QuickCheckResult {
        let data = decomposing.data
        var lastClass: UInt8 = 0
        var result = QuickCheckResult.yes
        for scalar in text.unicodeScalars {
            let c = scalar.value
            // Below U+0300 every code point stays in NFC (no mark; the letters with a decomposition compose again), and in
            // NFKC but the few with a compatibility decomposition.
            if c < 0x300 {
                if c >= 0xA0, decomposing.compat?.hasDecomposition(c) ?? false { return .no }
                lastClass = 0
                continue
            }
            // A Hangul syllable stays in NFC and NFKC, and never composes with the one before it.
            if c >= 0xAC00 && c <= 0xD7A3 { lastClass = 0; continue }
            let (ccc, decomposes) = data.cccAndDecomposition(c)
            if ccc != 0 && lastClass > ccc { return .no }
            lastClass = ccc
            if decomposing.compat?.hasDecomposition(c) ?? false { return .no }
            // NFC_QC of the data: No (a decomposition that does not compose back), Maybe (may compose with the one before).
            if decomposes && quickChecks.isNo(c) { return .no }
            if quickChecks.isMaybe(c) { result = .maybe }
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
        var iterator = NFDIterator(norm: decomposing.data, compat: decomposing.compat, scalars: text.unicodeScalars)
        var result: [UInt32] = []
        // The last starter, and the class of the last scalar kept after it (0: the starter itself; -1: none yet).
        var starter = -1
        var lastClass = -1
        while let c = iterator.next() {
            let chClass = Int(decomposing.data.ccc(c))
            if starter >= 0, lastClass < chClass || lastClass == 0, let composite = compositions.composite(result[starter], c) {
                result[starter] = composite
                continue
            }
            if chClass == 0 { starter = result.count }
            lastClass = chClass
            result.append(c)
        }
        return result
    }
}

extension CanonicalNormalization {
    /// NFC.
    public func composingNormalizer() -> ComposingNormalizer {
        ComposingNormalizer(data: data, compat: nil, compositions: compositions, quickChecks: quickCheck)
    }

    /// NFD.
    public func decomposingNormalizer() -> DecomposingNormalizer {
        DecomposingNormalizer(data: data, compat: nil)
    }
}

extension CompatibilityNormalization {
    /// NFKC.
    public func composingNormalizer() -> ComposingNormalizer {
        ComposingNormalizer(data: data, compat: compatibility, compositions: compositions, quickChecks: quickCheck)
    }

    /// NFKD.
    public func decomposingNormalizer() -> DecomposingNormalizer {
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
}

extension DecomposingNormalizer {
    /// NFD: canonical decomposition.
    @_alwaysEmitIntoClient
    public static func nfd() -> DecomposingNormalizer { CanonicalNormalization.table.decomposingNormalizer() }

    /// NFKD: compatibility decomposition.
    @_alwaysEmitIntoClient
    public static func nfkd() -> DecomposingNormalizer { CompatibilityNormalization.tables.decomposingNormalizer() }
}

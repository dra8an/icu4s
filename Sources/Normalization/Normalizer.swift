// The 4 normalization forms of Unicode (UAX #15): NFD and NFKD decompose, NFC and NFKC decompose and compose again.
// As ICU4X's DecomposingNormalizer and ComposingNormalizer; checked with Unicode's NormalizationTest.txt and against ICU4C's
// Normalizer2. The decomposition is the NFD iterator of the user's collation branch (NFDIterator.swift). Decision 125;
// the public API is a draft for the user's review (Docs: "New components 2026-11-20").

import Core

/// Writes text in NFD or NFKD: every character decomposed, the combining marks in canonical order.
/// ICU4X's DecomposingNormalizer.
public struct DecomposingNormalizer: Sendable {
    let data: NormalizationData
    let compat: CompatibilityData?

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

    /// True when the text is in the normalization form already.
    public func isNormalized(_ text: String) -> Bool {
        var iterator = NFDIterator(norm: data, compat: compat, scalars: text.unicodeScalars)
        var given = text.unicodeScalars.makeIterator()
        while let c = iterator.next() { if given.next()?.value != c { return false } }
        return given.next() == nil
    }
}

/// Writes text in NFC or NFKC: decomposed, then composed again where Unicode composes. ICU4X's ComposingNormalizer.
public struct ComposingNormalizer: Sendable {
    let decomposing: DecomposingNormalizer
    let compositions: Compositions

    package init(data: NormalizationData, compat: CompatibilityData?, compositions: Compositions) {
        decomposing = DecomposingNormalizer(data: data, compat: compat)
        self.compositions = compositions
    }

    /// The text in the normalization form.
    public func normalize(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for c in composed(text) { out.append(Unicode.Scalar(c).unsafelyUnwrapped) }
        return String(out)
    }

    /// True when the text is in the normalization form already.
    public func isNormalized(_ text: String) -> Bool {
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
        ComposingNormalizer(data: data, compat: nil, compositions: compositions)
    }

    /// NFD.
    public func decomposingNormalizer() -> DecomposingNormalizer {
        DecomposingNormalizer(data: data, compat: nil)
    }
}

extension CompatibilityNormalization {
    /// NFKC.
    public func composingNormalizer() -> ComposingNormalizer {
        ComposingNormalizer(data: data, compat: compatibility, compositions: compositions)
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

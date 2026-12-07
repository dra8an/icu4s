// The affix patterns that the parser reads (patternInfoToStringBuilder of ICU4C, with the currency signs left out when
// the currency can be written without a symbol). The sign's choice is the formatter's (`affixSource`).

import Numbers

extension NumberPattern {
    /// The affix pattern of a sign: the formatter's subpattern and sign, with "+" for "-" where the sign display asks for
    /// it (ICU4C replaces every "-" of the pattern there, quoted or not), without "¤" when `dropCurrencySigns`.
    func affixPattern(prefix isPrefix: Bool, _ sign: SignType, dropCurrencySigns: Bool) -> String {
        let (raw, plusReplacesMinus) = affixSource(prefix: isPrefix, sign, approximately: false)
        var out = ""
        for scalar in raw.unicodeScalars {
            if dropCurrencySigns && scalar == "\u{A4}" { continue }
            out.unicodeScalars.append(plusReplacesMinus && scalar == "-" ? "+" : scalar)
        }
        return out
    }
}

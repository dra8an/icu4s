// The text helpers of the parsers (overnight T21, T22): ICU4C's StringSegment on UTF-16 code units, simple case
// folding, decimal digits. A module of their own, shared by the number and the date parsers.

/// The text helpers of ICU4C's StringSegment, on UTF-16 code units, with case folding (the parse is not case
/// sensitive, ICU4C's default).
package enum ParseText {
    package static func codePointLength(_ text: [UInt16], _ at: Int) -> Int {
        at + 1 < text.count && UTF16.isLeadSurrogate(text[at]) && UTF16.isTrailSurrogate(text[at + 1]) ? 2 : 1
    }

    package static func firstCodePoint(_ text: [UInt16]) -> UInt32 {
        guard let first = text.first else { return 0 }
        if text.count > 1 && UTF16.isLeadSurrogate(first) && UTF16.isTrailSurrogate(text[1]) {
            return 0x10000 + ((UInt32(first) - 0xD800) << 10) + (UInt32(text[1]) - 0xDC00)
        }
        return UInt32(first)
    }

    /// u_digit(c, 10) for a decimal digit of Unicode (general category Nd), else -1.
    package static func decimalDigit(_ c: UInt32) -> Int {
        if c >= 0x30 && c <= 0x39 { return Int(c - 0x30) }
        if c < 0x660 { return -1 }    // no decimal digit of Unicode below the Arabic-Indic ones
        guard let scalar = Unicode.Scalar(c), scalar.properties.generalCategory == .decimalNumber,
              let value = scalar.properties.numericValue else { return -1 }
        return Int(value)
    }

    /// u_foldCase(c, U_FOLD_CASE_DEFAULT): the standard library's lowercase mapping when it is one code point, and the
    /// simple case foldings that it does not give (CaseFolding.txt of Unicode 16, status C and S, where they differ
    /// from the lowercase mapping). Decided alone (QUESTIONS.md, T21): the CaseMapping product would bring its data
    /// into every parsing app.
    package static func fold(_ c: UInt32) -> UInt32 {
        if c < 0x80 { return c >= 0x41 && c <= 0x5A ? c + 0x20 : c }
        // Blocks with no letter case (Hebrew to Myanmar; CJK to Yi; Hangul): as they are, with no lookup.
        if (0x0590..<0x10A0).contains(c) || (0x3000..<0xA640).contains(c) || (0xAC00..<0xD800).contains(c) { return c }
        var low = 0, high = foldRuns.count
        while low < high {
            let middle = (low + high) / 2
            if foldRuns[middle].last < c { low = middle + 1 } else { high = middle }
        }
        if low < foldRuns.count && foldRuns[low].first <= c { return UInt32(Int64(c) + Int64(foldRuns[low].delta)) }
        guard let scalar = Unicode.Scalar(c) else { return c }
        let lower = scalar.properties.lowercaseMapping.unicodeScalars
        return lower.count == 1 ? lower.first!.value : c
    }

    package static func equalFolded(_ a: UInt32, _ b: UInt32) -> Bool { a == b || fold(a) == fold(b) }

    /// The code points whose simple case folding (CaseFolding.txt of ICU4C 80, Unicode 18) is not the standard library's
    /// lowercase mapping, in runs with the same difference: (first, last, folded minus the code point). Made from the
    /// file and the standard library of 2026-12-06 (the Cherokee capitals fold to themselves: their small letters fold
    /// to them).
    package static let foldRuns: [(first: UInt32, last: UInt32, delta: Int32)] = [
        (0x00B5, 0x00B5, 775),
        (0x017F, 0x017F, -268),
        (0x0345, 0x0345, 116),
        (0x03C2, 0x03C2, 1),
        (0x03D0, 0x03D0, -30),
        (0x03D1, 0x03D1, -25),
        (0x03D5, 0x03D5, -15),
        (0x03D6, 0x03D6, -22),
        (0x03F0, 0x03F0, -54),
        (0x03F1, 0x03F1, -48),
        (0x03F5, 0x03F5, -64),
        (0x13A0, 0x13F5, 0),
        (0x13F8, 0x13FD, -8),
        (0x1C80, 0x1C80, -6222),
        (0x1C81, 0x1C81, -6221),
        (0x1C82, 0x1C82, -6212),
        (0x1C83, 0x1C84, -6210),
        (0x1C85, 0x1C85, -6211),
        (0x1C86, 0x1C86, -6204),
        (0x1C87, 0x1C87, -6180),
        (0x1C88, 0x1C88, 35267),
        (0x1E9B, 0x1E9B, -58),
        (0x1FBE, 0x1FBE, -7173),
        (0x1FD3, 0x1FD3, -7235),
        (0x1FE3, 0x1FE3, -7219),
        (0xA7DD, 0xA7DD, -42342),
        (0xA7E2, 0xA7E2, -42342),
        (0xAB6C, 0xAB6D, -33),
        (0xAB70, 0xABBF, -38864),
        (0xFB05, 0xFB05, 1),
        (0x1DF40, 0x1DF40, 1),
        (0x1DF48, 0x1DF48, 1),
        (0x1DF4A, 0x1DF4A, 1),
        (0x1DF4D, 0x1DF4D, 1),
        (0x1DF51, 0x1DF51, 1),
        (0x1DF68, 0x1DF68, 1),
        (0x1DF6A, 0x1DF6A, 1),
        (0x1DF6C, 0x1DF6C, 1),
        (0x1DF6E, 0x1DF6E, 1),
        (0x1DF72, 0x1DF72, 1),
        (0x1DF74, 0x1DF74, 1),
        (0x1DF76, 0x1DF76, 1),
        (0x1DF78, 0x1DF78, 1),
        (0x1DF7A, 0x1DF7A, 1),
        (0x1DF7C, 0x1DF7C, 1),
        (0x1DF7E, 0x1DF7E, 1),
        (0x1DF95, 0x1DF95, -122550),
    ]
}


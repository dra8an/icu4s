// Helpers of transliteration, ported from ICU4C 80 (decision 142): positions in a text, Pattern_White_Space, ICU4C's
// u_unescapeAt (common/ustring.cpp) and the parsers of ICU_Utility (common/util.cpp, util_props.cpp). The texts are
// arrays of code points: ICU4C counts in UTF-16 code units, which gives the same results for well-formed text.

import Core

/// The positions while transliterating (ICU4C's UTransPosition), in code points of the text.
struct Position {
    var contextStart: Int
    var contextLimit: Int
    var start: Int
    var limit: Int
}

enum Chars {
    /// PatternProps::isWhiteSpace.
    static func isWhiteSpace(_ c: UInt32) -> Bool {
        (0x09...0x0D).contains(c) || c == 0x20 || c == 0x85 || c == 0x200E || c == 0x200F || c == 0x2028 || c == 0x2029
    }

    /// ICU_Utility::skipWhitespace.
    static func skipWhiteSpace(_ text: [UInt32], _ at: inout Int) {
        while at < text.count && isWhiteSpace(text[at]) { at += 1 }
    }

    /// ICU_Utility::parseChar: skips white space, then the character, or nothing.
    static func parseChar(_ text: [UInt32], _ at: inout Int, _ c: UInt32) -> Bool {
        let start = at
        skipWhiteSpace(text, &at)
        if at == text.count || text[at] != c {
            at = start
            return false
        }
        at += 1
        return true
    }

    static func hexDigit(_ c: UInt32) -> Int? {
        switch c {
        case 0x30...0x39: return Int(c - 0x30)
        case 0x41...0x46: return Int(c - 0x41 + 10)
        case 0x61...0x66: return Int(c - 0x61 + 10)
        default: return nil
        }
    }

    /// ICU4C's u_unescapeAt: the escape after a backslash at `at` (moved past it); nil for a bad escape.
    static func unescape(_ text: [UInt32], _ at: inout Int, _ length: Int? = nil) -> UInt32? {
        let length = length ?? text.count
        let start = at
        guard at >= 0 && at < length else { return nil }
        var c = text[at]
        at += 1
        var minimum = 0, maximum = 0, bits = 4, n = 0, braces = false
        var result: UInt32 = 0
        switch c {
        case 0x75: (minimum, maximum) = (4, 4)
        case 0x55: (minimum, maximum) = (8, 8)
        case 0x78:
            minimum = 1
            if at < length && text[at] == 0x7B { at += 1; braces = true; maximum = 8 } else { maximum = 2 }
        default:
            if (0x30...0x37).contains(c) { (minimum, maximum, n, bits, result) = (1, 3, 1, 3, c - 0x30) }
        }
        if minimum != 0 {
            while at < length && n < maximum {
                c = text[at]
                let digit = bits == 3 ? ((0x30...0x37).contains(c) ? Int(c - 0x30) : nil) : hexDigit(c)
                guard let digit else { break }
                result = (result << UInt32(bits)) | UInt32(digit)
                at += 1
                n += 1
            }
            if n < minimum { at = start; return nil }
            if braces {
                if c != 0x7D { at = start; return nil }
                at += 1
            }
            if result >= 0x110000 { at = start; return nil }
            // A lead surrogate followed by an escaped trail surrogate is one code point.
            if at < length && (0xD800...0xDBFF).contains(result) {
                var ahead = at + 1
                var d = text[at]
                if d == 0x5C && ahead < length {
                    d = unescape(text, &ahead, min(ahead + 11, length)) ?? 0xFFFF_FFFF
                }
                if (0xDC00...0xDFFF).contains(d) {
                    at = ahead
                    result = 0x10000 + ((result - 0xD800) << 10) + (d - 0xDC00)
                }
            }
            return result
        }
        switch c {
        case 0x61: return 0x07
        case 0x62: return 0x08
        case 0x65: return 0x1B
        case 0x66: return 0x0C
        case 0x6E: return 0x0A
        case 0x72: return 0x0D
        case 0x74: return 0x09
        case 0x76: return 0x0B
        default: break
        }
        if c == 0x63 && at < length {
            let d = text[at]
            at += 1
            return 0x1F & d
        }
        return c
    }

    /// The code points of a string, and back: lone surrogates (from escapes) become U+FFFD, as ICU4C's toUTF8String.
    static func codePoints(_ text: String) -> [UInt32] { text.unicodeScalars.map(\.value) }

    @inline(never)
    static func string(_ values: [UInt32]) -> String {
        // The usual text, all valid scalars: its UTF-8 written in one pass (overnight T32: appended a scalar at a time).
        if !values.contains(where: { $0 & 0xFFFF_F800 == 0xD800 || $0 > 0x10FFFF }) { return Core.string(fromScalars: values) }
        var scalars = String.UnicodeScalarView()
        var i = 0
        while i < values.count {
            let c = values[i]
            if (0xD800...0xDBFF).contains(c), i + 1 < values.count, (0xDC00...0xDFFF).contains(values[i + 1]) {
                scalars.append(Unicode.Scalar(0x10000 + ((c - 0xD800) << 10) + (values[i + 1] - 0xDC00))!)
                i += 2
                continue
            }
            scalars.append(Unicode.Scalar(c) ?? "\u{FFFD}")
            i += 1
        }
        return String(scalars)
    }

    static func string(_ values: ArraySlice<UInt32>) -> String { string(Array(values)) }

    static func scalars(_ values: [UInt32]) -> [Unicode.Scalar] { values.map { Unicode.Scalar($0) ?? "\u{FFFD}" } }
}

/// ICU4C's UnicodeString::unescape: the escapes after backslashes; the empty string for a bad escape.
package func unescapedText(_ text: String) -> String {
    let values = Chars.codePoints(text)
    var out: [UInt32] = []
    var i = 0
    while i < values.count {
        let c = values[i]
        i += 1
        if c == 0x5C {
            guard let e = Chars.unescape(values, &i) else { return "" }
            out.append(e)
        } else {
            out.append(c)
        }
    }
    return Chars.string(out)
}

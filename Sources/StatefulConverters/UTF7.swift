// UTF-7 (RFC 2152; ICU4C: common/ucnv_u7.cpp). ASCII letters, digits and some signs are themselves; all else is
// UTF-16 in base64 between "+" and "-". "version=1" also writes the signs of the RFC's set O in base64.

import Converters
import TableConverters
/// The tables of ICU4C's UTF-7.
enum UTF7 {
    static let plus: UInt8 = 43, minus: UInt8 = 45

    /// A byte that UTF-7 can have: ASCII from the space to before the tilde, but not the backslash; CR, LF, TAB.
    static func isLegal(_ b: UInt8) -> Bool { (b >= 32 && b < 126 && b != 92) || b == 13 || b == 10 || b == 9 }

    static let toBase64: [UInt8] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)

    /// For a byte below 128: its base64 value; -1 a legal character that is not base64; -2 the minus sign; -3 not legal.
    static let fromBase64: [Int] = {
        var table = [Int](repeating: -1, count: 128)
        for b in 0..<128 where !isLegal(UInt8(b)) { table[b] = -3 }
        for (value, b) in toBase64.enumerated() { table[Int(b)] = value }
        table[Int(minus)] = -2
        return table
    }()

    /// The characters that are written as themselves: the sets D and O of the RFC, the space, CR, LF, TAB.
    /// `restricted`: without the set O.
    static func direct(restricted: Bool) -> [Bool] {
        var table = [Bool](repeating: false, count: 128)
        for b in Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'(),-./:? \r\n\t".utf8) { table[Int(b)] = true }
        if !restricted {
            for b in Array("!\"#$%&*;<=>@[]^_`{|}".utf8) { table[Int(b)] = true }
        }
        return table
    }
}

/// UTF-7 to Unicode.
struct UTF7ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    var inDirectMode = true
    /// In base64: -1 right after the "+", then the place in a group of 8 base64 characters (3 units of UTF-16).
    var base64Counter = 0
    var bits: UInt16 = 0

    mutating func reset() { (pending, inDirectMode, base64Counter, bits) = ([], true, 0, 0) }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        // The index of the start of the current character, -1 if it began in an earlier piece; the index of the next byte.
        var sourceIndex = pending.isEmpty ? position : -1
        var nextSourceIndex = position
        var error: ConversionError?
        modes: while true {
            if inDirectMode {
                pending = []
                while position < source.count {
                    let b = source[position]
                    position += 1
                    if !UTF7.isLegal(b) {
                        pending = [b]
                        error = .illegalCharacter
                        break modes
                    } else if b != UTF7.plus {
                        out.append(UInt16(b), sourceIndex)
                        sourceIndex += 1
                    } else {
                        sourceIndex += 1
                        nextSourceIndex = sourceIndex
                        (inDirectMode, pending, bits, base64Counter) = (false, [], 0, -1)
                        continue modes
                    }
                }
                break modes
            }
            while position < source.count {
                let b = source[position]
                position += 1
                pending.append(b)
                nextSourceIndex += 1
                let value = b >= 126 ? -3 : UTF7.fromBase64[Int(b)]
                if value == -3 || value == -1 {
                    // A character that is not base64 ends the base64 text.
                    inDirectMode = true
                    if base64Counter == -1 {
                        // "+" with no base64 after it: the "+" is the error, the character is read again.
                        position -= 1
                        pending = [UTF7.plus]
                        error = .illegalCharacter
                        break modes
                    } else if bits != 0 {
                        // Bits of a unit that is not complete: they are the error, the character is read again.
                        position -= 1
                        pending.removeLast()
                        error = .illegalCharacter
                        break modes
                    } else if value == -3 {
                        error = .illegalCharacter
                        break modes
                    }
                    position -= 1
                    sourceIndex = nextSourceIndex - 1
                    continue modes
                } else if value >= 0 {
                    let six = UInt16(value)
                    switch base64Counter {
                    case -1, 0:
                        (bits, base64Counter) = (six, 1)
                    case 1, 3, 4, 6:
                        bits = bits << 6 | six
                        base64Counter += 1
                    case 2:
                        out.append(bits << 4 | six >> 2, sourceIndex)
                        sourceIndex = nextSourceIndex - 1
                        (pending, bits, base64Counter) = ([b], six & 3, 3)
                    case 5:
                        out.append(bits << 2 | six >> 4, sourceIndex)
                        sourceIndex = nextSourceIndex - 1
                        (pending, bits, base64Counter) = ([b], six & 15, 6)
                    default:
                        out.append(bits << 6 | six, sourceIndex)
                        sourceIndex = nextSourceIndex
                        (pending, bits, base64Counter) = ([], 0, 0)
                    }
                } else {
                    // The minus sign ends the base64 text and is not a part of the text. "+-" is a plus sign.
                    inDirectMode = true
                    if base64Counter == -1 {
                        out.append(UInt16(UTF7.plus), sourceIndex - 1)
                    } else if bits != 0 {
                        error = .illegalCharacter
                        break modes
                    }
                    sourceIndex = nextSourceIndex
                    continue modes
                }
            }
            break modes
        }
        // At the end of the input, base64 text with no bits left over is complete.
        if error == nil && flush && position == source.count && bits == 0 { pending = [] }
        return error
    }
}

/// Unicode to UTF-7. Every unit of UTF-16 can be written, so there are no errors.
struct UTF7FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let direct: [Bool]
    var inDirectMode = true
    var base64Counter = 0
    var bits: UInt8 = 0

    init(version: Int) { direct = UTF7.direct(restricted: version == 1) }

    mutating func reset() { (pending, inDirectMode, base64Counter, bits) = (0, true, 0, 0) }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        var sourceIndex = position
        modes: while true {
            if inDirectMode {
                while position < source.count {
                    let c = source[position]
                    if c <= 127 && direct[Int(c)] {
                        position += 1
                        out.append(UInt8(c), sourceIndex)
                        sourceIndex += 1
                    } else if c == UInt16(UTF7.plus) {
                        position += 1
                        out.append(UTF7.plus, sourceIndex)
                        out.append(UTF7.minus, sourceIndex)
                        sourceIndex += 1
                    } else {
                        out.append(UTF7.plus, sourceIndex)
                        (inDirectMode, base64Counter) = (false, 0)
                        continue modes
                    }
                }
                break modes
            }
            while position < source.count {
                let c = source[position]
                if c <= 127 && direct[Int(c)] {
                    // The base64 text ends: its last bits, and a minus sign if the character could be base64.
                    inDirectMode = true
                    if base64Counter != 0 { out.append(UTF7.toBase64[Int(bits)], sourceIndex - 1) }
                    if UTF7.fromBase64[Int(c)] != -1 { out.append(UTF7.minus, sourceIndex - 1) }
                    continue modes
                }
                position += 1
                let value = Int(c)
                switch base64Counter {
                case 0:
                    out.append(UTF7.toBase64[value >> 10], sourceIndex)
                    out.append(UTF7.toBase64[value >> 4 & 0x3F], sourceIndex)
                    (bits, base64Counter) = (UInt8((value & 15) << 2), 1)
                case 1:
                    out.append(UTF7.toBase64[Int(bits) | value >> 14], sourceIndex)
                    out.append(UTF7.toBase64[value >> 8 & 0x3F], sourceIndex)
                    out.append(UTF7.toBase64[value >> 2 & 0x3F], sourceIndex)
                    (bits, base64Counter) = (UInt8((value & 3) << 4), 2)
                default:
                    out.append(UTF7.toBase64[Int(bits) | value >> 12], sourceIndex)
                    out.append(UTF7.toBase64[value >> 6 & 0x3F], sourceIndex)
                    out.append(UTF7.toBase64[value & 0x3F], sourceIndex)
                    (bits, base64Counter) = (0, 0)
                }
                sourceIndex += 1
            }
            break modes
        }
        if flush && position >= source.count {
            if !inDirectMode {
                if base64Counter != 0 { out.append(UTF7.toBase64[Int(bits)], sourceIndex - 1) }
                out.append(UTF7.minus, sourceIndex - 1)
            }
            (inDirectMode, base64Counter, bits) = (true, 0, 0)
        }
        return nil
    }
}

// IMAP mailbox names (RFC 2060, 5.1.3; ICU4C: the second half of ucnv_u7.cpp): a stricter UTF-7. Printable ASCII
// is itself, "&" starts base64 text and "-" ends it, the base64 has "," in the place of "/", and what can be
// written as itself must not be in base64.

enum IMAP {
    static let ampersand: UInt8 = 0x26

    /// Printable ASCII.
    static func isLegal(_ c: UInt16) -> Bool { c >= 0x20 && c <= 0x7E }
    static func toBase64(_ value: Int) -> UInt8 { value < 63 ? UTF7.toBase64[value] : 0x2C }
    static func fromBase64(_ b: UInt8) -> Int { b == 0x2C ? 63 : b == 0x2F ? -1 : UTF7.fromBase64[Int(b)] }
}

/// An IMAP mailbox name to Unicode.
struct IMAPToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    var inDirectMode = true
    var base64Counter = 0
    var bits: UInt16 = 0

    mutating func reset() { (pending, inDirectMode, base64Counter, bits) = ([], true, 0, 0) }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        var sourceIndex = pending.isEmpty ? position : -1
        var nextSourceIndex = position
        var error: ConversionError?
        modes: while true {
            if inDirectMode {
                pending = []
                while position < source.count {
                    let b = source[position]
                    position += 1
                    if !IMAP.isLegal(UInt16(b)) {
                        pending = [b]
                        error = .illegalCharacter
                        break modes
                    } else if b != IMAP.ampersand {
                        out.append(UInt16(b), sourceIndex)
                        sourceIndex += 1
                    } else {
                        sourceIndex += 1
                        nextSourceIndex = sourceIndex
                        (inDirectMode, pending, bits, base64Counter) = (false, [], 0, -1)
                        continue modes
                    }
                }
                break modes
            }
            while position < source.count {
                let b = source[position]
                position += 1
                pending.append(b)
                nextSourceIndex += 1
                if b > 0x7E {
                    inDirectMode = true
                    error = .illegalCharacter
                    break modes
                }
                let value = IMAP.fromBase64(b)
                if value >= 0 {
                    let six = UInt16(value)
                    var unit: UInt16?
                    switch base64Counter {
                    case -1, 0:
                        (bits, base64Counter) = (six, 1)
                    case 1, 3, 4, 6:
                        bits = bits << 6 | six
                        base64Counter += 1
                    case 2: unit = bits << 4 | six >> 2
                    case 5: unit = bits << 2 | six >> 4
                    default: unit = bits << 6 | six
                    }
                    guard let c = unit else { continue }
                    // What can be written as itself must not be in base64.
                    if IMAP.isLegal(c) {
                        inDirectMode = true
                        error = .illegalCharacter
                        break modes
                    }
                    out.append(c, sourceIndex)
                    switch base64Counter {
                    case 2:
                        sourceIndex = nextSourceIndex - 1
                        (pending, bits, base64Counter) = ([b], six & 3, 3)
                    case 5:
                        sourceIndex = nextSourceIndex - 1
                        (pending, bits, base64Counter) = ([b], six & 15, 6)
                    default:
                        sourceIndex = nextSourceIndex
                        (pending, bits, base64Counter) = ([], 0, 0)
                    }
                } else if value == -2 {
                    // The minus sign ends the base64 text. "&-" is an ampersand.
                    inDirectMode = true
                    if base64Counter == -1 {
                        out.append(UInt16(IMAP.ampersand), sourceIndex - 1)
                    } else if bits != 0 || (base64Counter != 0 && base64Counter != 3 && base64Counter != 6) {
                        // Bits left over, or more padding than needed.
                        error = .illegalCharacter
                        break modes
                    }
                    sourceIndex = nextSourceIndex
                    continue modes
                } else {
                    // "&" with something after it that is no base64 and no minus sign: both are the error.
                    if base64Counter == -1 { pending = [IMAP.ampersand, b] }
                    inDirectMode = true
                    error = .illegalCharacter
                    break modes
                }
            }
            break modes
        }
        // A name must not end in base64 text.
        if error == nil && !inDirectMode && pending.isEmpty && flush && position >= source.count {
            if base64Counter == -1 { pending = [IMAP.ampersand] }
            inDirectMode = true
            error = .truncatedCharacter
        }
        return error
    }
}

/// Unicode to an IMAP mailbox name. Every unit of UTF-16 can be written, so there are no errors.
struct IMAPFromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    var inDirectMode = true
    var base64Counter = 0
    var bits: UInt8 = 0

    mutating func reset() { (pending, inDirectMode, base64Counter, bits) = (0, true, 0, 0) }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        var sourceIndex = position
        modes: while true {
            if inDirectMode {
                while position < source.count {
                    let c = source[position]
                    if IMAP.isLegal(c) && c != UInt16(IMAP.ampersand) {
                        position += 1
                        out.append(UInt8(c), sourceIndex)
                        sourceIndex += 1
                    } else if c == UInt16(IMAP.ampersand) {
                        position += 1
                        out.append(IMAP.ampersand, sourceIndex)
                        out.append(UTF7.minus, sourceIndex)
                        sourceIndex += 1
                    } else {
                        out.append(IMAP.ampersand, sourceIndex)
                        (inDirectMode, base64Counter) = (false, 0)
                        continue modes
                    }
                }
                break modes
            }
            while position < source.count {
                let c = source[position]
                if IMAP.isLegal(c) {
                    inDirectMode = true
                    if base64Counter != 0 { out.append(IMAP.toBase64(Int(bits)), sourceIndex - 1) }
                    out.append(UTF7.minus, sourceIndex - 1)
                    continue modes
                }
                position += 1
                let value = Int(c)
                switch base64Counter {
                case 0:
                    out.append(IMAP.toBase64(value >> 10), sourceIndex)
                    out.append(IMAP.toBase64(value >> 4 & 0x3F), sourceIndex)
                    (bits, base64Counter) = (UInt8((value & 15) << 2), 1)
                case 1:
                    out.append(IMAP.toBase64(Int(bits) | value >> 14), sourceIndex)
                    out.append(IMAP.toBase64(value >> 8 & 0x3F), sourceIndex)
                    out.append(IMAP.toBase64(value >> 2 & 0x3F), sourceIndex)
                    (bits, base64Counter) = (UInt8((value & 3) << 4), 2)
                default:
                    out.append(IMAP.toBase64(Int(bits) | value >> 12), sourceIndex)
                    out.append(IMAP.toBase64(value >> 6 & 0x3F), sourceIndex)
                    out.append(IMAP.toBase64(value & 0x3F), sourceIndex)
                    (bits, base64Counter) = (0, 0)
                }
                sourceIndex += 1
            }
            break modes
        }
        if flush && position >= source.count {
            if !inDirectMode {
                if base64Counter != 0 { out.append(IMAP.toBase64(Int(bits)), sourceIndex - 1) }
                out.append(UTF7.minus, sourceIndex - 1)
            }
            (inDirectMode, base64Counter, bits) = (true, 0, 0)
        }
        return nil
    }
}

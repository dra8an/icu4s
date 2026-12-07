// UTF-16 and UTF-32 (ICU4C: common/ucnv_u16.cpp, ucnv_u32.cpp): big endian, little endian, and with the byte
// order from a byte order mark. "version=1" and "version=2" are the variants that ICU4C has for Java's charsets
// "Unicode", "UnicodeBig" and "UnicodeLittle".

import Core
import Converters

/// The byte order of a converter: fixed, or found in the first bytes of the input.
enum ByteOrder: Sendable { case big, little, detect }

/// True on a machine with the low byte first: the byte order that "UTF-16" and "UTF-32" write, as in ICU4C.
let platformIsLittleEndian = 1.littleEndian == 1

/// UTF-16 to Unicode.
struct UTF16ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    /// A byte of an earlier piece of input that is read once more, after an error before it.
    var unread: [UInt8] = []
    let order: ByteOrder, version: Int
    /// ICU4C's states: 0 the start, 8 big endian, 9 little endian.
    var mode = 0

    init(_ order: ByteOrder, version: Int = 0) {
        (self.order, self.version) = (order, version)
        reset()
    }

    mutating func reset() {
        (pending, unread) = ([], [])
        // A converter with a fixed byte order does not look for a byte order mark; its variant for Java does.
        mode = order != .detect && version == 0 ? (order == .big ? 8 : 9) : 0
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        // The bytes that earlier pieces left, and the new ones.
        let base = pending.count + unread.count, first = position
        let input = joined(pending + unread, source, from: position)
        (pending, unread) = ([], [])
        var index = 0
        /// The bytes up to `index` are done: the place in the source, and what is left of the earlier bytes.
        func done(_ position: inout Int, _ unread: inout [UInt8]) {
            if index >= base { position = first + index - base } else { unread = Array(input[index..<base]) }
        }
        func offset(_ at: Int) -> Int { at >= base ? first + at - base : -1 }
        if mode < 8 {
            guard input.count >= 2 else {
                pending = input
                position = source.count
                return nil
            }
            var state = 1
            if input[0] == 0xFE && input[1] == 0xFF {
                state = order == .little ? 7 : 8
            } else if input[0] == 0xFF && input[1] == 0xFE {
                state = order == .big ? 6 : 9
            } else if order == .detect && version == 1 {
                state = 6
            }
            if state >= 8 {
                // A byte order mark: it is not a part of the text.
                (mode, index) = (state, 2)
            } else if state < 6 {
                mode = order == .little ? 9 : 8
            } else {
                // Java's variants: no byte order mark where one must be, or the mark of the other order.
                (mode, index, pending) = (state + 2, 2, Array(input[0..<2]))
                done(&position, &unread)
                return .illegalEscapeSequence
            }
        }
        let big = mode == 8
        func unit(_ at: Int) -> UInt16 { big ? UInt16(input[at]) << 8 | UInt16(input[at + 1]) : UInt16(input[at + 1]) << 8 | UInt16(input[at]) }
        while input.count - index >= 2 {
            let c = unit(index)
            if c & 0xF800 != 0xD800 {
                out.append(c, offset(index))
                index += 2
            } else if c & 0x400 == 0 {
                guard input.count - index >= 4 else { break }
                let trail = unit(index + 2)
                guard trail & 0xFC00 == 0xDC00 else {
                    // A lead surrogate with no trail surrogate: its 2 bytes are the error, the next unit is read again.
                    pending = Array(input[index..<(index + 2)])
                    index += 2
                    done(&position, &unread)
                    return .illegalCharacter
                }
                out.append(c, offset(index))
                out.append(trail, offset(index))
                index += 4
            } else {
                pending = Array(input[index..<(index + 2)])
                index += 2
                done(&position, &unread)
                return .illegalCharacter
            }
        }
        // 0 to 3 bytes of a character that is not complete.
        pending = Array(input[index...])
        position = source.count
        return nil
    }
}

/// Unicode to UTF-16.
struct UTF16FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let bigEndian: Bool, hasMark: Bool
    var needsMark: Bool

    init(bigEndian: Bool, mark: Bool) {
        (self.bigEndian, hasMark, needsMark) = (bigEndian, mark, mark)
    }

    mutating func reset() { (pending, needsMark) = (0, hasMark) }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        // As in ICU4C: with no input, nothing is written, not even the byte order mark.
        guard position < source.count else { return nil }
        func write(_ unit: UInt16, _ offset: Int, _ out: inout BytesOutput) {
            out.append(UInt8(bigEndian ? unit >> 8 : unit & 0xFF), offset)
            out.append(UInt8(bigEndian ? unit & 0xFF : unit >> 8), offset)
        }
        if needsMark {
            write(0xFEFF, -1, &out)
            needsMark = false
        }
        if pending != 0 {
            // A lead surrogate at the end of the piece before.
            guard source[position] & 0xFC00 == 0xDC00 else { return .illegalCharacter }
            write(UInt16(pending), -1, &out)
            write(source[position], -1, &out)
            position += 1
            pending = 0
        }
        while position < source.count {
            let c = source[position]
            if c & 0xF800 != 0xD800 {
                write(c, position, &out)
                position += 1
            } else if c & 0x400 == 0 {
                position += 1
                pending = UInt32(c)
                guard position < source.count else { return nil }
                guard source[position] & 0xFC00 == 0xDC00 else { return .illegalCharacter }
                write(c, position - 1, &out)
                write(source[position], position - 1, &out)
                position += 1
                pending = 0
            } else {
                position += 1
                pending = UInt32(c)
                return .illegalCharacter
            }
        }
        return nil
    }
}

/// UTF-32 to Unicode.
struct UTF32ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    let order: ByteOrder
    var mode = 0

    init(_ order: ByteOrder) {
        self.order = order
        reset()
    }

    mutating func reset() {
        pending = []
        mode = order == .big ? 8 : order == .little ? 9 : 0
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let base = pending.count, first = position
        let input = joined(pending, source, from: position)
        pending = []
        var index = 0
        func offset(_ at: Int) -> Int { at >= base ? first + at - base : -1 }
        if mode == 0 {
            // A byte order mark: 00 00 FE FF, or FF FE 00 00. With anything else, big endian.
            let big: [UInt8] = [0, 0, 0xFE, 0xFF], little: [UInt8] = [0xFF, 0xFE, 0, 0]
            let start = Array(input.prefix(4))
            if start.count == 4 && (start == big || start == little) {
                (mode, index) = (start == big ? 8 : 9, 4)
            } else if start.count < 4 && !start.isEmpty && (start == Array(big.prefix(start.count)) || start == Array(little.prefix(start.count))) && !flush {
                // It can still become a byte order mark.
                pending = input
                position = source.count
                return nil
            } else if start.isEmpty {
                return nil
            } else {
                mode = 8
            }
        }
        while input.count - index >= 4 {
            var ch: UInt32 = 0
            for at in 0..<4 { ch |= UInt32(input[index + at]) << UInt32(mode == 8 ? 8 * (3 - at) : 8 * at) }
            guard ch <= 0x10FFFF && ch & 0xFFFFF800 != 0xD800 else {
                pending = Array(input[index..<(index + 4)])
                position = first + index + 4 - base
                return .illegalCharacter
            }
            out.append(codePoint: ch, offset(index))
            index += 4
        }
        pending = Array(input[index...])
        position = source.count
        return nil
    }
}

/// Unicode to UTF-32.
struct UTF32FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let bigEndian: Bool, hasMark: Bool
    var needsMark: Bool

    init(bigEndian: Bool, mark: Bool) {
        (self.bigEndian, hasMark, needsMark) = (bigEndian, mark, mark)
    }

    mutating func reset() { (pending, needsMark) = (0, hasMark) }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        guard position < source.count else { return nil }
        func write(_ ch: UInt32, _ offset: Int, _ out: inout BytesOutput) {
            let bytes = [0, UInt8(ch >> 16 & 0x1F), UInt8(ch >> 8 & 0xFF), UInt8(ch & 0xFF)]
            for byte in bigEndian ? bytes : bytes.reversed() { out.append(byte, offset) }
        }
        if needsMark {
            write(0xFEFF, -1, &out)
            needsMark = false
        }
        var resumed = pending != 0
        while resumed || position < source.count {
            var ch: UInt32, start = position
            if resumed {
                (ch, pending, start, resumed) = (pending, 0, -1, false)
            } else {
                ch = UInt32(source[position])
                position += 1
            }
            if ch & 0xFFFFF800 == 0xD800 {
                guard ch & 0x400 == 0 else {
                    pending = ch
                    return .illegalCharacter
                }
                guard position < source.count else {
                    pending = ch
                    // As in ICU4C: a lead surrogate at the very end is not valid (other converters say "cut short").
                    return flush ? .illegalCharacter : nil
                }
                guard source[position] & 0xFC00 == 0xDC00 else {
                    pending = ch
                    return .illegalCharacter
                }
                ch = (ch << 10) + UInt32(source[position]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                position += 1
            }
            write(ch, start, &out)
        }
        return nil
    }
}

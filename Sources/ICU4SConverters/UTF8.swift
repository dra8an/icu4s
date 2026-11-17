// UTF-8 and CESU-8 (ICU4C: common/ucnv_u8.cpp), ISO-8859-1 and US-ASCII (common/ucnvlat1.cpp).

/// UTF-8 to Unicode. CESU-8: a character above U+FFFF is 2 surrogates of 3 bytes each, and 4 bytes are not valid.
struct UTF8ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    let isCESU8: Bool
    /// Of a character that a piece of input left open: its value so far, and the number of its bytes.
    var value: UInt32 = 0, length = 0

    init(isCESU8: Bool = false) { self.isCESU8 = isCESU8 }

    mutating func reset() { (pending, value, length) = ([], 0, 0) }

    /// The second byte after a lead byte of 3 or 4 bytes has a smaller range (no surrogates, nothing above U+10FFFF,
    /// no longer form of a shorter character); the others are 0x80...0xBF.
    static func isValidTrail(_ lead: UInt32, _ trail: UInt8, _ index: Int, _ length: Int) -> Bool {
        if length <= 2 || index > 1 { return trail & 0xC0 == 0x80 }
        if length == 3 {
            let bits: [UInt8] = [0x20, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x10, 0x30, 0x30]
            return bits[Int(lead & 0xF)] & (1 << (trail >> 5)) != 0
        }
        let bits: [UInt8] = [0, 0, 0, 0, 0, 0, 0, 0, 0x1E, 0x0F, 0x0F, 0x0F, 0, 0, 0, 0]
        return bits[Int(trail >> 4)] & (1 << UInt8(lead & 7)) != 0
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ICUConversionError? {
        let offsets: [UInt32] = [0, 0, 0x3080, 0xE2080, 0x3C82080]
        var ch: UInt32 = 0, count = 0, index = 0
        var resumed = !pending.isEmpty
        if resumed { (ch, count, index) = (value, length, pending.count) }
        while resumed || position < source.count {
            var start = position
            if !resumed {
                ch = UInt32(source[position])
                position += 1
                if ch < 0x80 {
                    out.append(UInt16(ch), start)
                    continue
                }
                pending = [UInt8(ch)]
                // The number of bytes of the lead byte; 0 for a byte that is no lead byte.
                count = ch >= 0xC2 && ch <= 0xF4 ? (ch >= 0xE0 ? 1 : 0) + (ch >= 0xF0 ? 1 : 0) + 2 : 0
                index = 1
            } else {
                // A character that an earlier piece of input began.
                start = -1
                resumed = false
            }
            while index < count {
                guard position < source.count else {
                    (value, length) = (ch, count)
                    return nil
                }
                let trail = source[position]
                if !UTF8ToUnicode.isValidTrail(ch, trail, index, count) && !(isCESU8 && index == 1 && ch == 0xED && trail & 0xC0 == 0x80) { break }
                pending.append(trail)
                ch = (ch << 6) &+ UInt32(trail)
                position += 1
                index += 1
            }
            guard index == count && (!isCESU8 || index <= 3) else { return .illegalCharacter }
            pending = []
            out.append(codePoint: ch &- offsets[count], start)
        }
        return nil
    }
}

/// Unicode to UTF-8 or CESU-8.
struct UTF8FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let isCESU8: Bool

    init(isCESU8: Bool = false) { self.isCESU8 = isCESU8 }

    mutating func reset() { pending = 0 }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ICUConversionError? {
        var resumed = pending != 0
        while resumed || position < source.count {
            var ch: UInt32, start = position
            if resumed {
                (ch, pending, start, resumed) = (pending, 0, -1, false)
            } else {
                ch = UInt32(source[position])
                position += 1
            }
            if ch < 0x80 {
                out.append(UInt8(ch), start)
            } else if ch < 0x800 {
                out.append(UInt8(ch >> 6 | 0xC0), start)
                out.append(UInt8(ch & 0x3F | 0x80), start)
            } else {
                if ch & 0xF800 == 0xD800 && !isCESU8 {
                    guard position < source.count else {
                        pending = ch
                        return nil
                    }
                    guard ch & 0x400 == 0, source[position] & 0xFC00 == 0xDC00 else {
                        // A surrogate with no partner.
                        pending = ch
                        return .illegalCharacter
                    }
                    ch = (ch << 10) + UInt32(source[position]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    position += 1
                }
                if ch <= 0xFFFF {
                    out.append(UInt8(ch >> 12 | 0xE0), start)
                } else {
                    out.append(UInt8(ch >> 18 | 0xF0), start)
                    out.append(UInt8(ch >> 12 & 0x3F | 0x80), start)
                }
                out.append(UInt8(ch >> 6 & 0x3F | 0x80), start)
                out.append(UInt8(ch & 0x3F | 0x80), start)
            }
        }
        return nil
    }
}

/// ISO-8859-1 or US-ASCII to Unicode: a byte is its code point. In US-ASCII a byte above 0x7F is not valid.
struct Latin1ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    let isASCII: Bool
    var hasSingleByteSubstitute: Bool { false }

    mutating func reset() { pending = [] }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ICUConversionError? {
        while position < source.count {
            let byte = source[position]
            position += 1
            if isASCII && byte > 0x7F {
                pending = [byte]
                return .illegalCharacter
            }
            out.append(UInt16(byte), position - 1)
        }
        return nil
    }
}

/// Unicode to ISO-8859-1 or US-ASCII.
struct Latin1FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let isASCII: Bool

    mutating func reset() { pending = 0 }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ICUConversionError? {
        let highest: UInt32 = isASCII ? 0x7F : 0xFF
        var resumed = pending != 0
        while resumed || position < source.count {
            var cp: UInt32
            if resumed {
                (cp, pending, resumed) = (pending, 0, false)
            } else {
                cp = UInt32(source[position])
                position += 1
                if cp <= highest {
                    out.append(UInt8(cp), position - 1)
                    continue
                }
            }
            if cp & 0xFC00 == 0xD800 {
                guard position < source.count else {
                    pending = cp
                    return nil
                }
                if source[position] & 0xFC00 == 0xDC00 {
                    cp = (cp << 10) + UInt32(source[position]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    position += 1
                }
            }
            pending = cp
            // A surrogate with no partner is not valid; another character has no byte here.
            return cp & 0xFFFFF800 == 0xD800 ? .illegalCharacter : .invalidCharacter
        }
        return nil
    }
}

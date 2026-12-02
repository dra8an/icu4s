// BOCU-1 (Unicode Technical Note 6; ICU4C: common/ucnvbocu.cpp): each character is written as its distance from
// the character before it, in 1 to 4 bytes, so that text of one small script is one byte for each character and
// the bytes sort as the code points do. Controls and the space are themselves.

import Converters
import TableConverters
enum BOCU1 {
    static let asciiPrev = 0x40, min = 0x21, middle = 0x90, reset = 0xFF
    static let trailControlsCount = 20, trailByteOffset = 13, trailCount = 243
    static let reachPos1 = 63, reachNeg1 = -64, reachPos2 = 10512, reachNeg2 = -10513, reachPos3 = 187659, reachNeg3 = -187660
    static let startPos2 = 0xD0, startPos3 = 0xFB, startPos4 = 0xFE, startNeg2 = 0x50, startNeg3 = 0x25, startNeg4 = 0x22

    /// For a byte up to 0x20: its value as a trail byte; -1 for a byte that is only itself (NUL, TAB, LF, CR, ...).
    static let byteToTrail: [Int] = [-1, 0, 1, 2, 3, 4, 5, -1, -1, -1, -1, -1, -1, -1, -1, -1,
                                     6, 7, 8, 9, 10, 11, 12, 13, 14, 15, -1, -1, 16, 17, 18, 19, -1]
    static let trailToByte: [Int] = [1, 2, 3, 4, 5, 6, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1C, 0x1D, 0x1E, 0x1F]

    static func trailByte(_ t: Int) -> Int { t >= trailControlsCount ? t + trailByteOffset : trailToByte[t] }

    /// The middle of the block of 128 of a character.
    static func simplePrev(_ c: Int) -> Int { (c & ~0x7F) + asciiPrev }

    /// The state "character before" after a character: the middle of its block; for Hiragana, the CJK ideographs
    /// and Hangul, the middle of their whole area.
    static func prev(_ c: Int) -> Int {
        if c < 0x3040 || c > 0xD7A3 { return simplePrev(c) }
        if c <= 0x309F { return 0x3070 }
        if c >= 0x4E00 && c <= 0x9FA5 { return 0x4E00 - reachNeg2 }
        if c >= 0xAC00 { return (0xD7A3 + 0xAC00) / 2 }
        return simplePrev(c)
    }

    /// A division that rounds down, with a remainder that is not negative.
    static func divide(_ n: inout Int, _ d: Int) -> Int {
        var m = n % d
        n /= d
        if m < 0 {
            n -= 1
            m += d
        }
        return m
    }

    /// The bytes of a distance that does not fit into one byte: 2 to 4 bytes.
    static func pack(_ distance: Int) -> [UInt8] {
        var diff = distance
        var bytes: [Int]
        if diff >= reachNeg1 {
            if diff <= reachPos2 {
                diff -= reachPos1 + 1
                let m = diff % trailCount
                bytes = [startPos2 + diff / trailCount, trailByte(m)]
            } else if diff <= reachPos3 {
                diff -= reachPos2 + 1
                let low = diff % trailCount
                diff /= trailCount
                let middle = diff % trailCount
                bytes = [startPos3 + diff / trailCount, trailByte(middle), trailByte(low)]
            } else {
                diff -= reachPos3 + 1
                let low = diff % trailCount
                diff /= trailCount
                let middle = diff % trailCount
                bytes = [startPos4, trailByte(diff / trailCount), trailByte(middle), trailByte(low)]
            }
        } else if diff >= reachNeg2 {
            diff -= reachNeg1
            let m = divide(&diff, trailCount)
            bytes = [startNeg2 + diff, trailByte(m)]
        } else if diff >= reachNeg3 {
            diff -= reachNeg2
            let low = divide(&diff, trailCount)
            let middle = divide(&diff, trailCount)
            bytes = [startNeg3 + diff, trailByte(middle), trailByte(low)]
        } else {
            diff -= reachNeg3
            let low = divide(&diff, trailCount)
            let middle = divide(&diff, trailCount)
            bytes = [min, trailByte(diff + trailCount), trailByte(middle), trailByte(low)]
        }
        return bytes.map { UInt8($0) }
    }

    /// For a lead byte of 2 to 4 bytes: the part of the distance that it gives, and the number of trail bytes.
    static func lead(_ b: Int) -> (diff: Int, count: Int) {
        if b >= startNeg2 {
            if b < startPos3 { return ((b - startPos2) * trailCount + reachPos1 + 1, 1) }
            if b < startPos4 { return ((b - startPos3) * trailCount * trailCount + reachPos2 + 1, 2) }
            return (reachPos3 + 1, 3)
        }
        if b >= startNeg3 { return ((b - startNeg2) * trailCount + reachNeg1, 1) }
        if b > min { return ((b - startNeg3) * trailCount * trailCount + reachNeg2, 2) }
        return (-trailCount * trailCount * trailCount + reachNeg3, 3)
    }

    /// The part of the distance that a trail byte gives, `count` trail bytes before the end. Negative: not a trail byte.
    static func trail(_ count: Int, _ byte: Int) -> Int {
        let b = byte <= 0x20 ? byteToTrail[byte] : byte - trailByteOffset
        return count == 1 ? b : count == 2 ? b * trailCount : b * trailCount * trailCount
    }
}

/// BOCU-1 to Unicode.
struct BOCU1ToUnicode: ToUnicodeMachine {
    var pending: [UInt8] = []
    var prev = BOCU1.asciiPrev
    /// Of a character that is not complete: its distance so far, and the number of trail bytes that are missing.
    var diff = 0, count = 0

    mutating func reset() { (pending, prev, diff, count) = ([], BOCU1.asciiPrev, 0, 0) }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        var sourceIndex = pending.isEmpty ? position : -1
        var resumed = count > 0 && !pending.isEmpty
        /// After bytes that are not valid, the state is the one of a new text.
        func illegal(_ machine: inout BOCU1ToUnicode) -> ConversionError {
            (machine.prev, machine.diff, machine.count) = (BOCU1.asciiPrev, 0, 0)
            return .illegalCharacter
        }
        while resumed || position < source.count {
            var c: Int
            if !resumed {
                c = Int(source[position])
                position += 1
                if c >= BOCU1.startNeg2 && c < BOCU1.startPos2 {
                    // One byte: a small distance.
                    c = prev + (c - BOCU1.middle)
                } else if c <= 0x20 {
                    // A control or the space. A control ends the run of one script, the space does not.
                    if c != 0x20 { prev = BOCU1.asciiPrev }
                    out.append(UInt16(c), sourceIndex)
                    sourceIndex = position
                    continue
                } else if c >= BOCU1.startNeg3 && c < BOCU1.startPos3 && position < source.count {
                    // 2 bytes, both here.
                    let lead = BOCU1.lead(c), second = Int(source[position])
                    position += 1
                    let low = BOCU1.trail(1, second)
                    c = prev + lead.diff + low
                    if low < 0 || c < 0 || c > 0x10FFFF {
                        pending = [source[position - 2], source[position - 1]]
                        return illegal(&self)
                    }
                } else if c == BOCU1.reset {
                    prev = BOCU1.asciiPrev
                    sourceIndex = position
                    continue
                } else {
                    pending = [UInt8(c)]
                    (diff, count) = BOCU1.lead(c)
                    resumed = true
                    continue
                }
            } else {
                // The trail bytes of a character of 2 to 4 bytes.
                resumed = false
                c = -1
                while true {
                    guard position < source.count else { return nil }
                    let byte = source[position]
                    position += 1
                    pending.append(byte)
                    let part = BOCU1.trail(count, Int(byte))
                    if part < 0 { return illegal(&self) }
                    diff += part
                    count -= 1
                    if count == 0 {
                        pending = []
                        c = prev + diff
                        if c < 0 || c > 0x10FFFF { return illegal(&self) }
                        break
                    }
                }
            }
            prev = BOCU1.prev(c)
            out.append(codePoint: UInt32(c), sourceIndex)
            sourceIndex = position
        }
        return nil
    }
}

/// Unicode to BOCU-1. Every code point can be written, also a surrogate with no partner: there are no errors.
struct BOCU1FromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    var prev = BOCU1.asciiPrev

    mutating func reset() { (pending, prev) = (0, BOCU1.asciiPrev) }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        var resumed = pending != 0
        while resumed || position < source.count {
            var c: Int, sourceIndex = position
            if resumed {
                (c, pending, sourceIndex, resumed) = (Int(pending), 0, -1, false)
            } else {
                c = Int(source[position])
                position += 1
                if c <= 0x20 {
                    if c != 0x20 { prev = BOCU1.asciiPrev }
                    out.append(UInt8(c), sourceIndex)
                    continue
                }
            }
            if c & 0xFC00 == 0xD800 {
                guard position < source.count else {
                    pending = UInt32(c)
                    return nil
                }
                if source[position] & 0xFC00 == 0xDC00 {
                    c = (c << 10) + Int(source[position]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    position += 1
                }
            }
            let diff = c - prev
            prev = BOCU1.prev(c)
            if diff >= BOCU1.reachNeg1 && diff <= BOCU1.reachPos1 {
                out.append(UInt8(BOCU1.middle + diff), sourceIndex)
            } else {
                for byte in BOCU1.pack(diff) { out.append(byte, sourceIndex) }
            }
        }
        return nil
    }
}

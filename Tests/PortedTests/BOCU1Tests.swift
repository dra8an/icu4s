// ICU4C's bocu1tst.c, in Swift: the reference BOCU-1 encoder and decoder of that file (from the BOCU-1 design
// folder), and the tests that compare the library's BOCU-1 converter with them.

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters

/// The reference implementation of bocu1tst.c, written as it is there.
enum BOCU1Reference {
    static let asciiPrev = 0x40, min = 0x21, middle = 0x90, maxLead = 0xfe, maxTrail = 0xff, reset = 0xff
    static let trailControlsCount = 20, trailByteOffset = min - trailControlsCount, trailCount = (maxTrail - min + 1) + trailControlsCount
    static let single = 64, lead2 = 43, lead3 = 3
    static let reachPos1 = single - 1, reachNeg1 = -single
    static let reachPos2 = reachPos1 + lead2 * trailCount, reachNeg2 = reachNeg1 - lead2 * trailCount
    static let reachPos3 = reachPos2 + lead3 * trailCount * trailCount, reachNeg3 = reachNeg2 - lead3 * trailCount * trailCount
    static let startPos2 = middle + reachPos1 + 1, startPos3 = startPos2 + lead2, startPos4 = startPos3 + lead3
    static let startNeg2 = middle + reachNeg1, startNeg3 = startNeg2 - lead2, startNeg4 = startNeg3 - lead3

    static func lengthFromLead(_ lead: Int) -> Int {
        (startNeg2 <= lead && lead < startPos2) ? 1 : (startNeg3 <= lead && lead < startPos3) ? 2 : (startNeg4 <= lead && lead < startPos4) ? 3 : 4
    }
    static func lengthFromPacked(_ packed: Int32) -> Int { UInt32(bitPattern: packed) < 0x04000000 ? Int(packed >> 24) : 4 }

    static let byteToTrail: [Int] = [-1, 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, -1, -1, -1, -1, -1, -1, -1, -1, -1,
                                     0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, -1, -1, 0x10, 0x11, 0x12, 0x13, -1]
    static let trailToByte: [Int] = [0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1c, 0x1d, 0x1e, 0x1f]
    static func trailToByte(_ t: Int) -> Int { t >= trailControlsCount ? t + trailByteOffset : trailToByte[t] }

    static func prev(_ c: Int) -> Int {
        if 0x3040 <= c && c <= 0x309f { return 0x3070 }
        if 0x4e00 <= c && c <= 0x9fa5 { return 0x4e00 - reachNeg2 }
        if 0xac00 <= c && c <= 0xd7a3 { return (0xd7a3 + 0xac00) / 2 }
        return (c & ~0x7f) + asciiPrev
    }

    static func packDiff(_ given: Int) -> Int32 {
        var diff = given, lead: Int, count: Int
        if diff >= reachNeg1 {
            if diff <= reachPos1 { return Int32(0x01000000 | (middle + diff)) }
            if diff <= reachPos2 { diff -= reachPos1 + 1; (lead, count) = (startPos2, 1) }
            else if diff <= reachPos3 { diff -= reachPos2 + 1; (lead, count) = (startPos3, 2) }
            else { diff -= reachPos3 + 1; (lead, count) = (startPos4, 3) }
        } else {
            if diff >= reachNeg2 { diff -= reachNeg1; (lead, count) = (startNeg2, 1) }
            else if diff >= reachNeg3 { diff -= reachNeg2; (lead, count) = (startNeg3, 2) }
            else { diff -= reachNeg3; (lead, count) = (startNeg4, 3) }
        }
        var result: UInt32 = count < 3 ? UInt32(count + 1) << 24 : 0, shift = 0
        repeat {
            // NEGDIVMOD
            var m = diff % trailCount
            diff /= trailCount
            if m < 0 { diff -= 1; m += trailCount }
            result |= UInt32(trailToByte(m)) << shift
            shift += 8
            count -= 1
        } while count > 0
        result |= UInt32(truncatingIfNeeded: lead + diff) << shift
        return Int32(bitPattern: result)
    }

    static func encode(_ pPrev: inout Int, _ c: Int) -> Int32 {
        guard c >= 0 && c <= 0x10ffff else { return 0 }
        if pPrev == 0 { pPrev = asciiPrev }
        let previous = pPrev
        if c <= 0x20 {
            if c != 0x20 { pPrev = asciiPrev }
            return Int32(0x01000000 | c)
        }
        pPrev = prev(c)
        return packDiff(c - previous)
    }

    struct Rx { var prev = 0, count = 0, diff = 0 }

    static func decodeLeadByte(_ rx: inout Rx, _ b: Int) -> Int {
        var c: Int, count: Int
        if b >= startNeg2 {
            if b < startPos3 { c = (b - startPos2) * trailCount + reachPos1 + 1; count = 1 }
            else if b < startPos4 { c = (b - startPos3) * trailCount * trailCount + reachPos2 + 1; count = 2 }
            else { c = reachPos3 + 1; count = 3 }
        } else {
            if b >= startNeg3 { c = (b - startNeg2) * trailCount + reachNeg1; count = 1 }
            else if b > min { c = (b - startNeg3) * trailCount * trailCount + reachNeg2; count = 2 }
            else { c = -trailCount * trailCount * trailCount + reachNeg3; count = 3 }
        }
        (rx.diff, rx.count) = (c, count)
        return -1
    }

    static func decodeTrailByte(_ rx: inout Rx, _ b: Int) -> Int {
        let t: Int
        if b <= 0x20 {
            t = byteToTrail[b]
            if t < 0 { (rx.prev, rx.count) = (asciiPrev, 0); return -99 }
        } else {
            t = b - trailByteOffset
        }
        var c = rx.diff
        let count = rx.count
        if count == 1 {
            c = rx.prev + c + t
            if 0 <= c && c <= 0x10ffff { (rx.prev, rx.count) = (prev(c), 0); return c }
            (rx.prev, rx.count) = (asciiPrev, 0)
            return -99
        }
        rx.diff = count == 2 ? c + t * trailCount : c + t * trailCount * trailCount
        rx.count = count - 1
        return -1
    }

    static func decode(_ rx: inout Rx, _ b: Int) -> Int {
        var previous = rx.prev, count: Int
        if previous == 0 {
            previous = asciiPrev
            (rx.prev, rx.count, count) = (asciiPrev, 0, 0)
        } else {
            count = rx.count
        }
        guard count == 0 else { return decodeTrailByte(&rx, b) }
        if b <= 0x20 {
            if b != 0x20 { rx.prev = asciiPrev }
            return b
        }
        if b >= startNeg2 && b < startPos2 {
            let c = previous + (b - middle)
            rx.prev = prev(c)
            return c
        }
        if b == reset { rx.prev = asciiPrev; return -1 }
        return decodeLeadByte(&rx, b)
    }

    static func packedBytes(_ packed: Int32) -> [UInt8] {
        let count = lengthFromPacked(packed), p = UInt32(bitPattern: packed)
        return (0..<count).reversed().map { UInt8(truncatingIfNeeded: p >> (8 * UInt32($0))) }
    }

    static func unpackDiff(_ initialPrev: Int, _ packed: Int32) -> Int {
        var rx = Rx(prev: initialPrev), result = -0x7fffffff
        for byte in packedBytes(packed) { result = decode(&rx, Int(byte)) }
        return result - initialPrev
    }

    /// writeDiff: the bytes of a difference, which must decode to the same difference.
    static func writeDiff(_ diff: Int) -> [UInt8] {
        let packed = packDiff(diff)
        #expect(diff == unpackDiff(diff <= 0 ? 0x10ffff : -1, packed), "\(diff)")
        return packedBytes(packed)
    }

    /// writeString: lone surrogates are code points (U16_NEXT).
    static func writeString(_ s: [UInt16]) -> [UInt8] {
        var out: [UInt8] = [], previous = 0, i = 0
        while i < s.count {
            var c = Int(s[i])
            i += 1
            if (0xd800...0xdbff).contains(c) && i < s.count && (0xdc00...0xdfff).contains(Int(s[i])) {
                c = 0x10000 + ((c - 0xd800) << 10) + Int(s[i]) - 0xdc00
                i += 1
            }
            out += packedBytes(encode(&previous, c))
        }
        return out
    }

    static func readString(_ p: [UInt8]) -> [UInt16]? {
        var rx = Rx(), s: [UInt16] = []
        for byte in p {
            let c = decode(&rx, Int(byte))
            if c < -1 { return nil }
            if c >= 0 {
                if c > 0xffff { s += [UInt16(0xd7c0 + (c >> 10)), UInt16(0xdc00 | (c & 0x3ff))] } else { s.append(UInt16(c)) }
            }
        }
        return s
    }
}

@Suite struct BOCU1Tests {
    /// The bytes of each difference sort before those of the next one, and the lead byte gives their length.
    @Test func TestBOCU1RefDiff() {
        for diff in [0, 1, 65, 130, 30000, 1000000, -65, -130, -30000, -1000000] { _ = BOCU1Reference.writeDiff(diff) }
        var previous = BOCU1Reference.writeDiff(-0x10ffff), errors = 0
        for i in (-0x10ffff + 1)...0x10ffff {
            let level = BOCU1Reference.packedBytes(BOCU1Reference.packDiff(i))
            if BOCU1Reference.lengthFromLead(Int(level[0])) != level.count { errors += 1 }
            if !previous.lexicographicallyPrecedes(level) { errors += 1 }
            previous = level
        }
        #expect(errors == 0)
        // The signature: U+FEFF from the start.
        var prev = 0
        #expect(BOCU1Reference.packedBytes(BOCU1Reference.encode(&prev, 0xfeff)) == [0xfb, 0xee, 0x28])
    }

    static let strings: [[UInt16]] = [
        [0xfeff], [0x61, 0x62, 0x20, 0x63, 0x61], [0xd, 0xa, 0x20], [0], [0xdf, 0xe6], [0x930, 0x20, 0x918, 0x909],
        [0x3086, 0x304d, 0x20, 0x3053, 0x4000], [0x4e00, 0x7777, 0x20, 0x9fa5, 0x4e00], [0xac00, 0xbcde, 0x20, 0xd7a3],
        [0xdc00, 0xd800], [0xd800, 0xdc00], [0xd845, 0xdddd], [0xdbbb, 0xddee, 0x20], [0xdbff, 0xdfff], [1, 0xe40, 0x20, 9],
    ]

    /// The library's BOCU-1 and the reference: the same bytes, and both read back to the text.
    func roundtrip(_ text: [UInt16], _ number: Int) throws {
        let reference = BOCU1Reference.writeString(text)
        let bytes = try Converter.bocu1.encodeUnits(text)
        #expect(bytes == reference, "text \(number) to BOCU-1")
        #expect(BOCU1Reference.readString(reference) == text, "text \(number) reference back")
        #expect(try Converter.bocu1.decodeUnits(bytes) == text, "text \(number) back")
    }

    @Test func TestBOCU1() throws {
        let strings = BOCU1Tests.strings
        try roundtrip(strings.flatMap { $0 }, 1)
        try roundtrip(strings.flatMap { $0 + $0 }, 2)
        var text: [UInt16] = [], i = 1
        while text.count < 5000 {
            if i >= strings.count { i -= strings.count }
            text += strings[i]
            i += 7
        }
        try roundtrip(text, 3)
    }
}

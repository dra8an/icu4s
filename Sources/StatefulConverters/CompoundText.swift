// X11 compound text ("x11-compound-text"): Latin-1, and escape sequences that switch to one of 19 other character
// sets, which are the tables of other converters (an app with it gets them with it). ICU4C: common/ucnv_ct.cpp.
// ICU4C's ways are kept: a character that no character set has is left out, with no error; and ICU4C does not
// write offsets for this converter, so its offsets are what ucnv_toUnicode and ucnv_fromUnicode make of a
// buffer of zeros: the start of the call; and to Unicode, the offsets of the converters of the tables, relative to
// their piece of input, one after the other from the start of the call on (ICU4C's copy of the arguments for
// them moves on with what they write, and not with the Latin-1 between them).

import Converters
import TableConverters
enum CompoundText {
    static let tableNames: [Int: String] = [1: "icu-internal-compound-s1", 2: "icu-internal-compound-s2", 3: "icu-internal-compound-s3",
                                            4: "icu-internal-compound-d1", 5: "icu-internal-compound-d2", 6: "icu-internal-compound-d3",
                                            7: "icu-internal-compound-d4", 8: "icu-internal-compound-d5", 9: "icu-internal-compound-d6",
                                            10: "icu-internal-compound-d7", 11: "icu-internal-compound-t", 12: "ibm-915_P100-1995",
                                            13: "ibm-916_P100-1995", 14: "ibm-914_P100-1995", 15: "ibm-874_P100-1995", 16: "ibm-912_P100-1995",
                                            17: "ibm-913_P100-2000", 18: "iso-8859_14-1998", 19: "ibm-923_P100-1998"]
    static let escapes: [[UInt8]] = [[0x1B, 0x2D, 0x41], [0x1B, 0x2D, 0x4D], [0x1B, 0x2D, 0x46], [0x1B, 0x2D, 0x47], [0x1B, 0x24, 0x29, 0x41],
                                     [0x1B, 0x24, 0x29, 0x42], [0x1B, 0x24, 0x29, 0x43], [0x1B, 0x24, 0x29, 0x44], [0x1B, 0x24, 0x29, 0x47],
                                     [0x1B, 0x24, 0x29, 0x48], [0x1B, 0x24, 0x29, 0x49], [0x1B, 0x25, 0x47], [0x1B, 0x2D, 0x4C], [0x1B, 0x2D, 0x48],
                                     [0x1B, 0x2D, 0x44], [0x1B, 0x2D, 0x54], [0x1B, 0x2D, 0x42], [0x1B, 0x2D, 0x43], [0x1B, 0x2D, 0x5F], [0x1B, 0x2D, 0x62]]
    static let searchLength = 12, doSearch = -1, invalid = -2

    /// getState: the character set that a code point goes to by ICU4C's lists; -1: search the double-byte ones.
    static func state(_ c: UInt32) -> Int {
        func any(_ items: [ClosedRange<UInt32>]) -> Bool { items.contains { $0.contains(c) } }
        if any([0...0, 9...10, 0x20...0x7F, 0xA0...0xFF]) { return 0 }
        if any([0x102...0x107, 0x10C...0x111, 0x118...0x11B, 0x139...0x13A, 0x13D...0x13E, 0x141...0x144, 0x147...0x147, 0x150...0x151,
                0x154...0x155, 0x158...0x15B, 0x15E...0x165, 0x16E...0x171, 0x179...0x17E, 0x2C7...0x2C7, 0x2D8...0x2D9, 0x2DB...0x2DB,
                0x2DD...0x2DD]) { return 16 }
        if any([0x108...0x10B, 0x11C...0x11D, 0x120...0x121, 0x124...0x127, 0x134...0x135, 0x15C...0x15D, 0x16C...0x16D]) { return 17 }
        if any([0x174...0x177, 0x1E0A...0x1E0B, 0x1E1E...0x1E1F, 0x1E40...0x1E41, 0x1E56...0x1E57, 0x1E60...0x1E61, 0x1E6A...0x1E6B,
                0x1EF2...0x1EF3, 0x1E80...0x1E85]) { return 18 }
        if any([0x152...0x153, 0x178...0x178, 0x20AC...0x20AC]) { return 19 }
        if any([0xE01...0xE3A, 0xE3F...0xE5B]) { return 15 }
        if any([0x100...0x101, 0x112...0x113, 0x116...0x117, 0x122...0x123, 0x128...0x12B, 0x12E...0x12F, 0x136...0x138, 0x13B...0x13C,
                0x145...0x146, 0x14A...0x14D, 0x156...0x157, 0x166...0x16B, 0x172...0x173]) { return 14 }
        if any([0x2BC...0x2BD, 0x384...0x3CE, 0x2015...0x2015]) { return 2 }
        if any([0x60C...0x60C, 0x61B...0x61B, 0x61F...0x61F, 0x621...0x63A, 0x640...0x652, 0x660...0x66D, 0x200B...0x200B, 0xFE70...0xFE72,
                0xFE74...0xFE74, 0xFE76...0xFEBE]) { return 3 }
        if any([0x5D0...0x5EA, 0x2017...0x2017, 0x203E...0x203E]) { return 13 }
        if any([0x401...0x45F, 0x2116...0x2116]) { return 12 }
        if any([0x11E...0x11F, 0x130...0x131, 0x218...0x21B]) { return 1 }
        return doSearch
    }
}

struct CompoundTextToUnicode: ToUnicodeMachine {
    let tables: [Int: MBCSTable]
    var pending: [UInt8] = []
    var current = 0
    /// The state of the table converter, which ICU4C keeps in the converter itself across the character sets.
    var offset = 0, mode = 0

    init(_ tables: [Int: MBCSTable]) { self.tables = tables }

    /// As ICU4C: the character set stays; the common state of a converter goes.
    mutating func reset() { (pending, offset, mode) = ([], 0, 0) }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let callStart = position, before = out.units.count
        var written: [Int32] = [], cursor = 0
        var at = position
        var error: ConversionError?
        defer {
            position = at
            // ICU4C's offsets: zeros, those of the table converter from the start of the call, and the start added.
            if out.keepsOffsets {
                for k in before..<out.units.count {
                    let v = k - before < written.count ? Int(written[k - before]) : 0
                    out.offsets[k] = Int32(v >= 0 ? v + callStart : v)
                }
            }
        }
        loop: while at < source.count {
            let byte = pending.isEmpty ? source[at] : pending[0]
            if byte == 0x1B {
                // findStateFromEscSeq.
                var found = CompoundText.invalid, truncated = false
                for (i, sequence) in CompoundText.escapes.enumerated() {
                    var match = true
                    for n in 0..<sequence.count {
                        if n < pending.count {
                            if pending[n] != sequence[n] { match = false; break }
                        } else if at + n - pending.count >= source.count {
                            truncated = true
                            match = false
                            break
                        } else if source[at + n - pending.count] != sequence[n] {
                            match = false
                            break
                        }
                    }
                    if match {
                        found = i
                        break
                    }
                }
                if truncated {
                    pending += source[at...]
                    at = source.count
                    break loop
                }
                if found == CompoundText.invalid {
                    if pending.isEmpty { at += 1 }
                    error = .illegalCharacter
                    return error
                }
                current = found
                at += CompoundText.escapes[found].count - pending.count
                pending = []
            }
            if current == 0 {
                while at < source.count && source[at] != 0x1B {
                    out.append(UInt16(source[at]), -1)
                    at += 1
                }
            } else if at < source.count {
                var end = at + 1
                while end < source.count && source[end] != 0x1B { end += 1 }
                var machine = MBCSToUnicode(tables[current]!, gb18030: false)
                (machine.pending, machine.offset, machine.mode) = (pending, offset, mode)
                let segmentStart = at, unitsBefore = out.units.count
                error = machine.toUnicode(Array(source[0..<end]), &at, flush: flush, &out)
                (pending, offset, mode) = (machine.pending, machine.offset, machine.mode)
                // The offsets of the table converter, relative to its piece, written where the last ones ended.
                for o in out.keepsOffsets ? out.offsets[unitsBefore...] : [] {
                    let value = o >= 0 ? o - Int32(segmentStart) : o
                    if cursor < written.count { written[cursor] = value } else { written.append(value) }
                    cursor += 1
                }
                if error != nil { return error }
            }
        }
        return nil
    }
}

struct CompoundTextFromUnicode: FromUnicodeMachine {
    let tables: [Int: MBCSTable]
    let useFallback: Bool
    var pending: UInt32 = 0
    var current = 0

    init(_ tables: [Int: MBCSTable], useFallback: Bool) { (self.tables, self.useFallback) = (tables, useFallback) }

    /// As ICU4C: the character set stays.
    mutating func reset() { pending = 0 }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        let callStart = position
        var at = position
        defer { position = at }
        var resumed = pending
        pending = 0
        while resumed != 0 || at < source.count {
            var c: UInt32
            if resumed != 0 {
                c = resumed
                resumed = 0
            } else {
                c = UInt32(source[at])
                at += 1
            }
            if c & 0xF800 == 0xD800 {
                if c & 0x400 == 0 {
                    guard at < source.count else {
                        pending = c
                        return nil
                    }
                    guard source[at] & 0xFC00 == 0xDC00 else {
                        pending = c
                        return .illegalCharacter
                    }
                    c = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    at += 1
                } else {
                    pending = c
                    return .illegalCharacter
                }
            }
            var bytes: [UInt8] = []
            let state = CompoundText.state(c)
            if state != CompoundText.doSearch && current != state {
                current = state
                bytes += CompoundText.escapes[state]
            }
            func append(_ length: Int, _ value: UInt32) {
                for n in stride(from: length - 1, through: 0, by: -1) { bytes.append(UInt8((value >> UInt32(n * 8)) & 0xFF)) }
            }
            if state == CompoundText.doSearch {
                for i in 1..<CompoundText.searchLength {
                    let (length, value) = tables[i]!.fromUChar32(c, useFallback: useFallback)
                    if length > 0 {
                        if current != i {
                            current = i
                            bytes += CompoundText.escapes[i]
                        }
                        append(length, value)
                        break
                    }
                }
            } else if state == 0 {
                bytes.append(UInt8(c & 0xFF))
            } else {
                let (length, value) = tables[current]!.fromUChar32(c, useFallback: useFallback)
                if length > 0 { append(length, value) }
            }
            for byte in bytes { out.append(byte, callStart) }
        }
        return nil
    }
}

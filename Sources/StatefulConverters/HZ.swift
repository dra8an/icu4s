// HZ (RFC 1843): ASCII, and GB 2312 in 7 bits between "~{" and "~}"; "~~" is "~", and "~" with a line feed is
// nothing. ICU4C: common/ucnvhz.cpp. The GB 2312 characters come from the table of ICU4C's "GBK"
// (windows-936-2000), which an app with HZ gets with it.

import Converters
import TableConverters
struct HZToUnicode: ToUnicodeMachine {
    let gb: MBCSTable
    var pending: [UInt8] = []
    /// After "~" (ICU4C's mode), in GB 2312 (isStateDBCS), after a shift with nothing yet (isEmptySegment).
    var afterTilde = false, inDBCS = false, emptySegment = false
    /// A lead byte that waits for its trail (ICU4C's toUnicodeStatus); not an error at the end, as in ICU4C.
    var lead: UInt8?

    init(_ gb: MBCSTable) { self.gb = gb }

    mutating func reset() {
        (pending, afterTilde, inDBCS, emptySegment, lead) = ([], false, false, false, nil)
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let start = position
        var at = position
        // ICU4C's offsets are relative to the call, so a character that began in an earlier call has none.
        func offset(_ back: Int) -> Int { at - back >= start ? at - back : -1 }
        defer { position = at }
        while at < source.count {
            let byte = source[at]
            at += 1
            var unit: UInt32
            var errorBytes: [UInt8]
            if afterTilde {
                afterTilde = false
                switch byte {
                case 0x0A:
                    continue
                case 0x7E:
                    out.append(0x7E, offset(2))
                    emptySegment = false
                    continue
                case 0x7B, 0x7D:
                    inDBCS = byte == 0x7B
                    if emptySegment {
                        emptySegment = false
                        pending = [0x7E, byte]
                        return .illegalEscapeSequence
                    }
                    emptySegment = true
                    continue
                default:
                    emptySegment = false
                    if inDBCS ? (0x21...0x7E).contains(byte) : byte <= 0x7F {
                        pending = [0x7E]
                        at -= 1
                    } else {
                        pending = [0x7E, byte]
                    }
                    return .illegalEscapeSequence
                }
            } else if inDBCS {
                guard let first = lead else {
                    if byte == 0x7E {
                        afterTilde = true
                    } else {
                        lead = byte
                        emptySegment = false
                    }
                    continue
                }
                lead = nil
                unit = 0xFFFF
                let leadIsOk = (0x21...0x7D).contains(first), trailIsOk = (0x21...0x7E).contains(byte)
                if leadIsOk && trailIsOk {
                    unit = gb.simpleGetNextUChar(first + 0x80, byte + 0x80, count: 2)
                    errorBytes = [first, byte]
                } else if trailIsOk {
                    at -= 1
                    errorBytes = [first]
                } else {
                    errorBytes = [first, byte]
                }
            } else {
                if byte == 0x7E {
                    afterTilde = true
                    continue
                }
                unit = byte <= 0x7F ? UInt32(byte) : 0xFFFF
                emptySegment = false
                errorBytes = [byte]
            }
            if unit < 0xFFFE {
                out.append(UInt16(unit), offset(inDBCS ? 2 : 1))
            } else {
                pending = errorBytes
                return unit == 0xFFFE ? .invalidCharacter : .illegalCharacter
            }
        }
        return nil
    }
}

struct HZFromUnicode: FromUnicodeMachine {
    let gb: MBCSTable
    let useFallback: Bool
    var pending: UInt32 = 0
    /// In GB 2312 (isTargetUCharDBCS), and whether a shift was written yet (isEscapeAppended).
    var inDBCS = false, shiftWritten = false

    init(_ gb: MBCSTable, useFallback: Bool) { (self.gb, self.useFallback) = (gb, useFallback) }

    mutating func reset() { (pending, inDBCS, shiftWritten) = (0, false, false) }

    mutating func writeSubstitute(subChar: [UInt8], subChar1: UInt8, invalid: [UInt16], offset: Int, out: inout BytesOutput) -> Bool {
        if inDBCS {
            out.append(0x7E, offset)
            out.append(0x7D, offset)
            inDBCS = false
        }
        out.append(subChar.first ?? 0x1A, offset)
        return true
    }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        var at = position
        defer { position = at }
        var c: UInt32
        if pending != 0 {
            c = pending
            pending = 0
            // A lead surrogate from an earlier call: only a trail can follow, and HZ has no supplementary characters.
            // ICU4C (goto getTrail) then sets the code point of the error from a variable that is still 0: with no
            // trail, the error is U+0000, and with no input the lead surrogate is lost.
            guard at < source.count else { return nil }
            if source[at] & 0xFC00 == 0xDC00 {
                pending = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                at += 1
                return .invalidCharacter
            }
            return .illegalCharacter
        }
        while at < source.count {
            c = UInt32(source[at])
            at += 1
            let offset = at - 1
            if c == 0x7E {
                out.append(0x7E, offset)
                out.append(0x7E, offset)
                continue
            }
            var value: UInt32? = nil
            if c <= 0x7F {
                value = c
            } else {
                let (length, bytes) = gb.fromUChar32(c, useFallback: useFallback)
                if length == 2 && (0xA1A1...0xFDFE).contains(bytes) && (0xA1...0xFE).contains(bytes & 0xFF) { value = bytes - 0x8080 }
            }
            if let value {
                let wasDBCS = inDBCS
                inDBCS = value > 0xFF
                if wasDBCS != inDBCS || !shiftWritten {
                    out.append(0x7E, offset)
                    out.append(inDBCS ? 0x7B : 0x7D, offset)
                    shiftWritten = true
                }
                if inDBCS { out.append(UInt8(value >> 8), offset) }
                out.append(UInt8(value & 0xFF), offset)
                continue
            }
            if c & 0xF800 == 0xD800 {
                if c & 0x400 == 0 {
                    guard at < source.count else {
                        pending = c
                        return nil
                    }
                    if source[at] & 0xFC00 == 0xDC00 {
                        pending = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                        at += 1
                        return .invalidCharacter
                    }
                }
                pending = c
                return .illegalCharacter
            }
            pending = c
            return .invalidCharacter
        }
        return nil
    }
}

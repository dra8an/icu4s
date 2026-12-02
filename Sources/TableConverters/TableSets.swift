// The sets of the code points of the converters with a mapping table (ucnv_getUnicodeSet; overnight T11: moved from the
// product Converters).

import Converters
import Core

extension MBCSTable {
    /// ucnv_MBCSGetFilteredUnicodeSetForUnicode, with ucnv_extGetUnicodeSet.
    package func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ filter: SetFilter) {
        let maxStage1 = unicodeMask & MBCS.hasSupplementary != 0 ? 0x440 : 0x40
        var c: UInt32 = 0
        if outputType == MBCS.output1 {
            let minValue: UInt32 = kind == .roundtrip ? 0xf00 : 0x800
            for st1 in 0..<maxStage1 {
                let st2 = fromUTable.u16(2 * st1)
                guard st2 > maxStage1 else {
                    c += 1024
                    continue
                }
                for i in 0..<64 {
                    let st3 = fromUTable.u16(2 * (st2 + i))
                    guard st3 != 0 else {
                        c += 16
                        continue
                    }
                    for k in 0..<16 {
                        if result(st3 + k) >= minValue { builder.add(c) }
                        c += 1
                    }
                }
            }
        } else {
            let useFallback = kind == .roundtripAndFallback
            let multiplier = outputType == MBCS.output3 || outputType == MBCS.output4EUC ? 3 : outputType == MBCS.output4 ? 4 : 2
            for st1 in 0..<maxStage1 {
                let st2 = fromUTable.u16(2 * st1)
                guard st2 > maxStage1 >> 1 else {
                    c += 1024
                    continue
                }
                for i in 0..<64 {
                    var st3 = fromUTable.u32(4 * (st2 + i))
                    guard st3 != 0 else {
                        c += 16
                        continue
                    }
                    var at = multiplier * 16 * Int(st3 & 0xffff)
                    st3 >>= 16
                    for _ in 0..<16 {
                        let roundtrip = st3 & 1 != 0
                        switch filter {
                        case .none:
                            if roundtrip {
                                builder.add(c)
                            } else if useFallback {
                                var b = 0
                                for k in 0..<multiplier { b |= fromUBytes.u8(at + k) }
                                if b != 0 { builder.add(c) }
                            }
                        case .dbcsOnly:
                            if (roundtrip || useFallback) && fromUBytes.u16(at) >= 0x100 { builder.add(c) }
                        case .iso2022CN:
                            let value = fromUBytes.u8(at)
                            if (roundtrip || useFallback) && (value == 0x81 || value == 0x82) { builder.add(c) }
                        case .shiftJIS:
                            let value = fromUBytes.u16(at)
                            if (roundtrip || useFallback) && value >= 0x8140 && value <= 0xeffc { builder.add(c) }
                        case .gr94DBCS, .hz:
                            let value = fromUBytes.u16(at)
                            let top = filter == .hz ? 0xfdfe : 0xfefe
                            if (roundtrip || useFallback) && (0xa1a1...top).contains(value) && (0xa1...0xfe).contains(value & 0xff) { builder.add(c) }
                        }
                        // ICU4C moves on by the size of a value, which each filter knows for its table.
                        at += filter == .none ? multiplier : filter == .iso2022CN ? 3 : 2
                        st3 >>= 1
                        c += 1
                    }
                }
            }
        }
        if let ext { ExtensionTable(cx: ext).addUnicodeSet(&builder, kind, filter, dbcsOnly: outputType == MBCS.outputDBCSOnly) }
    }

    /// ucnv_MBCSGetUnicodeSetForUnicode.
    package func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind) {
        addUnicodeSet(&builder, kind, outputType == MBCS.outputDBCSOnly ? .dbcsOnly : .none)
    }
}

extension ExtensionTable {
    /// extSetUseMapping: the roundtrip flag is 1 << 31, the reserved bits 0x20000000.
    package static func useForSet(_ kind: UnicodeSetKind, _ minLength: Int, _ value: UInt32) -> Bool {
        if kind == .roundtrip {
            if value & (0x80000000 | 0x20000000) != 0x80000000 { return false }
        } else if value & 0x20000000 != 0 {
            return false
        }
        return Int((value >> 24) & 0x1f) >= minLength
    }

    /// ucnv_extGetUnicodeSetString.
    package func addStrings(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ minLength: Int, _ firstCP: UInt32, _ s: [UInt16], _ section: Int) {
        let uchars = array(5).advanced(by: 2 * section), values = array(6).advanced(by: 4 * section)
        let count = uchars.u16(0)
        if ExtensionTable.useForSet(kind, minLength, values.u32(0)) {
            if s.count == (firstCP > 0xffff ? 2 : 1) { builder.add(firstCP) } else { builder.addString(s) }
        }
        for i in 0..<count {
            let unit = UInt16(uchars.u16(2 + 2 * i))
            let value = values.u32(4 + 4 * i)
            if value == 0 { continue }
            if value >> 24 == 0 {
                addStrings(&builder, kind, minLength, firstCP, s + [unit], Int(value))
            } else if ExtensionTable.useForSet(kind, minLength, value) {
                builder.addString(s + [unit])
            }
        }
    }

    /// ucnv_extGetUnicodeSet.
    package func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ filter: SetFilter, dbcsOnly: Bool) {
        let stage12 = array(10), stage3 = array(13), stage3b = array(15)
        let stage1Length = index(11)
        let minLength = filter == .iso2022CN ? 3 : dbcsOnly || filter != .none ? 2 : 1
        var c: UInt32 = 0
        for st1 in 0..<stage1Length {
            let st2 = stage12.u16(2 * st1)
            guard st2 > stage1Length else {
                c += 1024
                continue
            }
            for i in 0..<64 {
                let st3 = stage12.u16(2 * (st2 + i)) << 2
                guard st3 != 0 else {
                    c += 16
                    continue
                }
                for k in 0..<16 {
                    defer { c += 1 }
                    let value = stage3b.u32(4 * stage3.u16(2 * (st3 + k)))
                    if value == 0 { continue }
                    if value >> 24 == 0 {
                        let s: [UInt16] = c > 0xffff ? [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))] : [UInt16(c)]
                        addStrings(&builder, kind, minLength, c, s, Int(value))
                        continue
                    }
                    guard ExtensionTable.useForSet(kind, minLength, value) else { continue }
                    let length = (value >> 24) & 0x1f, data = value & 0xffffff
                    switch filter {
                    case .iso2022CN:
                        if !(length == 3 && data <= 0x82ffff) { continue }
                    case .shiftJIS:
                        if !(length == 2 && data >= 0x8140 && data <= 0xeffc) { continue }
                    case .gr94DBCS, .hz:
                        let top: UInt32 = filter == .hz ? 0xfdfe : 0xfefe
                        if !(length == 2 && (0xa1a1...top).contains(data) && (0xa1...0xfe).contains(data & 0xff)) { continue }
                    default:
                        break
                    }
                    builder.add(c)
                }
            }
        }
    }
}

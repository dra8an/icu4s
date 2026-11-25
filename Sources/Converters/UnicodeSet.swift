// The Unicode set of a converter (ICU4C: ucnv_getUnicodeSet, with each converter's getUnicodeSet): the code points,
// and the strings, that the converter can write and read back; with fallbacks, also those that it only writes.

/// The set that ucnv_getUnicodeSet fills: code points as ranges in rising order, and strings (of the extension
/// tables: more than one code point that are one character of the charset), sorted.
public struct ConverterUnicodeSet: Sendable, Equatable {
    /// The code points of the set, as ranges in rising order.
    public var ranges: [ClosedRange<UInt32>]
    /// The strings of the set, in UTF-16, sorted: more than one code point that are one character of the charset.
    public var strings: [[UInt16]]
}

/// Which set: ICU4C's UCNV_ROUNDTRIP_SET and UCNV_ROUNDTRIP_AND_FALLBACK_SET.
public enum UnicodeSetKind: Sendable {
    /// What the converter writes and reads back the same (UCNV_ROUNDTRIP_SET).
    case roundtrip
    /// Also what it only writes, with a fallback mapping (UCNV_ROUNDTRIP_AND_FALLBACK_SET).
    case roundtripAndFallback
}

/// The filters of ICU4C (UConverterSetFilter): which mappings of a table go to the set of a converter with states.
enum SetFilter {
    case none, dbcsOnly, iso2022CN, shiftJIS, gr94DBCS, hz
}

/// A set being filled (ICU4C's USetAdder).
struct UnicodeSetBuilder {
    var bits = [UInt64](repeating: 0, count: 0x110000 / 64)
    var strings = Set<[UInt16]>()

    mutating func add(_ c: UInt32) { bits[Int(c >> 6)] |= 1 << (c & 63) }
    mutating func add(_ range: ClosedRange<UInt32>) { for c in range { add(c) } }
    mutating func remove(_ c: UInt32) { bits[Int(c >> 6)] &= ~(1 << (c & 63)) }
    mutating func remove(_ range: ClosedRange<UInt32>) { for c in range { remove(c) } }
    mutating func addString(_ s: [UInt16]) { strings.insert(s) }

    var set: ConverterUnicodeSet {
        var ranges: [ClosedRange<UInt32>] = []
        var start: UInt32?
        for c in UInt32(0)...0x110000 {
            let has = c < 0x110000 && bits[Int(c >> 6)] & (1 << (c & 63)) != 0
            if has && start == nil { start = c }
            if !has, let s = start {
                ranges.append(s...(c - 1))
                start = nil
            }
        }
        // ICU4C's UnicodeSet adds a string of one code point as the code point; the rest sort by code units.
        var codePoints = ranges
        var rest: [[UInt16]] = []
        for s in strings {
            if s.count == 1 || (s.count == 2 && s[0] & 0xFC00 == 0xD800 && s[1] & 0xFC00 == 0xDC00) {
                let c = s.count == 1 ? UInt32(s[0]) : (UInt32(s[0]) << 10) + UInt32(s[1]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                if !codePoints.contains(where: { $0.contains(c) }) { codePoints.append(c...c) }
            } else {
                rest.append(s)
            }
        }
        if codePoints.count != ranges.count {
            var merged = UnicodeSetBuilder()
            for range in codePoints { merged.add(range) }
            codePoints = merged.set.ranges
        }
        return ConverterUnicodeSet(ranges: codePoints, strings: rest.sorted { $0.lexicographicallyPrecedes($1) })
    }
}

extension MBCSTable {
    /// ucnv_MBCSGetFilteredUnicodeSetForUnicode, with ucnv_extGetUnicodeSet.
    func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ filter: SetFilter) {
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
    func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind) {
        addUnicodeSet(&builder, kind, outputType == MBCS.outputDBCSOnly ? .dbcsOnly : .none)
    }
}

extension ExtensionTable {
    /// extSetUseMapping: the roundtrip flag is 1 << 31, the reserved bits 0x20000000.
    static func useForSet(_ kind: UnicodeSetKind, _ minLength: Int, _ value: UInt32) -> Bool {
        if kind == .roundtrip {
            if value & (0x80000000 | 0x20000000) != 0x80000000 { return false }
        } else if value & 0x20000000 != 0 {
            return false
        }
        return Int((value >> 24) & 0x1f) >= minLength
    }

    /// ucnv_extGetUnicodeSetString.
    func addStrings(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ minLength: Int, _ firstCP: UInt32, _ s: [UInt16], _ section: Int) {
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
    func addUnicodeSet(_ builder: inout UnicodeSetBuilder, _ kind: UnicodeSetKind, _ filter: SetFilter, dbcsOnly: Bool) {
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

extension ISO2022Setup {
    /// _ISO_2022_GetUnicodeSet.
    func unicodeSet(_ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        switch self.kind {
        case .jp:
            builder.add(0xa5)
            builder.add(0x203e)
            builder.add(CS.jpMasks[version] & CS.mask(CS.iso88591) != 0 ? 0...0xff : 0...0x7f)
            if version == 3 || version == 4 || kind == .roundtripAndFallback { builder.add(0xff61...0xff9f) }
        case .cn:
            builder.add(0...0x7f)
        case .kr:
            korean!.addUnicodeSet(&builder, kind)
        }
        for (number, table) in tables.pairs where !(self.kind == .kr && number == 0) {
            let filter: SetFilter
            if self.kind == .jp && number == CS.jisx208 {
                filter = .shiftJIS
            } else if self.kind == .cn && version == 0 && number == CS.cns11643 {
                filter = .iso2022CN
            } else if self.kind == .jp && number == CS.ksc5601 {
                filter = .gr94DBCS
            } else {
                filter = .none
            }
            table.addUnicodeSet(&builder, kind, filter)
        }
        // ISO 2022 does not convert SO, SI, ESC and the C1 controls.
        builder.remove(0x0e)
        builder.remove(0x0f)
        builder.remove(0x1b)
        builder.remove(0x80...0x9f)
        return builder.set
    }
}

enum StatefulSets {
    /// _HZ_GetUnicodeSet.
    static func hz(_ gb: MBCSTable, _ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        builder.add(0...0x7f)
        gb.addUnicodeSet(&builder, kind, .hz)
        return builder.set
    }

    /// _ISCIIGetUnicodeSet.
    static let iscii: ConverterUnicodeSet = {
        var builder = UnicodeSetBuilder()
        builder.add(0...0xA0)
        for script in 0...8 {
            let mask = ISCII.initial[script].1
            for index in 0..<0x80 where ISCIITables.validity[index] & mask != 0 || (script == 6 && index == 0x31) {
                builder.add(UInt32(index + script * 0x80 + 0x900))
            }
        }
        for c: UInt32 in [0x0964, 0x0965, 0x200C, 0x200D] { builder.add(c) }
        return builder.set
    }()

    /// _CompoundText_GetUnicodeSet.
    static func compoundText(_ tables: [Int: MBCSTable], _ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        for i in 1..<20 { tables[i]!.addUnicodeSet(&builder, kind) }
        for c: UInt32 in [0, 9, 0xA] { builder.add(c) }
        builder.add(0x20...0x7F)
        builder.add(0xA0...0xFF)
        return builder.set
    }
}


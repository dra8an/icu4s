// The converters with a mapping table (ICU4C: common/ucnvmbcs.cpp for the base table, common/ucnv_ext.cpp for the
// extension table). The data is ICU4C's own (.cnv after its data header), made by DataBuild/makeconv.py from
// ICU4C's mapping files: a state table for the bytes, 16-bit code units and fallbacks to Unicode, a 3-stage trie
// from Unicode, and an extension table for what does not fit (more than one code point, more bytes, fallbacks).
//
// ICU4C has fast paths for single-byte tables and UTF-8-friendly tables; they give the same results as its
// general code, which is what is ported here (`encodeMapped` is a fast path of icu4s's own, for `Converter.encode` of
// a text whose characters a single- or double-byte table all maps; it shares the lookup with the machine). Not ported: the options KEIS, JEF and JIPS (no data of ICU4C has
// such a converter).

import Converters
import Core

/// A reader of little-endian numbers in place.
package struct RawBytes: @unchecked Sendable {
    package let base: UnsafeRawPointer
    package func u8(_ at: Int) -> Int { Int(base.load(fromByteOffset: at, as: UInt8.self)) }
    package func u16(_ at: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))) }
    package func u32(_ at: Int) -> UInt32 { UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
    package func advanced(by count: Int) -> RawBytes { RawBytes(base: base + count) }
}

package enum MBCS {
    package static let validDirect16 = 0, validDirect20 = 1, fallbackDirect16 = 2, fallbackDirect20 = 3, valid16 = 4, valid16Pair = 5
    package static let unassigned = 6, illegal = 7, changeOnly = 8
    package static let output1 = 0, output2 = 1, output3 = 2, output4 = 3, output3EUC = 8, output4EUC = 9, output2SISO = 12, outputExtOnly = 14
    package static let outputDBCSOnly = 0xdb
    package static let hasSupplementary = 1, hasSurrogates = 2
    package static let si: UInt8 = 0x0f, so: UInt8 = 0x0e

    package static func isPrivateUse(_ c: UInt32) -> Bool { c &- 0xe000 < 0x1900 || c &- 0xf0000 < 0x20000 }

    /// The ranges of GB 18030 that are 4-byte sequences in a row: Unicode start, end; linear start, end.
    package static let gb18030Ranges: [(UInt32, UInt32, UInt32, UInt32)] = {
        func linear(_ x: UInt32) -> UInt32 { ((((x >> 24) * 10 + ((x >> 16) & 0xff)) * 126 + ((x >> 8) & 0xff)) * 10) + (x & 0xff) }
        return [(0x10000, 0x10FFFF, linear(0x90308130), linear(0xE3329A35)), (0x9FA6, 0xD7FF, linear(0x82358F33), linear(0x8336C738)),
                (0x0452, 0x1E3E, linear(0x8130D330), linear(0x8135F436)), (0x1E40, 0x200F, linear(0x8135F438), linear(0x8136A531)),
                (0xE865, 0xF92B, linear(0x8336D030), linear(0x84308534)), (0x2643, 0x2E80, linear(0x8137A839), linear(0x8138FD38)),
                (0xFA2A, 0xFE2F, linear(0x84309C38), linear(0x84318537)), (0x3CE1, 0x4055, linear(0x8231D438), linear(0x8232AF32)),
                (0x361B, 0x3917, linear(0x8230A633), linear(0x8230F237)), (0x49B8, 0x4C76, linear(0x8234A131), linear(0x8234E733)),
                (0x4160, 0x4336, linear(0x8232C937), linear(0x8232F837)), (0x478E, 0x4946, linear(0x8233E838), linear(0x82349638)),
                (0x44D7, 0x464B, linear(0x8233A339), linear(0x8233C931)), (0xFFE6, 0xFFFF, linear(0x8431A234), linear(0x8431A439))]
    }()
    package static let linearBase: UInt32 = (((0x81 * 10 + 0x30) * 126 + 0x81) * 10) + 0x30
}

/// One converter's tables (ICU4C's UConverterStaticData and UConverterMBCSTable). A class (S2, 2026-11-24): every
/// machine of the converter shares it, where the struct was copied into each one. Only its initializer and `swapLFNL`
/// (on a new table, before any converter has it) change it.
package final class MBCSTable: @unchecked Sendable {
    // The static data.
    package let name: String
    package let staticType: Int, minBytes: Int, maxBytes: Int, codepage: Int, platform: Int
    package let subChar: [UInt8], subChar1: UInt8
    // The tables.
    var outputType: Int
    var stateTable: [UInt32]
    var countStates: Int
    var dbcsOnlyState = 0
    package let toUFallbacks: RawBytes, countToUFallbacks: Int
    package let unicodeCodeUnits: RawBytes
    package let fromUTable: RawBytes
    var fromUBytes: RawBytes
    package let unicodeMask: Int
    package let ext: RawBytes?
    /// With the option swaplfnl: the places of the results from Unicode of LF and NL, which are swapped.
    var swappedResults: (lf: Int, nl: Int)?

    /// The state table and the output type, for the converters with states (overnight T11: the stored properties stay
    /// internal, so that the optimizer drops the dynamic checks of exclusive access on them).
    package var states: [UInt32] { stateTable }
    package var outputKind: Int { outputType }

    /// The data of a converter; `base`: for an extension-only converter, the data of the converter that it extends.
    package init?(_ data: RawBytes, base: (String) -> RawBytes?) {
        var nameBytes: [UInt8] = []
        for i in 0..<60 {
            let byte = UInt8(data.u8(4 + i))
            if byte == 0 { break }
            nameBytes.append(byte)
        }
        name = String(decoding: nameBytes, as: UTF8.self)
        staticType = Int(Int8(truncatingIfNeeded: data.u8(69)))
        codepage = Int(Int32(bitPattern: data.u32(64)))
        platform = Int(Int8(truncatingIfNeeded: data.u8(68)))
        minBytes = data.u8(70)
        maxBytes = data.u8(71)
        subChar = (0..<data.u8(76)).map { UInt8(data.u8(72 + $0)) }
        subChar1 = UInt8(data.u8(80))
        let raw = data.advanced(by: 100)
        guard raw.u8(0) == 4 || raw.u8(0) == 5 else { return nil }
        let headerLength = raw.u8(0) == 4 ? 8 : Int(raw.u32(32) & 0x3f)
        let flags = raw.u32(24)
        outputType = Int(flags & 0xff)
        ext = flags >> 8 != 0 ? raw.advanced(by: Int(flags >> 8)) : nil
        if outputType == MBCS.outputExtOnly {
            // An extension-only converter: the base tables of another converter, with its own extension table.
            var baseName: [UInt8] = []
            var at = headerLength * 4
            while raw.u8(at) != 0 {
                baseName.append(UInt8(raw.u8(at)))
                at += 1
            }
            guard let baseData = base(String(decoding: baseName, as: UTF8.self)), let baseTable = MBCSTable(baseData, base: { _ in nil }),
                  baseTable.staticType == 2 else { return nil }
            (stateTable, countStates) = (baseTable.stateTable, baseTable.countStates)
            (toUFallbacks, countToUFallbacks, unicodeCodeUnits) = (baseTable.toUFallbacks, baseTable.countToUFallbacks, baseTable.unicodeCodeUnits)
            (fromUTable, fromUBytes, unicodeMask) = (baseTable.fromUTable, baseTable.fromUBytes, baseTable.unicodeMask)
            outputType = baseTable.outputType
            // A DBCS version of a base converter that also has single bytes.
            if staticType == 1 || (staticType == 2 && minBytes >= 2) {
                if baseTable.outputType == MBCS.output2SISO {
                    let entry = stateTable[0xe]
                    if entry & 0x80000000 != 0 && (entry >> 20) & 0xf == UInt32(MBCS.changeOnly) && (entry >> 24) & 0x7f != 0 {
                        dbcsOnlyState = Int((entry >> 24) & 0x7f)
                        outputType = MBCS.outputDBCSOnly
                    }
                } else if baseTable.staticType == 2 && baseTable.minBytes == 1 && baseTable.maxBytes == 2 && countStates <= 127 {
                    // All single-byte final entries go to a new all-illegal state.
                    for i in 0..<256 where stateTable[i] & 0x80000000 != 0 { stateTable[i] = UInt32(countStates) << 24 }
                    stateTable += [UInt32](repeating: 0x80000000 | UInt32(MBCS.illegal) << 20, count: 256)
                    countStates += 1
                    outputType = MBCS.outputDBCSOnly
                }
            }
        } else {
            countStates = Int(raw.u32(4))
            countToUFallbacks = Int(raw.u32(8))
            stateTable = (0..<countStates * 256).map { raw.u32(headerLength * 4 + 4 * $0) }
            toUFallbacks = raw.advanced(by: headerLength * 4 + countStates * 1024)
            unicodeCodeUnits = raw.advanced(by: Int(raw.u32(12)))
            fromUTable = raw.advanced(by: Int(raw.u32(16)))
            fromUBytes = raw.advanced(by: Int(raw.u32(20)))
            unicodeMask = data.u8(79) & 3
        }
    }

    /// ucnv_MBCSSimpleGetNextUChar: the code point of exactly these bytes; 0xfffe: unassigned, 0xffff: illegal.
    /// (The converters with states read the bytes of their character sets with it.)
    /// The bytes are values, not an array (S2, 2026-11-28: an array of 1 to 3 bytes was made for each character of
    /// ISO-2022, HZ and LMBCS): `count` of `b0`, `b1`, `b2`.
    package func simpleGetNextUChar(_ b0: UInt8, _ b1: UInt8 = 0, _ b2: UInt8 = 0, count: Int) -> UInt32 {
        guard count > 0 else { return 0xffff }
        var offset = 0, state = dbcsOnlyState, i = 0
        var c: UInt32
        while true {
            let entry = stateTable[state * 256 + Int(i == 0 ? b0 : i == 1 ? b1 : b2)]
            i += 1
            if entry & 0x80000000 == 0 {
                state = Int(entry >> 24)
                offset += Int(entry & 0xffffff)
                if i == count { return 0xffff }
                continue
            }
            let action = Int((entry >> 20) & 0xf)
            switch action {
            case MBCS.valid16:
                offset += Int(entry & 0xffff)
                c = UInt32(unicodeCodeUnits.u16(2 * offset))
                if c == 0xfffe { c = fallback(offset) }
            case MBCS.validDirect16, MBCS.fallbackDirect16:
                c = entry & 0xffff
            case MBCS.valid16Pair:
                offset += Int(entry & 0xffff)
                c = UInt32(unicodeCodeUnits.u16(2 * offset))
                let next = UInt32(unicodeCodeUnits.u16(2 * (offset + 1)))
                if c < 0xd800 {
                } else if c <= 0xdfff {
                    c = ((c & 0x3ff) << 10) + next + (0x10000 - 0xdc00)
                } else if c & 0xfffe == 0xe000 {
                    c = next
                } else if c == 0xffff {
                    return 0xffff
                } else {
                    c = 0xfffe
                }
            case MBCS.validDirect20, MBCS.fallbackDirect20:
                c = 0x10000 + (entry & 0xfffff)
            case MBCS.unassigned:
                c = 0xfffe
            default:
                return 0xffff
            }
            break
        }
        if i != count { return 0xffff }
        if c == 0xfffe, let ext {
            // ucnv_extSimpleMatchToU.
            let bytes = Array([b0, b1, b2].prefix(count))   // only here, where the table has no value
            let (match, value) = ExtensionTable(cx: ext).matchToU(sisoState: -1, pre: bytes, src: [], flush: true)
            return match == count && value <= 0x2fffff ? value - 0x1f0000 : 0xfffe
        }
        return c
    }

    /// ucnv_MBCSFromUChar32: the bytes of a code point as a number, and their count; 0: none, -1: a table type that
    /// ICU4C does not do here.
    package func fromUChar32(_ c: UInt32, useFallback: Bool) -> (length: Int, value: UInt32) {
        if c <= 0xffff || unicodeMask & MBCS.hasSupplementary != 0 {
            if outputType == MBCS.output1 {
                let value = singleResult(c)
                if value >= (useFallback ? 0x800 : 0xc00) { return (1, value & 0xff) }
            } else {
                guard outputType == MBCS.output2 else { return (-1, 0) }
                let stage2Entry = stage2(c)
                let value = value2(stage2Entry, c)
                if stage2Entry & (1 << (16 + (c & 0xf))) != 0 || ((useFallback || MBCS.isPrivateUse(c)) && value != 0) {
                    return (value <= 0xff ? 1 : 2, value)
                }
            }
        }
        if let ext {
            // ucnv_extSimpleMatchFromU.
            let (match, value) = ExtensionTable(cx: ext).matchFromU(firstCP: c, pre: [], src: [], useFallback: useFallback, flush: true)
            let length = Int((value >> 24) & 0x1f)
            if match >= 2 && length <= 3 { return (length, value & 0xffffff) }
        }
        return (0, 0)
    }

    /// ucnv_MBCSGetFallback: the fallback to Unicode at an offset, or 0xfffe.
    package func fallback(_ offset: Int) -> UInt32 {
        var start = 0, limit = countToUFallbacks
        guard limit > 0 else { return 0xfffe }
        while start < limit - 1 {
            let i = (start + limit) / 2
            if offset < Int(toUFallbacks.u32(8 * i)) { limit = i } else { start = i }
        }
        return Int(toUFallbacks.u32(8 * start)) == offset ? toUFallbacks.u32(8 * start + 4) : 0xfffe
    }

    package func stage2(_ c: UInt32) -> UInt32 {
        let i1 = fromUTable.u16(2 * Int(c >> 10))
        return fromUTable.u32(4 * (i1 + Int((c >> 4) & 0x3f)))
    }
    package func index2(_ stage2Entry: UInt32, _ c: UInt32) -> Int { 16 * Int(stage2Entry & 0xffff) + Int(c & 0xf) }
    package func value2(_ stage2Entry: UInt32, _ c: UInt32) -> UInt32 { result(index2(stage2Entry, c)) }
    package func singleIndex(_ c: UInt32) -> Int {
        let i1 = fromUTable.u16(2 * Int(c >> 10))
        return fromUTable.u16(2 * (i1 + Int((c >> 4) & 0x3f))) + Int(c & 0xf)
    }
    package func singleResult(_ c: UInt32) -> UInt32 { result(singleIndex(c)) }

    /// The bytes of a code point in a table of one byte (output1) or of one to two, three or four bytes (output2, 3, 4), with the
    /// fallbacks when `useFallback` (ucnv_MBCSFromUnicodeWithOffsets for these types): the value and its length; nil
    /// for any other table, or for a code point that the table does not map (the machine then tries the extension,
    /// GB 18030 and the callback). The machine and `encodeMapped` both use it.
    @inline(__always)
    package func simpleBytes(_ c: UInt32, useFallback: Bool) -> (value: UInt32, length: Int)? {
        if outputType == MBCS.output1 {
            let result = singleResult(c)
            return result >= (useFallback ? 0x800 : 0xc00) ? (result & 0xff, 1) : nil
        }
        let stage2Entry = stage2(c)
        let value: UInt32, length: Int
        switch outputType {
        case MBCS.output2:
            value = value2(stage2Entry, c)
            length = value <= 0xff ? 1 : 2
        case MBCS.output3:
            value = value3(stage2Entry, c)
            length = value <= 0xff ? 1 : value <= 0xffff ? 2 : 3
        case MBCS.output4:
            value = value4(stage2Entry, c)
            length = value <= 0xff ? 1 : value <= 0xffff ? 2 : value <= 0xffffff ? 3 : 4
        default:
            return nil
        }
        guard stage2Entry & (1 << (16 + (c & 0xf))) != 0 || ((useFallback || MBCS.isPrivateUse(c)) && value != 0) else { return nil }
        return (value, length)
    }

    /// The UTF-16 unit of a final entry of the state table whose action is validDirect16, or valid16 with a unit below
    /// U+FFFE at `offset` (the offset of the character so far) plus the entry's; nil for any other entry.
    @inline(__always)
    package func directUnit(_ entry: UInt32, _ offset: Int) -> UInt16? {
        switch Int((entry >> 20) & 0xf) {
        case MBCS.validDirect16:
            return UInt16(entry & 0xffff)
        case MBCS.valid16:
            let c = unicodeCodeUnits.u16(2 * (offset + Int(entry & 0xffff)))
            return c < 0xfffe ? UInt16(c) : nil
        default:
            return nil
        }
    }

    /// The text of bytes in a table of 1 to 4 bytes when every character is one that `directUnit` gives and is not a
    /// surrogate, written straight as UTF-8 (the fast path of `Converter.decode`, S2, 2026-11-24); nil at the first
    /// other one (the conversion then starts again from the start, with the callback) or at a character cut at the end.
    package func decodeMapped(_ bytes: [UInt8]) -> String? {
        guard outputType == MBCS.output1 || outputType == MBCS.output2 || outputType == MBCS.output3 || outputType == MBCS.output4,
              dbcsOnlyState == 0 else { return nil }
        var failed = false
        let text = String(unsafeUninitializedCapacity: 3 * bytes.count) { buffer -> Int in
            var n = 0, state = 0, offset = 0, inCharacter = false
            for byte in bytes {
                let entry = stateTable[state * 256 + Int(byte)]
                if entry & 0x80000000 == 0 {
                    state = Int(entry >> 24)
                    offset += Int(entry & 0xffffff)
                    inCharacter = true
                    continue
                }
                guard let unit = directUnit(entry, offset), unit & 0xF800 != 0xD800 else {
                    failed = true
                    return 0
                }
                n = encodeUTF8(UInt32(unit), buffer.baseAddress!, n)
                state = Int((entry >> 24) & 0x7f)
                offset = 0
                inCharacter = false
            }
            if inCharacter || state != 0 { failed = true }
            return failed ? 0 : n
        }
        return failed ? nil : text
    }

    /// The bytes of a text in the table, read from its UTF-8, up to the first character that the table does not map by
    /// `simpleBytes` (the fast path of `Converter.encode`, S2, 2026-11-24: no machine, no conversion and no UTF-16), and
    /// the UTF-8 offset of that character (the count of the UTF-8 when there is none): the conversion goes on from there,
    /// with the callback. A table of these outputs keeps no state between characters, so the conversion of the rest
    /// gives what the conversion of the whole text gives there. nil: the table has another output, or the UTF-8 is not
    /// contiguous.
    package func encodeMapped(_ text: String, useFallback: Bool) -> (bytes: [UInt8], end: Int)? {
        guard isStatelessOutput else { return nil }
        return text.utf8.withContiguousStorageIfAvailable { bytes -> (bytes: [UInt8], end: Int) in
            var out: [UInt8] = []
            out.reserveCapacity(bytes.count)
            let end = encodeMapped(bytes, from: 0, useFallback: useFallback, into: &out)
            return (out, end)
        }
    }

    /// The substitution bytes for a character that has none (ucnv_MBCSWriteSub, before the shift bytes): <subchar1> for a
    /// character below U+0100 (in a table with an extension: when the extension asked for it), else <subchar>.
    package func substituteBytes(subChar: [UInt8], subChar1: UInt8, firstUnit: UInt16, useSubChar1: Bool) -> [UInt8] {
        subChar1 != 0 && (ext != nil ? useSubChar1 : firstUnit <= 0xff) ? [subChar1] : subChar
    }

    /// Tables of 1 to 4 bytes with no shift state: what `encodeMapped` works on.
    package var isStatelessOutput: Bool {
        outputType == MBCS.output1 || outputType == MBCS.output2 || outputType == MBCS.output3 || outputType == MBCS.output4
    }

    /// The bytes of the UTF-8 from `start` that map plainly, appended to `out`, up to the first that does not: its index
    /// is the result (`bytes.count` at the end).
    /// Inlined: on a local array its appends need no check that the array is unique (8% of `encode` on mapped text).
    @inline(__always)
    package func encodeMapped(_ bytes: UnsafeBufferPointer<UInt8>, from start: Int, useFallback: Bool, into out: inout [UInt8]) -> Int {
        var i = start
        while i < bytes.count {
            let (c, length) = decodeValidUTF8(bytes, i)
            guard c < 0x10000, let (value, count) = simpleBytes(c, useFallback: useFallback) else { break }
            for k in stride(from: count - 1, through: 0, by: -1) { out.append(UInt8((value >> UInt32(8 * k)) & 0xff)) }
            i += length
        }
        return i
    }
    /// A 16-bit result from Unicode, at its place.
    package func result(_ index: Int) -> UInt32 {
        if let swapped = swappedResults {
            let lf: UInt32 = outputType == MBCS.output1 ? 0xF25 : 0x25, nl: UInt32 = outputType == MBCS.output1 ? 0xF15 : 0x15
            if index == swapped.lf { return nl }
            if index == swapped.nl { return lf }
        }
        return UInt32(fromUBytes.u16(2 * index))
    }

    /// The option swaplfnl (_EBCDICSwapLFNL of ICU4C): an EBCDIC table that reads 0x25 as LF and 0x15 as NL reads and
    /// writes them the other way round. false: the option does not apply to the table, which stays as it is.
    package func swapLFNL() -> Bool {
        let lf = 0x25, nl = 0x15
        func direct(_ c: UInt32) -> UInt32 { 0x80000000 | UInt32(MBCS.validDirect16) << 20 | c }
        guard outputType == MBCS.output1 || outputType == MBCS.output2SISO, stateTable[lf] == direct(0x0A), stateTable[nl] == direct(0x85) else {
            return false
        }
        let places: (Int, Int)
        if outputType == MBCS.output1 {
            guard singleResult(0x0A) == 0xF25, singleResult(0x85) == 0xF15 else { return false }
            places = (singleIndex(0x0A), singleIndex(0x85))
        } else {
            let lfEntry = stage2(0x0A), nlEntry = stage2(0x85)
            guard lfEntry & (1 << (16 + 0xA)) != 0, value2(lfEntry, 0x0A) == 0x25, nlEntry & (1 << (16 + 5)) != 0, value2(nlEntry, 0x85) == 0x15 else {
                return false
            }
            places = (index2(lfEntry, 0x0A), index2(nlEntry, 0x85))
        }
        stateTable[lf] = direct(0x85)
        stateTable[nl] = direct(0x0A)
        swappedResults = places
        return true
    }
    package func value4(_ stage2Entry: UInt32, _ c: UInt32) -> UInt32 { fromUBytes.u32(4 * index2(stage2Entry, c)) }
    package func value3(_ stage2Entry: UInt32, _ c: UInt32) -> UInt32 {
        let at = 3 * index2(stage2Entry, c)
        return UInt32(fromUBytes.u8(at)) << 16 | UInt32(fromUBytes.u8(at + 1)) << 8 | UInt32(fromUBytes.u8(at + 2))
    }
}

// MARK: - The extension table (ucnv_ext.cpp)

package struct ExtensionTable {
    package let cx: RawBytes
    package init(cx: RawBytes) { self.cx = cx }
    package func index(_ i: Int) -> Int { Int(cx.u32(4 * i)) }
    package func array(_ i: Int) -> RawBytes { cx.advanced(by: index(i)) }

    /// ucnv_extFindToU.
    package func findToU(_ section: RawBytes, _ length: Int, _ byte: UInt8) -> UInt32 {
        let start0 = Int(section.u32(0) >> 24), limit0 = Int(section.u32(4 * (length - 1)) >> 24)
        let b = Int(byte)
        if b < start0 || limit0 < b { return 0 }
        if length == limit0 - start0 + 1 { return section.u32(4 * (b - start0)) & 0xffffff }
        let word0 = UInt32(b) << 24, word = word0 | 0xffffff
        var start = 0, limit = length
        while true {
            let i = limit - start
            if i <= 1 { break }
            if i <= 4 {
                if word0 <= section.u32(4 * start) { break }
                start += 1
                if start < limit && word0 <= section.u32(4 * start) { break }
                start += 1
                if start < limit && word0 <= section.u32(4 * start) { break }
                start += 1
                break
            }
            let middle = (start + limit) / 2
            if word < section.u32(4 * middle) { limit = middle } else { start = middle }
        }
        if start < limit {
            let found = section.u32(4 * start)
            if b == Int(found >> 24) { return found & 0xffffff }
        }
        return 0
    }

    /// ucnv_extMatchToU: the length of the match (negative: a partial match), and its value.
    package func matchToU(sisoState: Int, pre: [UInt8], src: ArraySlice<UInt8>, flush given: Bool) -> (Int, UInt32) {
        guard index(2) > 0 else { return (0, 0) }
        let toUTable = array(1)
        var flush = given
        var srcLength = src.count
        if sisoState == 0 {
            if pre.count > 1 { return (0, 0) }
            if pre.count == 1 { srcLength = 0 } else if srcLength > 1 { srcLength = 1 }
            flush = true
        }
        var index = 0, i = 0, j = 0, matchLength = 0
        var matchValue: UInt32 = 0
        func sisoMatches(_ match: Int) -> Bool { sisoState < 0 || (sisoState == 0) == (match == 1) }
        while true {
            let section = toUTable.advanced(by: 4 * index)
            var value = section.u32(0)
            let length = Int(value >> 24)
            value &= 0xffffff
            if value != 0 && sisoMatches(i + j) {
                // Fallbacks to Unicode are always used.
                matchValue = value
                matchLength = i + j
            }
            let b: UInt8
            if i < pre.count {
                b = pre[i]
                i += 1
            } else if j < srcLength {
                b = src[src.startIndex + j]
                j += 1
            } else {
                if flush || i + j > 0x1f { break }
                return (-(i + j), 0)
            }
            let found = findToU(section.advanced(by: 4), length, b)
            if found == 0 { break }
            if found < 0x1f0000 {
                index = Int(found)
            } else {
                if sisoMatches(i + j) {
                    matchValue = found
                    matchLength = i + j
                }
                break
            }
        }
        if matchLength == 0 { return (0, 0) }
        return (matchLength, matchValue & ~(UInt32(1) << 23))
    }

    /// ucnv_extWriteToU.
    package func writeToU(_ value: UInt32, _ offset: Int, _ out: inout UnicodeOutput) {
        if value <= 0x2fffff {
            out.append(codePoint: value - 0x1f0000, offset)
        } else {
            let chars = array(3)
            let start = Int(value & 0x3ffff), length = Int(value >> 18) - 12
            for k in 0..<length { out.append(UInt16(chars.u16(2 * (start + k))), offset) }
        }
    }

    package static func useMapping(_ useFallback: Bool, _ value: UInt32, _ firstCP: UInt32) -> Bool {
        (value & 0xc0000000 != 0 || useFallback || MBCS.isPrivateUse(firstCP)) && value & 0x20000000 == 0
    }

    /// ucnv_extFindFromU.
    package func findFromU(_ section: RawBytes, _ length: Int, _ u: UInt16) -> Int {
        var start = 0, limit = length
        func at(_ k: Int) -> UInt16 { UInt16(section.u16(2 * k)) }
        while true {
            let i = limit - start
            if i <= 1 { break }
            if i <= 4 {
                if u <= at(start) { break }
                start += 1
                if start < limit && u <= at(start) { break }
                start += 1
                if start < limit && u <= at(start) { break }
                start += 1
                break
            }
            let middle = (start + limit) / 2
            if u < at(middle) { limit = middle } else { start = middle }
        }
        return start < limit && u == at(start) ? start : -1
    }

    /// The value of a code point in the stage tables from Unicode (UCNV_EXT_FROM_U): 0 none; below 0x1f0000 the index of
    /// a section of the sequences that start with it; else its own mapping.
    package func fromUValue(_ c: UInt32) -> UInt32 {
        let index = Int(c >> 10)
        if index >= self.index(11) { return 0 }
        let stage12 = array(10), stage3 = array(13), stage3b = array(15)
        let i2 = stage12.u16(2 * index) + Int((c >> 4) & 0x3f)
        return stage3b.u32(4 * stage3.u16(2 * ((stage12.u16(2 * i2) << 2) + Int(c & 0xf))))
    }

    /// True when a sequence of more than one code point may start with `c` (a match can take the characters after it).
    package func startsSequences(_ c: UInt32) -> Bool {
        let value = fromUValue(c)
        return value != 0 && value < 0x1f0000
    }

    /// ucnv_extMatchFromU: >1 the match length (2 for the first code point alone), 1 a request for <subchar1>,
    /// 0 no match, <0 a partial match.
    package func matchFromU(firstCP: UInt32, pre: [UInt16], src: ArraySlice<UInt16>, useFallback: Bool, flush: Bool) -> (Int, UInt32) {
        var value = fromUValue(firstCP), index = 0
        if value == 0 { return (0, 0) }
        var matchValue: UInt32 = 0, matchLength = 0
        if value < 0x1f0000 {
            index = Int(value)
            let tableUChars = array(5), tableValues = array(6)
            var i = 0, j = 0
            while true {
                let sectionUChars = tableUChars.advanced(by: 2 * index), sectionValues = tableValues.advanced(by: 4 * index)
                let length = sectionUChars.u16(0)
                value = sectionValues.u32(0)
                if value != 0 && ExtensionTable.useMapping(useFallback, value, firstCP) {
                    matchValue = value
                    matchLength = 2 + i + j
                }
                let u: UInt16
                if i < pre.count {
                    u = pre[i]
                    i += 1
                } else if j < src.count {
                    u = src[src.startIndex + j]
                    j += 1
                } else {
                    if flush || i + j > 19 { break }
                    return (-(2 + i + j), 0)
                }
                let found = findFromU(sectionUChars.advanced(by: 2), length, u)
                if found < 0 { break }
                value = sectionValues.u32(4 + 4 * found)
                if value >> 24 == 0 {
                    index = Int(value)
                } else {
                    if ExtensionTable.useMapping(useFallback, value, firstCP) {
                        matchValue = value
                        matchLength = 2 + i + j
                    }
                    break
                }
            }
            if matchLength == 0 { return (0, 0) }
        } else {
            guard ExtensionTable.useMapping(useFallback, value, firstCP) else { return (0, 0) }
            matchValue = value
            matchLength = 2
        }
        if matchValue == 0x80000001 { return (1, 0) }
        return (matchLength, matchValue)
    }

    /// The bytes of a fromUnicode value.
    package func fromUBytes(_ value: UInt32) -> [UInt8] {
        let length = Int((value >> 24) & 0x1f), data = value & 0xffffff
        if length <= 3 { return (0..<length).map { UInt8((data >> UInt32(8 * (length - 1 - $0))) & 0xff) } }
        let bytes = array(8)
        return (0..<length).map { UInt8(bytes.u8(Int(data) + $0)) }
    }
}

// MARK: - To Unicode

package struct MBCSToUnicode: ToUnicodeMachine {
    package let table: MBCSTable
    package let gb18030: Bool
    package var pending: [UInt8] = []
    /// ICU4C's toUnicodeStatus (the offset of a character so far) and mode (the state of the state table).
    package var offset = 0, mode = 0
    /// Bytes of a partial match in the extension table, and the length of the first character in them.
    package var preToU: [UInt8] = [], preToUFirstLength = 0
    /// Bytes to read again before the next input.
    package var replay: [UInt8] = []
    package var leavesStaleOffset: Bool { table.countStates == 1 && table.unicodeMask & MBCS.hasSupplementary == 0 }
    /// ucnv_toUCountPending: a partial match of the extension table, else the bytes to read again, else a partial
    /// character.
    package var pendingCount: Int { !preToU.isEmpty ? preToU.count : !replay.isEmpty ? replay.count : pending.count }

    package init(_ table: MBCSTable, gb18030: Bool) {
        (self.table, self.gb18030) = (table, gb18030)
    }

    package mutating func reset() {
        (pending, offset, mode, preToU, preToUFirstLength, replay) = ([], 0, 0, [], 0, [])
    }

    package var sisoState: Int {
        table.outputType == MBCS.output2SISO ? mode : table.outputType == MBCS.outputDBCSOnly ? 1 : -1
    }

    package func hasValidTrailBytes(_ state: Int) -> Bool {
        let row = state * 256
        for b in [0xa1, 0x41] + Array(0...0xff) {
            let entry = table.stateTable[row + b]
            if entry & 0x80000000 != 0 && (entry >> 20) & 0xf != UInt32(MBCS.illegal) { return true }
        }
        for b in 0...0xff {
            let entry = table.stateTable[row + b]
            if entry & 0x80000000 == 0 && hasValidTrailBytes(Int(entry >> 24)) { return true }
        }
        return false
    }

    package func isSingleOrLead(_ state: Int, _ isDBCSOnly: Bool, _ b: UInt8) -> Bool {
        let entry = table.stateTable[state * 256 + Int(b)]
        if entry & 0x80000000 == 0 { return hasValidTrailBytes(Int(entry >> 24)) }
        let action = Int((entry >> 20) & 0xf)
        if action == MBCS.changeOnly && isDBCSOnly { return false }
        return action != MBCS.illegal
    }

    package mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let first = position
        var input = joined(replay, source, from: position)
        var base = replay.count
        replay = []
        var index = 0
        // The state of the state table: the mode of the converter; 0 means the state for DBCS-only.
        var state = mode == 0 ? table.dbcsOnlyState : mode
        func offsetOf(_ at: Int) -> Int { at >= base ? first + at - base : -1 }
        /// The end of this call: the place in the source, and what is left of the bytes to read again.
        func finish(_ at: Int, _ machine: inout MBCSToUnicode, _ position: inout Int) {
            machine.mode = state
            if at >= base {
                position = first + at - base
            } else {
                machine.replay = Array(input[at..<base]) + machine.replay
                position = first
            }
        }
        let ext = table.ext.map { ExtensionTable(cx: $0) }
        // The offsets of ICU4C's code for one state and the BMP: see icuOffsets.
        let unitsBefore = out.units.count
        var extEvents: [(at: Int, units: Int, extra: Int)] = []
        let singleBMP = leavesStaleOffset && base == 0 && preToU.isEmpty
        func patchOffsets(_ failure: (at: Int, illegal: Bool)?, end: Int, _ out: inout UnicodeOutput) {
            guard singleBMP && out.keepsOffsets else { return }
            let offsets = MBCSToUnicode.icuOffsets(extEvents, failure, end: end)
            let written = out.units.count - unitsBefore
            guard offsets.count >= written else { return }
            for k in 0..<written { out.offsets[unitsBefore + k] = Int32(first + offsets[k]) }
        }
        if !preToU.isEmpty, let ext {
            // ucnv_extContinueMatchToU.
            let (match, value) = ext.matchToU(sisoState: sisoState, pre: preToU, src: input[index...], flush: flush)
            if match > 0 {
                if match >= preToU.count {
                    index += match - preToU.count
                    preToU = []
                } else {
                    let rest = Array(preToU[match...])
                    preToU = []
                    input = rest + input
                    base += rest.count
                }
                ext.writeToU(value, -1, &out)
            } else if match < 0 {
                preToU += input[index..<(index + (-match - preToU.count))]
                position = source.count
                return nil
            } else {
                pending = Array(preToU[0..<preToUFirstLength])
                replay = Array(preToU[preToUFirstLength...]) + Array(input[0..<base])
                preToU = []
                position = first
                return .invalidCharacter
            }
        }
        var bytes = pending
        pending = []
        var charStart = bytes.isEmpty ? index : -1
        var error: ConversionError?
        loop: while index < input.count {
            let byte = input[index]
            index += 1
            if bytes.isEmpty { charStart = index - 1 }
            bytes.append(byte)
            var entry = table.stateTable[state * 256 + Int(byte)]
            if entry & 0x80000000 == 0 {
                state = Int(entry >> 24)
                offset += Int(entry & 0xffffff)
                continue
            }
            mode = state
            state = Int((entry >> 24) & 0x7f)
            let action = Int((entry >> 20) & 0xf)
            let at = charStart >= 0 ? offsetOf(charStart) : -1
            var done = false
            // The units of validDirect16 and valid16 (shared with the direct decode of `Converter.decode`); the switch
            // has the rest.
            if let unit = table.directUnit(entry, offset) {
                out.append(unit, at)
                done = true
            } else {
                switch action {
                case MBCS.valid16:
                    offset += Int(entry & 0xffff)
                    let c = table.unicodeCodeUnits.u16(2 * offset)
                    if c < 0xfffe {
                        out.append(UInt16(c), at)
                        done = true
                    } else if c == 0xfffe {
                        let fallback = table.fallback(offset)
                        if fallback != 0xfffe {
                            out.append(UInt16(fallback), at)
                            done = true
                        }
                    } else {
                        error = .illegalCharacter
                    }
                case MBCS.valid16Pair:
                    offset += Int(entry & 0xffff)
                    let c = table.unicodeCodeUnits.u16(2 * offset)
                    if c < 0xd800 {
                        out.append(UInt16(c), at)
                        done = true
                    } else if c <= 0xdfff {
                        // A roundtrip or fallback surrogate pair (fallbacks to Unicode are always used).
                        out.append(UInt16(c & 0xdbff), at)
                        out.append(UInt16(table.unicodeCodeUnits.u16(2 * (offset + 1))), at)
                        done = true
                    } else if c & 0xfffe == 0xe000 {
                        out.append(UInt16(table.unicodeCodeUnits.u16(2 * (offset + 1))), at)
                        done = true
                    } else if c == 0xffff {
                        error = .illegalCharacter
                    }
                case MBCS.validDirect20, MBCS.fallbackDirect20:
                    entry &= 0xfffff
                    out.append(UInt16(0xd800 | (entry >> 10)), at)
                    out.append(UInt16(0xdc00 | (entry & 0x3ff)), at)
                    done = true
                case MBCS.changeOnly:
                    if table.dbcsOnlyState == 0 {
                        done = true
                    } else {
                        state = mode
                        error = .illegalCharacter
                    }
                case MBCS.fallbackDirect16:
                    out.append(UInt16(entry & 0xffff), at)
                    done = true
                case MBCS.unassigned:
                    break
                case MBCS.illegal:
                    error = .illegalCharacter
                default:
                    done = true
                }
            }
            offset = 0
            if done {
                // Keep the storage for the next character (S2: `bytes = []` freed it, and the next byte allocated it).
                bytes.removeAll(keepingCapacity: true)
            } else if let found = error {
                // Ticket 5691 of ICU4C: the illegal sequence stops before a byte that could start a character.
                if bytes.count > 1 {
                    let isDBCSOnly = table.dbcsOnlyState != 0
                    var i = 1
                    while i < bytes.count && !isSingleOrLead(state, isDBCSOnly, bytes[i]) { i += 1 }
                    if i < bytes.count {
                        let backOut = bytes.count - i
                        if backOut <= index {
                            index -= backOut
                        } else {
                            replay = Array(bytes[i..<(i + backOut - index)])
                            index = 0
                        }
                        bytes = Array(bytes[0..<i])
                    }
                }
                // ICU4C's code for a table with one state does not keep the illegal byte: the error has no input.
                pending = table.countStates == 1 ? [] : bytes
                patchOffsets((index - 1, true), end: index, &out)
                finish(index, &self, &position)
                return found
            } else {
                // Unassigned: try an extension mapping (_extToU).
                if let ext {
                    let (match, value) = ext.matchToU(sisoState: sisoState, pre: bytes, src: input[index...], flush: flush)
                    if match > 0 {
                        index += match - bytes.count
                        let unitsAt = out.units.count
                        ext.writeToU(value, at, &out)
                        extEvents.append((charStart, out.units.count - unitsAt, match - bytes.count))
                        bytes = []
                        continue loop
                    } else if match < 0 {
                        extEvents.append((charStart, 0, input.count - index))
                        preToUFirstLength = bytes.count
                        preToU = bytes + input[index..<(index + (-match - bytes.count))]
                        index = input.count
                        bytes = []
                        break loop
                    }
                }
                if bytes.count == 4 && gb18030 {
                    let linear = ((UInt32(bytes[0]) * 10 + UInt32(bytes[1])) * 126 + UInt32(bytes[2])) * 10 + UInt32(bytes[3])
                    if let range = MBCS.gb18030Ranges.first(where: { $0.2 <= linear && linear <= $0.3 }) {
                        out.append(codePoint: range.0 + (linear - range.2), at)
                        bytes = []
                        continue loop
                    }
                }
                pending = bytes
                patchOffsets((index - 1, false), end: index, &out)
                finish(index, &self, &position)
                return .invalidCharacter
            }
        }
        pending = bytes
        patchOffsets(nil, end: index, &out)
        finish(index, &self, &position)
        return nil
    }

    /// The offsets that ICU4C's ucnv_MBCSSingleToBMPWithOffsets writes in one call, relative to its start. It writes
    /// the offsets of directly mapped bytes late, as many as the bytes since `lastSource`; but after an extension
    /// mapping, `lastSource` stays after the first byte, so the bytes that the mapping took count once more. At an
    /// illegal byte it writes the offsets since `lastSource` twice. The extra offsets push the next ones back.
    /// `events`: the extension mappings (the index of the byte, the units written, the further bytes taken);
    /// `failure`: the byte where the call stopped, and whether it is illegal (else: unassigned).
    package static func icuOffsets(_ events: [(at: Int, units: Int, extra: Int)], _ failure: (at: Int, illegal: Bool)?, end: Int) -> [Int] {
        var offsets: [Int] = [], lastSource = 0, sourceIndex = 0
        func write(_ count: Int) {
            for _ in 0..<max(0, count) {
                offsets.append(sourceIndex)
                sourceIndex += 1
            }
        }
        for event in events {
            write(event.at - lastSource)
            lastSource = event.at + 1
            offsets += Array(repeating: sourceIndex, count: event.units)
            sourceIndex += 1 + event.extra
        }
        if let failure {
            write(failure.at - lastSource)
            if failure.illegal {
                write(failure.at + 1 - lastSource)
            }
        } else {
            write(end - lastSource)
        }
        return offsets
    }
}

// MARK: - From Unicode

package struct MBCSFromUnicode: FromUnicodeMachine {
    package let table: MBCSTable
    package let gb18030: Bool
    package let useFallback: Bool
    package var pending: UInt32 = 0
    /// The state of SI/SO: 1 single-byte, 2 double-byte (ICU4C's fromUnicodeStatus, prevLength).
    package var prevLength = 0
    package var preFromU: [UInt16] = [], preFromUFirstCP: Int = -1
    package var replay: [UInt16] = []
    package var useSubChar1 = false
    /// ucnv_fromUCountPending: a partial match of the extension table (its first code point and the units after it),
    /// else the units to read again, else a lead surrogate.
    package var pendingCount: Int {
        preFromUFirstCP >= 0 ? (preFromUFirstCP > 0xFFFF ? 2 : 1) + preFromU.count : !replay.isEmpty ? replay.count : pending > 0 ? 1 : 0
    }

    package init(_ table: MBCSTable, gb18030: Bool, useFallback: Bool) {
        (self.table, self.gb18030, self.useFallback) = (table, gb18030, useFallback)
        reset()
    }

    package mutating func reset() {
        (pending, preFromU, preFromUFirstCP, replay, useSubChar1) = (0, [], -1, [], false)
        prevLength = table.outputType == MBCS.output2SISO ? 1 : 0
    }

    /// ucnv_extWriteFromU, with the shift bytes of SI/SO.
    package mutating func writeExtension(_ ext: ExtensionTable, _ value: UInt32, _ offset: Int, _ out: inout BytesOutput) {
        var result = ext.fromUBytes(value)
        if prevLength != 0 {
            if prevLength > 1 && result.count == 1 {
                result.insert(MBCS.si, at: 0)
                prevLength = 1
            } else if prevLength == 1 && result.count > 1 {
                result.insert(MBCS.so, at: 0)
                prevLength = 2
            }
        }
        for byte in result { out.append(byte, offset) }
    }

    package var leavesStaleOffset: Bool { table.outputType == MBCS.output1 && table.unicodeMask & (MBCS.hasSupplementary | MBCS.hasSurrogates) == 0 }

    package mutating func writeSubstitute(subChar: [UInt8], subChar1: UInt8, invalid: [UInt16], offset: Int, out: inout BytesOutput) -> Bool {
        var bytes = table.substituteBytes(subChar: subChar, subChar1: subChar1, firstUnit: invalid[0], useSubChar1: useSubChar1)
        useSubChar1 = false
        if table.outputType == MBCS.output2SISO {
            if bytes.count == 1 {
                if prevLength == 2 {
                    prevLength = 1
                    bytes.insert(MBCS.si, at: 0)
                }
            } else if bytes.count == 2 {
                if prevLength <= 1 {
                    prevLength = 2
                    bytes.insert(MBCS.so, at: 0)
                }
            } else {
                return true
            }
        }
        for byte in bytes { out.append(byte, offset) }
        return true
    }

    package mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        let first = position
        // Nothing kept from the last call: the source itself from `position` on, so that the call after each callback
        // does not copy the rest of the text (S2, 2026-11-24: a text with many unmapped characters, as Chinese in Big5,
        // was copied once for each of them). `base` is then `position`, and an offset is the index itself.
        let inPlace = replay.isEmpty && preFromUFirstCP < 0
        var input = inPlace ? source : joined(replay, source, from: position)
        var base = inPlace ? position : replay.count
        replay = []
        var index = inPlace ? position : 0
        func offsetOf(_ at: Int) -> Int { at >= base ? first + at - base : -1 }
        func finish(_ at: Int, _ machine: inout MBCSFromUnicode, _ position: inout Int) {
            if at >= base {
                position = first + at - base
            } else {
                machine.replay = Array(input[at..<base]) + machine.replay
                position = first
            }
        }
        let ext = table.ext.map { ExtensionTable(cx: $0) }
        if preFromUFirstCP >= 0, let ext {
            // ucnv_extContinueMatchFromU.
            let (match, value) = ext.matchFromU(firstCP: UInt32(preFromUFirstCP), pre: preFromU, src: input[index...], useFallback: useFallback, flush: flush)
            if match >= 2 {
                let matched = match - 2
                if matched >= preFromU.count {
                    index += matched - preFromU.count
                } else {
                    let rest = Array(preFromU[matched...])
                    input = rest + input
                    base += rest.count
                }
                preFromU = []
                preFromUFirstCP = -1
                writeExtension(ext, value, -1, &out)
            } else if match < 0 {
                preFromU += input[index..<(index + (-match - 2 - preFromU.count))]
                position = source.count
                return nil
            } else {
                if match == 1 { useSubChar1 = true }
                pending = UInt32(preFromUFirstCP)
                preFromUFirstCP = -1
                replay = preFromU + Array(input[0..<base])
                preFromU = []
                position = first
                return .invalidCharacter
            }
        }
        let outputType = table.outputType
        var c = pending
        pending = 0
        var sourceIndex = c == 0 ? index : -1
        var prevSourceIndex = -1
        var error: ConversionError?
        var resumed = c != 0
        loop: while resumed || index < input.count {
            var cp: UInt32
            if resumed {
                cp = c
                resumed = false
            } else {
                cp = UInt32(input[index])
                sourceIndex = index
                index += 1
            }
            let at = sourceIndex >= 0 ? offsetOf(sourceIndex) : -1
            var unassignedNow = false
            var value: UInt32 = 0, length = 0
            // A surrogate pair is one code point; a surrogate alone is not valid.
            if cp & 0xfffff800 == 0xd800 && (outputType == MBCS.output1 || table.unicodeMask & MBCS.hasSurrogates == 0) {
                if cp & 0x400 == 0 {
                    guard index < input.count else {
                        pending = cp
                        break loop
                    }
                    let trail = UInt32(input[index])
                    guard trail & 0xfc00 == 0xdc00 else {
                        pending = cp
                        error = .illegalCharacter
                        break loop
                    }
                    index += 1
                    cp = (cp << 10) + trail - ((0xd800 << 10) + 0xdc00 - 0x10000)
                    if table.unicodeMask & MBCS.hasSupplementary == 0 {
                        unassignedNow = true
                    }
                } else {
                    pending = cp
                    error = .illegalCharacter
                    break loop
                }
            }
            if !unassignedNow {
                if outputType == MBCS.output1 || outputType == MBCS.output2 || outputType == MBCS.output3 || outputType == MBCS.output4 {
                    if let (mapped, count) = table.simpleBytes(cp, useFallback: useFallback) {
                        (value, length) = (mapped, count)
                    } else {
                        unassignedNow = true
                    }
                } else {
                    var stage2Entry = table.stage2(cp)
                    switch outputType {
                    case MBCS.output2SISO:
                        let saved = prevLength
                        value = table.value2(stage2Entry, cp)
                        if value <= 0xff {
                            if value == 0 && stage2Entry & (1 << (16 + (cp & 0xf))) == 0 {
                                length = 0
                            } else if prevLength <= 1 {
                                length = 1
                            } else {
                                value |= UInt32(MBCS.si) << 8
                                length = 2
                                prevLength = 1
                            }
                        } else if prevLength == 2 {
                            length = 2
                        } else {
                            value |= UInt32(MBCS.so) << 16
                            length = 3
                            prevLength = 2
                        }
                        if !(stage2Entry & (1 << (16 + (cp & 0xf))) != 0 || ((useFallback || MBCS.isPrivateUse(cp)) && value != 0)) {
                            prevLength = saved
                        }
                    case MBCS.outputDBCSOnly:
                        value = table.value2(stage2Entry, cp)
                        if value <= 0xff {
                            value = 0
                            stage2Entry = 0
                            length = 0
                        } else {
                            length = 2
                        }
                    case MBCS.output3EUC:
                        value = table.value2(stage2Entry, cp)
                        if value <= 0xff {
                            length = 1
                        } else if value & 0x8000 == 0 {
                            value |= 0x8e8000
                            length = 3
                        } else if value & 0x80 == 0 {
                            value |= 0x8f0080
                            length = 3
                        } else {
                            length = 2
                        }
                    case MBCS.output4EUC:
                        value = table.value3(stage2Entry, cp)
                        if value <= 0xff {
                            length = 1
                        } else if value <= 0xffff {
                            length = 2
                        } else if value & 0x800000 == 0 {
                            value |= 0x8e800000
                            length = 4
                        } else if value & 0x8000 == 0 {
                            value |= 0x8f008000
                            length = 4
                        } else {
                            length = 3
                        }
                    default:
                        value = 0
                        stage2Entry = 0
                        length = 0
                    }
                    if !(stage2Entry & (1 << (16 + (cp & 0xf))) != 0 || ((useFallback || MBCS.isPrivateUse(cp)) && value != 0)) {
                        unassignedNow = true
                    }
                }
            }
            if unassignedNow {
                // Try an extension mapping (_extFromU).
                useSubChar1 = false
                if let ext {
                    let (match, extValue) = ext.matchFromU(firstCP: cp, pre: [], src: input[index...], useFallback: useFallback, flush: flush)
                    if match >= 2 && !((extValue >> 24) & 0x1f == 1 && outputType == MBCS.outputDBCSOnly) {
                        index += match - 2
                        writeExtension(ext, extValue, at, &out)
                        prevSourceIndex = sourceIndex
                        continue loop
                    } else if match < 0 {
                        preFromUFirstCP = Int(cp)
                        preFromU = Array(input[index..<(index + (-match - 2))])
                        index = input.count
                        break loop
                    } else if match == 1 {
                        useSubChar1 = true
                    }
                }
                if gb18030, let range = MBCS.gb18030Ranges.first(where: { $0.0 <= cp && cp <= $0.1 }) {
                    var linear = range.2 - MBCS.linearBase + (cp - range.0)
                    var four = [UInt8](repeating: 0, count: 4)
                    four[3] = UInt8(0x30 + linear % 10); linear /= 10
                    four[2] = UInt8(0x81 + linear % 126); linear /= 126
                    four[1] = UInt8(0x30 + linear % 10); linear /= 10
                    four[0] = UInt8(0x81 + linear)
                    for byte in four { out.append(byte, at) }
                    prevSourceIndex = sourceIndex
                    continue loop
                }
                pending = cp
                error = .invalidCharacter
                break loop
            }
            for k in stride(from: length - 1, through: 0, by: -1) { out.append(UInt8((value >> UInt32(8 * k)) & 0xff), at) }
            prevSourceIndex = sourceIndex
        }
        // EBCDIC_STATEFUL that ends in double-byte mode: SI at the end.
        if error == nil && outputType == MBCS.output2SISO && prevLength == 2 && flush && index >= input.count && pending == 0 {
            out.append(MBCS.si, prevSourceIndex >= 0 ? offsetOf(prevSourceIndex) : -1)
            prevLength = 1
        }
        finish(index, &self, &position)
        return error
    }
}

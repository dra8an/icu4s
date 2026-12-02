// LMBCS, the Lotus Multi-Byte Character Set, with the optimization groups 1 to 19 ("LMBCS-1" ...). ICU4C:
// common/ucnv_lmb.cpp. A character is ASCII, or a group byte and the bytes of one of 12 national character sets
// (the tables of other converters, which an app with LMBCS gets with it), or 0x14 and UTF-16. ICU4C's
// conversion from Unicode never fails: what no group has goes to the Unicode group.

import Converters
import TableConverters
enum LMBCS {
    static let groupCTRL = 0x0F, groupUnicode = 0x14, groupExcept = 0, doubleOptGroupStart = 0x10, groupLast = 0x13
    static let ambiguousSBCS = 0x80, ambiguousMBCS = 0x81, ambiguousAll = 0x82
    static let groupL1 = 0x01, groupTH = 0x0B

    /// OptGroupByteToCPName, with ICU4C's canonical names.
    static let tableNames: [Int: String] = [0x00: "lmb-excp", 0x01: "ibm-850_P100-1995", 0x02: "ibm-851_P100-1995", 0x03: "ibm-9447_P100-2002",
                                            0x04: "ibm-9448_X100-2005", 0x05: "ibm-5347_P100-1998", 0x06: "ibm-852_P100-1995", 0x08: "ibm-5350_P100-1998",
                                            0x0B: "windows-874-2000", 0x10: "ibm-943_P15A-2003", 0x11: "windows-949-2000", 0x12: "windows-950-2000",
                                            0x13: "windows-936-2000"]
    /// The optimization groups of ICU4C's LMBCS converters.
    static let optGroups: Set<Int> = [1, 2, 3, 4, 5, 6, 8, 11, 16, 17, 18, 19]

    /// UniLMBCSGrpMap: ranges of code units and the group (or kind of ambiguity) of each.
    static let ranges: [(UInt16, UInt16, Int)] = [
        (0x0001, 0x001F, groupCTRL), (0x0080, 0x009F, groupCTRL), (0x00A0, 0x00A6, ambiguousSBCS), (0x00A7, 0x00A8, ambiguousAll),
        (0x00A9, 0x00AF, ambiguousSBCS), (0x00B0, 0x00B1, ambiguousAll), (0x00B2, 0x00B3, ambiguousSBCS), (0x00B4, 0x00B4, ambiguousAll),
        (0x00B5, 0x00B5, ambiguousSBCS), (0x00B6, 0x00B6, ambiguousAll), (0x00B7, 0x00D6, ambiguousSBCS), (0x00D7, 0x00D7, ambiguousAll),
        (0x00D8, 0x00F6, ambiguousSBCS), (0x00F7, 0x00F7, ambiguousAll), (0x00F8, 0x01CD, ambiguousSBCS), (0x01CE, 0x01CE, 0x12),
        (0x01CF, 0x02B9, ambiguousSBCS), (0x02BA, 0x02BA, 0x13), (0x02BC, 0x02C8, ambiguousSBCS), (0x02C9, 0x02D0, ambiguousMBCS),
        (0x02D8, 0x02DD, ambiguousSBCS), (0x0384, 0x0390, ambiguousSBCS), (0x0391, 0x03A9, ambiguousAll), (0x03AA, 0x03B0, ambiguousSBCS),
        (0x03B1, 0x03C9, ambiguousAll), (0x03CA, 0x03CE, ambiguousSBCS), (0x0400, 0x0400, 0x05), (0x0401, 0x0401, ambiguousAll),
        (0x0402, 0x040F, 0x05), (0x0410, 0x0431, ambiguousAll), (0x0432, 0x044E, 0x05), (0x044F, 0x044F, ambiguousAll),
        (0x0450, 0x0491, 0x05), (0x05B0, 0x05F2, 0x03), (0x060C, 0x06AF, 0x04), (0x0E01, 0x0E5B, 0x0B),
        (0x200C, 0x200F, ambiguousSBCS), (0x2010, 0x2010, ambiguousMBCS), (0x2013, 0x2014, ambiguousSBCS), (0x2015, 0x2015, ambiguousMBCS),
        (0x2016, 0x2016, ambiguousMBCS), (0x2017, 0x2017, ambiguousSBCS), (0x2018, 0x2019, ambiguousAll), (0x201A, 0x201B, ambiguousSBCS),
        (0x201C, 0x201D, ambiguousAll), (0x201E, 0x201F, ambiguousSBCS), (0x2020, 0x2021, ambiguousAll), (0x2022, 0x2024, ambiguousSBCS),
        (0x2025, 0x2025, ambiguousMBCS), (0x2026, 0x2026, ambiguousAll), (0x2027, 0x2027, 0x12), (0x2030, 0x2030, ambiguousAll),
        (0x2031, 0x2031, ambiguousSBCS), (0x2032, 0x2033, ambiguousMBCS), (0x2035, 0x2035, ambiguousMBCS), (0x2039, 0x203A, ambiguousSBCS),
        (0x203B, 0x203B, ambiguousMBCS), (0x203C, 0x203C, groupExcept), (0x2074, 0x2074, 0x11), (0x207F, 0x207F, groupExcept),
        (0x2081, 0x2084, 0x11), (0x20A4, 0x20AC, ambiguousSBCS), (0x2103, 0x2109, ambiguousMBCS), (0x2111, 0x2120, ambiguousSBCS),
        (0x2121, 0x2121, ambiguousMBCS), (0x2122, 0x2126, ambiguousSBCS), (0x212B, 0x212B, ambiguousMBCS), (0x2135, 0x2135, ambiguousSBCS),
        (0x2153, 0x2154, 0x11), (0x215B, 0x215E, groupExcept), (0x2160, 0x2179, ambiguousMBCS), (0x2190, 0x2193, ambiguousAll),
        (0x2194, 0x2195, groupExcept), (0x2196, 0x2199, ambiguousMBCS), (0x21A8, 0x21A8, groupExcept), (0x21B8, 0x21B9, 0x13),
        (0x21D0, 0x21D1, groupExcept), (0x21D2, 0x21D2, ambiguousMBCS), (0x21D3, 0x21D3, groupExcept), (0x21D4, 0x21D4, ambiguousMBCS),
        (0x21D5, 0x21D5, groupExcept), (0x21E7, 0x21E7, 0x13), (0x2200, 0x2200, ambiguousMBCS), (0x2201, 0x2201, groupExcept),
        (0x2202, 0x2202, ambiguousMBCS), (0x2203, 0x2203, ambiguousMBCS), (0x2204, 0x2206, groupExcept), (0x2207, 0x2208, ambiguousMBCS),
        (0x2209, 0x220A, groupExcept), (0x220B, 0x220B, ambiguousMBCS), (0x220F, 0x2215, ambiguousMBCS), (0x2219, 0x2219, groupExcept),
        (0x221A, 0x221A, ambiguousMBCS), (0x221B, 0x221C, groupExcept), (0x221D, 0x221E, ambiguousMBCS), (0x221F, 0x221F, groupExcept),
        (0x2220, 0x2220, ambiguousMBCS), (0x2223, 0x222A, ambiguousMBCS), (0x222B, 0x223D, ambiguousMBCS), (0x2245, 0x2248, groupExcept),
        (0x224C, 0x224C, 0x12), (0x2252, 0x2252, ambiguousMBCS), (0x2260, 0x2261, ambiguousMBCS), (0x2262, 0x2265, groupExcept),
        (0x2266, 0x226F, ambiguousMBCS), (0x2282, 0x2283, ambiguousMBCS), (0x2284, 0x2285, groupExcept), (0x2286, 0x2287, ambiguousMBCS),
        (0x2288, 0x2297, groupExcept), (0x2299, 0x22BF, ambiguousMBCS), (0x22C0, 0x22C0, groupExcept), (0x2310, 0x2310, groupExcept),
        (0x2312, 0x2312, ambiguousMBCS), (0x2318, 0x2321, groupExcept), (0x2318, 0x2321, 0x13), (0x2460, 0x24E9, ambiguousMBCS),
        (0x2500, 0x2500, ambiguousSBCS), (0x2501, 0x2501, ambiguousMBCS), (0x2502, 0x2502, ambiguousAll), (0x2503, 0x2503, ambiguousMBCS),
        (0x2504, 0x2505, 0x12), (0x2506, 0x2665, ambiguousAll), (0x2666, 0x2666, groupExcept), (0x2667, 0x2669, ambiguousSBCS),
        (0x266A, 0x266A, ambiguousAll), (0x266B, 0x266C, ambiguousSBCS), (0x266D, 0x266D, ambiguousMBCS), (0x266E, 0x266E, ambiguousSBCS),
        (0x266F, 0x266F, 0x10), (0x2670, 0x2E7F, ambiguousSBCS), (0x2E80, 0xF861, ambiguousMBCS), (0xF862, 0xF8FF, groupExcept),
        (0xF900, 0xFA2D, ambiguousMBCS), (0xFB00, 0xFEFF, ambiguousSBCS), (0xFF01, 0xFFEE, ambiguousMBCS), (0xFFFF, 0xFFFF, groupUnicode),
    ]

    /// FindLMBCSUniRange.
    static func group(of unit: UInt16) -> Int {
        var i = 0
        while unit > ranges[i].1 { i += 1 }
        return unit >= ranges[i].0 ? ranges[i].2 : groupUnicode
    }

    /// LocaleLMBCSGrpMap and FindLMBCSLocale: the group of a locale; 0 for none, the first group for others.
    static func group(ofLocale locale: String) -> Int {
        let id = Array(locale.utf8)
        guard let first = id.first else { return 0 }
        let table: [(String, Int)] = [("ar", 0x04), ("be", 0x05), ("bg", 0x06), ("cs", 0x06), ("el", 0x02), ("he", 0x03), ("hu", 0x06), ("iw", 0x03),
                                      ("ja", 0x10), ("ko", 0x11), ("mk", 0x05), ("pl", 0x06), ("ro", 0x06), ("ru", 0x05), ("sh", 0x06), ("sk", 0x06),
                                      ("sl", 0x06), ("sq", 0x06), ("sr", 0x05), ("th", 0x0B), ("tr", 0x08), ("uk", 0x05), ("zhTW", 0x12), ("zh", 0x13)]
        for (prefix, group) in table {
            let p = Array(prefix.utf8)
            if p[0] == first {
                if id.starts(with: p) { return group }
            } else if p[0] > first {
                break
            }
        }
        return groupL1
    }

    /// ULMBCS_AMBIGUOUS_MATCH.
    static func ambiguousMatch(_ ambiguous: Int, _ group: Int) -> Bool {
        (ambiguous == ambiguousSBCS && group < doubleOptGroupStart) || (ambiguous == ambiguousMBCS && group >= doubleOptGroupStart) || ambiguous == ambiguousAll
    }
}

struct LMBCSSetup: Sendable {
    let optGroup: Int, localeGroup: Int
    let tables: [Int: MBCSTable]
}

struct LMBCSToUnicode: ToUnicodeMachine {
    let setup: LMBCSSetup
    var pending: [UInt8] = []

    init(_ setup: LMBCSSetup) { self.setup = setup }

    mutating func reset() { pending = [] }

    /// _LMBCSGetNextUCharWorker: one character from `at`; the error U_TRUNCATED for one that the input cuts off
    /// (then `at` is at the end), U_INVALID for a group byte with no character set.
    func nextUnit(_ source: [UInt8], _ at: inout Int) -> (UInt32, ConversionError?) {
        let byte = Int(source[at])
        at += 1
        var truncated = false
        defer { if truncated { at = source.count } }
        if (byte > 0x1F && byte < 0x80) || byte == 0 || byte == 0x09 || byte == 0x0D || byte == 0x0A || byte == 0x19 {
            return (UInt32(byte), nil)
        }
        func enough(_ count: Int) -> Bool {
            if at + count > source.count {
                truncated = true
                at = source.count
                return false
            }
            return true
        }
        if byte == LMBCS.groupCTRL {
            guard enough(1) else { return (0xffff, .truncatedCharacter) }
            let c = Int(source[at])
            at += 1
            return (UInt32(truncatingIfNeeded: c < 0x80 ? c - 0x20 : c) & 0xffff, nil)
        }
        if byte == LMBCS.groupUnicode {
            guard enough(2) else { return (0xffff, .truncatedCharacter) }
            var high = UInt32(source[at]), low = UInt32(source[at + 1])
            at += 2
            if high == 0xF6 { (high, low) = (low, 0) }
            return ((high << 8) | low, nil)
        }
        if byte <= 0x20 {
            guard byte <= LMBCS.groupLast, let table = setup.tables[byte] else { return (0, .invalidCharacter) }
            if byte >= LMBCS.doubleOptGroupStart {
                guard enough(2) else { return (0xffff, .truncatedCharacter) }
                if Int(source[at]) == byte {
                    let unit = table.simpleGetNextUChar(source[at + 1], count: 1)
                    at += 2
                    return (unit & 0xffff, nil)
                }
                let unit = table.simpleGetNextUChar(source[at], source[at + 1], count: 2)
                at += 2
                return (unit & 0xffff, nil)
            }
            guard enough(1) else { return (0xffff, .truncatedCharacter) }
            let next = source[at]
            at += 1
            if next >= 0x80 { return (table.states[Int(next)] & 0xffff, nil) }
            return (setup.tables[LMBCS.groupExcept]!.simpleGetNextUChar(UInt8(byte), next, count: 2) & 0xffff, nil)
        }
        // A byte of 0x80 and more: the optimization group.
        let table = setup.tables[setup.optGroup]!
        if setup.optGroup >= LMBCS.doubleOptGroupStart {
            if table.states[byte] & 0x80000000 != 0 {
                return (table.simpleGetNextUChar(UInt8(byte), count: 1) & 0xffff, nil)
            }
            guard enough(1) else { return (0xffff, .truncatedCharacter) }
            let unit = table.simpleGetNextUChar(UInt8(byte), source[at], count: 2)
            at += 1
            return (unit & 0xffff, nil)
        }
        return (table.states[byte] & 0xffff, nil)
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        while position < source.count {
            let start = position
            var unit: UInt32, error: ConversionError?, errorBytes: [UInt8]
            if !pending.isEmpty {
                // The bytes of a character that an earlier call cut off, with up to 3 bytes in all from this one.
                let old = pending
                let temp = old + source[position..<min(source.count, position + 3 - old.count)]
                var at = 0
                (unit, error) = nextUnit(temp, &at)
                position = start + at - old.count
                if error == .truncatedCharacter {
                    pending = temp
                    position = source.count
                    return nil
                }
                pending = []
                // ICU4C's input of an error here is all the bytes that it put together.
                errorBytes = temp
            } else {
                (unit, error) = nextUnit(source, &position)
                if error == .truncatedCharacter {
                    pending = Array(source[start..<position])
                    return nil
                }
                errorBytes = Array(source[start..<position])
            }
            if error == nil {
                if unit < 0xfffe {
                    out.append(UInt16(unit), start)
                    continue
                }
                error = unit == 0xfffe ? .invalidCharacter : .illegalCharacter
            }
            pending = errorBytes
            return error
        }
        return nil
    }
}

struct LMBCSFromUnicode: FromUnicodeMachine {
    let setup: LMBCSSetup
    var pending: UInt32 = 0

    init(_ setup: LMBCSSetup) { self.setup = setup }

    mutating func reset() { pending = 0 }

    /// LMBCSConversionWorker: the bytes of a unit in a group, or none.
    func worker(_ group: Int, _ unit: UInt16, _ last: inout Int, _ tried: inout Set<Int>) -> [UInt8] {
        let table = setup.tables[group]!
        let (count, value) = table.fromUChar32(UInt32(unit), useFallback: false)
        guard count > 0 else {
            tried.insert(group)
            return []
        }
        let firstByte = (value >> UInt32((count - 1) * 8)) & 0xff
        last = group
        var bytes: [UInt8] = []
        if group != LMBCS.groupExcept && setup.optGroup != group {
            bytes.append(UInt8(group))
            if count == 1 && group >= LMBCS.doubleOptGroupStart { bytes.append(UInt8(group)) }
        }
        if count == 1 && firstByte < 0x20 { return [] }
        for k in stride(from: count - 1, through: 0, by: -1) { bytes.append(UInt8((value >> UInt32(8 * k)) & 0xff)) }
        return bytes
    }

    /// LMBCSConvertUni.
    static func unicodeGroup(_ unit: UInt16) -> [UInt8] {
        let low = UInt8(unit & 0xff), high = UInt8(unit >> 8)
        return low == 0 ? [0x14, 0xF6, high] : [0x14, high, low]
    }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        // The last group that worked: in ICU4C, for one call.
        var last = 0
        while position < source.count {
            let unit = source[position]
            var locale = setup.localeGroup
            if (0x80...0xff).contains(unit) && ![0xB1, 0xD7, 0xF7, 0xB0, 0xB4, 0xB6, 0xA7, 0xA8].contains(unit) { locale = LMBCS.groupL1 }
            var bytes: [UInt8] = []
            if (unit > 0x1F && unit < 0x80) || unit == 0 || unit == 0x09 || unit == 0x0D || unit == 0x0A || unit == 0x19 {
                bytes = [UInt8(unit)]
            } else {
                let group = LMBCS.group(of: unit)
                var tried = Set<Int>()
                if group == LMBCS.groupUnicode {
                    bytes = LMBCSFromUnicode.unicodeGroup(unit)
                } else if group == LMBCS.groupCTRL {
                    if unit <= 0x1F {
                        bytes = [0x0F, UInt8(unit + 0x20)]
                    } else if unit >= 0x80 && unit <= 0xA0 {
                        bytes = [0x0F, UInt8(unit)]
                    }
                } else if group < LMBCS.groupUnicode {
                    bytes = worker(group, unit, &last, &tried)
                }
                if bytes.isEmpty {
                    tried = []
                    if setup.optGroup != 1 && LMBCS.ambiguousMatch(group, setup.optGroup) {
                        if locale < LMBCS.doubleOptGroupStart {
                            bytes = worker(LMBCS.groupL1, unit, &last, &tried)
                            if bytes.isEmpty { bytes = worker(LMBCS.groupExcept, unit, &last, &tried) }
                            if bytes.isEmpty { bytes = worker(locale, unit, &last, &tried) }
                        } else {
                            bytes = worker(locale, unit, &last, &tried)
                        }
                    }
                    if bytes.isEmpty && locale != 0 && LMBCS.ambiguousMatch(group, locale) {
                        bytes = worker(locale, unit, &last, &tried)
                    }
                    if bytes.isEmpty && last != 0 && LMBCS.ambiguousMatch(group, last) {
                        bytes = worker(last, unit, &last, &tried)
                    }
                    if bytes.isEmpty {
                        var start = group == LMBCS.ambiguousMBCS ? LMBCS.doubleOptGroupStart : LMBCS.groupL1
                        var end = group == LMBCS.ambiguousMBCS ? LMBCS.groupLast : LMBCS.groupTH
                        if group == LMBCS.ambiguousAll {
                            (start, end) = (LMBCS.groupL1, LMBCS.groupLast)
                        }
                        var ix = start
                        while ix <= end && bytes.isEmpty {
                            if setup.tables[ix] != nil && !tried.contains(ix) { bytes = worker(ix, unit, &last, &tried) }
                            ix += 1
                        }
                        if bytes.isEmpty && start == LMBCS.groupL1 { bytes = worker(LMBCS.groupExcept, unit, &last, &tried) }
                    }
                    if bytes.isEmpty { bytes = LMBCSFromUnicode.unicodeGroup(unit) }
                }
            }
            for byte in bytes { out.append(byte, position) }
            position += 1
        }
        return nil
    }
}

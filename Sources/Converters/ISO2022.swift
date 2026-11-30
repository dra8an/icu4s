// ISO-2022-JP (versions 0 to 4), ISO-2022-KR (0, and 1 in IBM's way) and ISO-2022-CN (0 to 2). ICU4C:
// common/ucnv2022.cpp, without its generic ISO-2022, which ICU4C builds without too. The double-byte character sets
// come from the tables of other converters (`ISO2022Setup`), which an app with ISO-2022 gets with it.

/// The tables of an ISO-2022 converter by ICU4C's numbers of its character sets, in an array (S2, 2026-11-24: a
/// dictionary was hashed for each character); nil for a number that has none, as the dictionary gave. Made once, then
/// only read: a final class with only constants (the project's rule; it was a struct of an array).
final class CharsetTables: Sendable {
    private let list: [MBCSTable?]

    init(_ tables: [Int: MBCSTable]) {
        var list = [MBCSTable?](repeating: nil, count: (tables.keys.max() ?? -1) + 1)
        for (number, table) in tables { list[number] = table }
        self.list = list
    }

    subscript(_ number: Int) -> MBCSTable? { number >= 0 && number < list.count ? list[number] : nil }

    /// The numbers that have a table, with it, in rising order.
    var pairs: [(number: Int, table: MBCSTable)] { list.indices.compactMap { i in list[i].map { (i, $0) } } }
}

/// The character sets to try for one character, in their order: up to 10 numbers below 64 in one word, so that no
/// array is made for each character (S2, 2026-11-24: the arrays were most of the time of ISO-2022-JP from Unicode).
struct CharsetChoices {
    private var bits: UInt64 = 0
    private(set) var count = 0

    init(_ values: Int...) { for value in values { append(value) } }

    mutating func append(_ value: Int) {
        precondition(count < 10 && value >= 0 && value < 64)
        bits |= UInt64(value) << UInt64(6 * count)
        count += 1
    }

    subscript(_ index: Int) -> Int { Int((bits >> UInt64(6 * index)) & 0x3F) }
}

/// ICU4C's numbers of the character sets (StateEnum).
enum CS {
    static let ascii = 0, iso88591 = 1, iso88597 = 2, jisx201 = 3, jisx208 = 4, jisx212 = 5, gb2312 = 6, ksc5601 = 7, hwkana7bit = 8
    static let gb2312_1 = 1, isoIR165 = 2, cns11643 = 3, cns11643_0 = 0x20, cns11643_1 = 0x21, cns11643_2 = 0x22
    static let ss2 = 0x10, ss3 = 0x11, invalid = -1
    static func mask(_ cs: Int) -> Int { 1 << cs }
    static let jpMasks: [Int] = {
        let v0 = mask(ascii) | mask(jisx201) | mask(jisx208) | mask(hwkana7bit), v1 = v0 | mask(jisx212)
        let v2 = v1 | mask(gb2312) | mask(ksc5601) | mask(iso88591) | mask(iso88597)
        return [v0, v1, v2, v2, v2]
    }()
    static let jpPreference = [ascii, jisx201, iso88591, jisx208, iso88597, jisx212, gb2312, ksc5601, hwkana7bit]
    static let jpEscapes: [[UInt8]] = [[0x1B, 0x28, 0x42], [0x1B, 0x2E, 0x41], [0x1B, 0x2E, 0x46], [0x1B, 0x28, 0x4A], [0x1B, 0x24, 0x42],
                                       [0x1B, 0x24, 0x28, 0x44], [0x1B, 0x24, 0x41], [0x1B, 0x24, 0x28, 0x43], [0x1B, 0x28, 0x49]]
    static let cnEscapes: [[UInt8]] = [[0x0F], [0x1B, 0x24, 0x29, 0x41], [0x1B, 0x24, 0x29, 0x45], [0x1B, 0x24, 0x29, 0x47], [0x1B, 0x24, 0x2A, 0x48],
                                       [0x1B, 0x24, 0x2B, 0x49], [0x1B, 0x24, 0x2B, 0x4A], [0x1B, 0x24, 0x2B, 0x4B], [0x1B, 0x24, 0x2B, 0x4C], [0x1B, 0x24, 0x2B, 0x4D]]
    static func isJPDBCS(_ cs: Int) -> Bool { (jisx208...ksc5601).contains(cs) }
    /// IS_2022_CONTROL: SO, SI and ESC.
    static func isControl(_ c: UInt32) -> Bool { c == 0x0E || c == 0x0F || c == 0x1B }
}

/// What an ISO-2022 converter is: its kind, its version, and the tables of its character sets by ICU4C's numbers.
/// What an ISO-2022 converter reads and never changes: a final class, so that each machine holds one reference (S2,
/// 2026-11-24: a struct with a string and the tables, copied into every machine).
final class ISO2022Setup: Sendable {
    enum Kind: Sendable { case jp, kr, cn }
    let kind: Kind, version: Int, name: String
    let tables: CharsetTables
    /// ISO-2022-KR: the converter of its bytes (ibm-949, or for version 1 icu-internal-25546).
    let korean: MBCSTable?

    init(kind: Kind, version: Int, name: String, tables: CharsetTables, korean: MBCSTable?) {
        (self.kind, self.version, self.name, self.tables, self.korean) = (kind, version, name, tables, korean)
    }

    /// The canonical names of the tables that an ISO-2022 converter reads (also for the tool, which cuts them).
    static func tableNames(_ kind: Kind, _ version: Int) -> [Int: String] {
        switch kind {
        case .jp:
            var names = [CS.jisx208: "ibm-943_P15A-2003"]
            let mask = CS.jpMasks[version]
            if mask & CS.mask(CS.iso88597) != 0 { names[CS.iso88597] = "ibm-9005_X110-2007" }
            if mask & CS.mask(CS.jisx212) != 0 { names[CS.jisx212] = "jisx-212" }
            if mask & CS.mask(CS.gb2312) != 0 { names[CS.gb2312] = "ibm-5478_P100-1995" }
            if mask & CS.mask(CS.ksc5601) != 0 { names[CS.ksc5601] = "windows-949-2000" }
            return names
        case .kr:
            return [0: version == 1 ? "icu-internal-25546" : "ibm-949_P110-1999"]
        case .cn:
            var names = [CS.gb2312_1: "ibm-5478_P100-1995", CS.cns11643: "cns-11643-1992"]
            if version >= 1 { names[CS.isoIR165] = "iso-ir-165" }
            return names
        }
    }

    /// _ISO2022Open: the kind from the locale ("ja", "jp", "ko", "kr", "zh", "cn", alone or before "_"), and the
    /// version; nil where ICU4C gives an error.
    static func kind(locale: String, version: Int) -> Kind? {
        let l = Array(locale.utf8.prefix(6))
        func at(_ i: Int) -> UInt8 { i < l.count ? l[i] : 0 }
        guard at(2) == 0x5F || at(2) == 0 else { return nil }
        if at(0) == 0x6A && (at(1) == 0x61 || at(1) == 0x70) { return version <= 4 ? .jp : nil }
        if at(0) == 0x6B && (at(1) == 0x6F || at(1) == 0x72) { return version <= 1 ? .kr : nil }
        if (at(0) == 0x7A && at(1) == 0x68) || (at(0) == 0x63 && at(1) == 0x6E) { return version <= 2 ? .cn : nil }
        return nil
    }
}

extension MBCSTable {
    /// MBCS_FROM_UCHAR32_ISO2022: the bytes of a code point as a number; the length, negative for a fallback.
    func fromUChar32ISO2022(_ c: UInt32, useFallback: Bool, threeBytes: Bool) -> (Int, UInt32) {
        if c < 0x10000 || unicodeMask & MBCS.hasSupplementary != 0 {
            let stage2Entry = stage2(c)
            let value: UInt32, length: Int
            if threeBytes {
                value = value3(stage2Entry, c)
                length = value <= 0xff ? 1 : value <= 0xffff ? 2 : 3
            } else {
                value = value2(stage2Entry, c)
                length = value <= 0xff ? 1 : 2
            }
            if stage2Entry & (1 << (16 + (c & 0xf))) != 0 { return (length, value) }
            if (useFallback || MBCS.isPrivateUse(c)) && value != 0 { return (-length, value) }
        }
        if let ext {
            // ucnv_extSimpleMatchFromU.
            let (match, value) = ExtensionTable(cx: ext).matchFromU(firstCP: c, pre: [], src: [], useFallback: useFallback, flush: true)
            let length = Int((value >> 24) & 0x1f)
            if match >= 2 && length <= 3 { return (value & 0x80000000 != 0 ? length : -length, value & 0xffffff) }
        }
        return (0, 0)
    }

    /// MBCS_SINGLE_FROM_UCHAR32: 1 roundtrip, -1 fallback, 0 none.
    func singleFromUChar32(_ c: UInt32, useFallback: Bool) -> (Int, UInt32) {
        if c >= 0x10000 && unicodeMask & MBCS.hasSupplementary == 0 { return (0, 0) }
        let value = singleResult(c)
        if value >= 0xf00 { return (1, value & 0xff) }
        return (value >= (useFallback ? 0x800 : 0xc00) ? -1 : 0, value & 0xff)
    }
}

/// The state of the shifts: the character set of G0 to G3 and which one is in use (ISO2022State).
struct ISO2022State: Sendable {
    var cs = CharsetSlots(), g = 0, prevG = 0
}

/// The character sets of G0 to G3, as 4 plain fields (S2, 2026-11-24: an array, made with each machine and copied when
/// it changed).
struct CharsetSlots: Sendable {
    private var g0 = 0, g1 = 0, g2 = 0, g3 = 0

    subscript(_ index: Int) -> Int {
        get {
            switch index {
            case 0: return g0
            case 1: return g1
            case 2: return g2
            default: return g3
            }
        }
        set {
            switch index {
            case 0: g0 = newValue
            case 1: g1 = newValue
            case 2: g2 = newValue
            default: g3 = newValue
            }
        }
    }
}

// MARK: - To Unicode

struct ISO2022ToUnicode: ToUnicodeMachine {
    let setup: ISO2022Setup
    /// ICU4C's toUBytes: the bytes of a character or an escape sequence so far; after an error, the bytes of it.
    var pending: [UInt8] = []
    var state = ISO2022State()
    /// The key of an escape sequence so far (0: none), and whether a shift has had nothing after it yet.
    var key = 0, emptySegment = false
    /// Bytes to read again before the next input (ICU4C's preToU replay).
    var replay: [UInt8] = []
    /// ISO-2022-KR version 1: the converter of the bytes between the escape sequences.
    var korean: MBCSToUnicode?

    init(_ setup: ISO2022Setup) {
        self.setup = setup
        if setup.kind == .kr && setup.version == 1, let table = setup.korean { korean = MBCSToUnicode(table, gb18030: false) }
    }

    mutating func reset() {
        (pending, state, key, emptySegment, replay) = ([], ISO2022State(), 0, false, [])
        korean?.reset()
    }

    /// getKey_2022: the state of the escape sequence after one more byte: -1 not one, 0 can go on, 1 done, 2 done
    /// but could go on; with its place in the tables.
    static func nextKey(_ byte: UInt8, _ key: inout Int, _ offset: inout Int) -> Int {
        let togo = ISO2022Tables.normalizedEscapeBytes[Int(byte)]
        guard togo != 0 else {
            (key, offset) = (0, 0)
            return -1
        }
        let wanted = (key << 5) + togo
        var low = 0, high = ISO2022Tables.keys.count, oldMid = 0
        while high != low {
            let mid = (high + low) >> 1
            if mid == oldMid { break }
            if ISO2022Tables.keys[mid] > wanted {
                high = mid
            } else if ISO2022Tables.keys[mid] < wanted {
                low = mid
            } else {
                (key, offset) = (wanted, mid)
                return ISO2022Tables.values[mid]
            }
            oldMid = mid
        }
        (key, offset) = (0, 0)
        return -1
    }

    /// changeState_2022: reads an escape sequence from `at`; the bytes go to `pending`. nil: done or not complete
    /// yet (then `key` is not 0). `extra`: bytes of earlier input to read again after an illegal sequence.
    mutating func changeState(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8]) -> ConversionError? {
        let initialLength = pending.count
        var value = 0, offset = 0
        loop: while at < input.count {
            let c = input[at]
            at += 1
            pending.append(c)
            value = ISO2022ToUnicode.nextKey(c, &key, &offset)
            switch value {
            case 0: continue
            case 1, 2:
                value = 1
                key = 0
                break loop
            default: break loop
            }
        }
        if value == 0 { return nil }
        var error: ConversionError?
        if value == -1 {
            error = .illegalEscapeSequence
        } else {
            switch setup.kind {
            case .jp:
                let next = ISO2022Tables.nextStateJP[offset]
                switch next {
                case CS.invalid: error = .unsupportedEscapeSequence
                case CS.ss2:
                    if state.cs[2] != 0 {
                        if state.g < 2 { state.prevG = state.g }
                        state.g = 2
                    } else {
                        error = .illegalEscapeSequence
                    }
                case CS.iso88591, CS.iso88597:
                    if CS.jpMasks[setup.version] & CS.mask(next) == 0 { error = .unsupportedEscapeSequence } else { state.cs[2] = next }
                default:
                    if CS.jpMasks[setup.version] & CS.mask(next) == 0 { error = .unsupportedEscapeSequence } else { state.cs[0] = next }
                }
            case .cn:
                let next = ISO2022Tables.nextStateCN[offset]
                switch next {
                case CS.invalid: error = .unsupportedEscapeSequence
                case CS.ss2, CS.ss3:
                    let g = next == CS.ss2 ? 2 : 3
                    if state.cs[g] != 0 {
                        if state.g < 2 { state.prevG = state.g }
                        state.g = g
                    } else {
                        error = .illegalEscapeSequence
                    }
                case CS.isoIR165 where setup.version == 0:
                    error = .unsupportedEscapeSequence
                case CS.isoIR165, CS.gb2312_1, CS.cns11643_1:
                    state.cs[1] = next
                case CS.cns11643_2:
                    state.cs[2] = next
                default:
                    if setup.version == 0 { error = .unsupportedEscapeSequence } else { state.cs[3] = next }
                }
            case .kr:
                if offset != 0x30 { error = .unsupportedEscapeSequence }
            }
        }
        if error == nil {
            pending = []
        } else if error == .illegalEscapeSequence && pending.count > 1 {
            // Back to the byte after ESC, which is read again.
            let backOut = pending.count - 1, fromThisInput = pending.count - initialLength
            if backOut <= fromThisInput {
                at -= backOut
            } else {
                extra = Array(pending[1..<(1 + backOut - fromThisInput)])
                at -= fromThisInput
            }
            pending = [pending[0]]
        }
        return error
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let first = position
        let input = joined(replay, source, from: position)
        let base = replay.count
        replay = []
        var at = 0, extra: [UInt8] = []
        let unitsBefore = out.units.count
        let error: ConversionError?
        switch setup.kind {
        case .jp: error = toUnicodeJP(input, &at, &extra, &out)
        case .cn: error = toUnicodeCN(input, &at, &extra, &out)
        case .kr: error = setup.version == 1 ? toUnicodeKRIBM(input, &at, &extra, flush: flush, &out) : toUnicodeKR(input, &at, &extra, &out)
        }
        // The offsets are places in `input`: to places in the source; the replayed bytes have none.
        for k in unitsBefore..<out.units.count where out.keepsOffsets && out.offsets[k] >= 0 {
            let o = Int(out.offsets[k])
            out.offsets[k] = o >= base ? Int32(first + o - base) : -1
        }
        if at >= base {
            replay = extra
            position = first + at - base
        } else {
            replay = extra + input[at..<base]
            position = first
        }
        return error
    }

    /// toUnicodeCallback: the error of a character, with its bytes.
    mutating func characterError(_ char: UInt32, _ unit: UInt32) -> ConversionError {
        pending = char > 0xff ? [UInt8((char >> 8) & 0xff), UInt8(char & 0xff)] : [UInt8(char)]
        return unit == 0xfffe ? .invalidCharacter : .illegalCharacter
    }

    /// Writes a code point with the place of its first byte (-1: in an earlier call).
    func write(_ unit: UInt32, _ start: Int, _ out: inout UnicodeOutput) {
        if unit > 0xffff {
            out.append(UInt16(0xd800 + ((unit - 0x10000) >> 10)), start)
            out.append(UInt16(0xdc00 + ((unit - 0x10000) & 0x3ff)), start)
        } else {
            out.append(UInt16(unit), start)
        }
    }

    /// The escape sequence at `at` (or one that goes on), with the check of an empty segment. ISO-2022-JP starts a
    /// segment with an escape sequence; ISO-2022-CN only with SO.
    mutating func escape(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8], emptyCheck: Bool) -> ConversionError? {
        let before = pending
        let atBefore = at
        var error = changeState(input, &at, &extra)
        if emptyCheck && key == 0 && error == nil && emptySegment {
            error = .illegalEscapeSequence
            pending = before + input[atBefore..<at]
        }
        if error != nil {
            emptySegment = false
            return error
        }
        if key == 0 && setup.kind == .jp { emptySegment = true }
        return nil
    }

    mutating func toUnicodeJP(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8], _ out: inout UnicodeOutput) -> ConversionError? {
        var resumedLead: UInt32?
        if key != 0 {
            if let error = escape(input, &at, &extra, emptyCheck: setup.version == 0) { return error }
        } else if pending.count == 1 && at < input.count {
            resumedLead = UInt32(pending[0])
            pending = []
        }
        while resumedLead != nil || at < input.count {
            var unit: UInt32 = 0xffff
            var char: UInt32
            var cs: Int
            if let lead = resumedLead {
                resumedLead = nil
                char = lead
                cs = state.cs[state.g]
                trail(input, &at, &char, &unit, cs)
            } else {
                char = UInt32(input[at])
                at += 1
                switch char {
                case 0x0F, 0x0E:
                    if setup.version == 3 {
                        if char == 0x0E { state.cs[1] = CS.hwkana7bit }
                        state.g = char == 0x0E ? 1 : 0
                        continue
                    }
                    emptySegment = false
                case 0x1B:
                    at -= 1
                    if let error = escape(input, &at, &extra, emptyCheck: setup.version == 0) { return error }
                    continue
                default:
                    if char == 0x0D || char == 0x0A {
                        if state.cs[0] != CS.ascii && state.cs[0] != CS.jisx201 { state.cs[0] = CS.ascii }
                        state.cs[2] = 0
                        state.g = 0
                    }
                    emptySegment = false
                    cs = state.cs[state.g]
                    if (0xa1...0xdf).contains(char) && setup.version == 4 && !CS.isJPDBCS(cs) {
                        unit = char + (0xff61 - 0xa1)
                        if state.g >= 2 { state.g = state.prevG }
                    } else {
                        switch cs {
                        case CS.ascii:
                            if char <= 0x7f { unit = char }
                        case CS.iso88591:
                            if char <= 0x7f { unit = char + 0x80 }
                            state.g = state.prevG
                        case CS.iso88597:
                            if char <= 0x7f { unit = setup.tables[CS.iso88597]!.stateTable[Int(char + 0x80)] & 0xffff }
                            state.g = state.prevG
                        case CS.jisx201:
                            if char <= 0x7f { unit = char == 0x5c ? 0xa5 : char == 0x7e ? 0x203e : char }
                        case CS.hwkana7bit:
                            if (0x21...0x5f).contains(char) { unit = char + (0xff61 - 0x21) }
                        default:
                            if at < input.count {
                                trail(input, &at, &char, &unit, cs)
                            } else {
                                pending = [UInt8(char)]
                                return nil
                            }
                        }
                    }
                }
            }
            let start = at - (char <= 0xff ? 1 : 2)
            if unit < 0xfffe || unit > 0xffff {
                write(unit, start, &out)
            } else {
                return characterError(char, unit)
            }
        }
        return nil
    }

    /// The trail byte of a double-byte character of ISO-2022-JP (getTrailByte).
    func trail(_ input: [UInt8], _ at: inout Int, _ char: inout UInt32, _ unit: inout UInt32, _ cs: Int) {
        let trailByte = UInt32(input[at])
        let leadIsOk = (0x21...0x7e).contains(char), trailIsOk = (0x21...0x7e).contains(trailByte)
        if leadIsOk && trailIsOk {
            at += 1
            var bytes: (UInt8, UInt8)
            if cs == CS.jisx208 {
                // _2022ToSJIS.
                var c1 = UInt8(char), c2 = UInt8(trailByte)
                if c1 & 1 != 0 {
                    c1 += 1
                    c2 = c2 <= 0x5f ? c2 + 0x1f : c2 <= 0x7e ? c2 + 0x20 : 0
                } else {
                    c2 = (0x21...0x7e).contains(c2) ? c2 + 0x7e : 0
                }
                c1 >>= 1
                c1 = c1 <= 0x2f ? c1 + 0x70 : c1 <= 0x3f ? c1 + 0xb0 : 0
                bytes = (c1, c2)
            } else {
                var value = (char << 8) | trailByte
                if cs == CS.ksc5601 { value += 0x8080 }
                bytes = (UInt8(value >> 8 & 0xff), UInt8(value & 0xff))
            }
            char = (char << 8) | trailByte
            unit = setup.tables[cs]!.simpleGetNextUChar(bytes.0, bytes.1, count: 2)
        } else if !(trailIsOk || CS.isControl(trailByte)) {
            at += 1
            char = 0x10000 | (char << 8) | trailByte
        }
    }

    mutating func toUnicodeKR(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8], _ out: inout UnicodeOutput) -> ConversionError? {
        let table = setup.korean!
        var resumedLead: UInt32?
        if key != 0 {
            emptySegment = false
            if let error = changeState(input, &at, &extra) { return error }
        } else if pending.count == 1 && at < input.count {
            resumedLead = UInt32(pending[0])
            pending = []
        }
        while resumedLead != nil || at < input.count {
            var unit: UInt32 = 0xffff
            var char: UInt32
            var inDBCS = resumedLead != nil
            if let lead = resumedLead {
                resumedLead = nil
                char = lead
            } else {
                char = UInt32(input[at])
                at += 1
                if char == 0x0F {
                    state.g = 0
                    if emptySegment {
                        emptySegment = false
                        pending = [0x0F]
                        return .illegalEscapeSequence
                    }
                    continue
                } else if char == 0x0E {
                    state.g = 1
                    emptySegment = true
                    continue
                } else if char == 0x1B {
                    at -= 1
                    emptySegment = false
                    if let error = changeState(input, &at, &extra) { return error }
                    continue
                }
                emptySegment = false
                inDBCS = state.g == 1
                if inDBCS && at >= input.count {
                    pending = [UInt8(char)]
                    return nil
                }
            }
            if inDBCS {
                let trailByte = UInt32(input[at])
                let leadIsOk = (0x21...0x7e).contains(char), trailIsOk = (0x21...0x7e).contains(trailByte)
                if leadIsOk && trailIsOk {
                    at += 1
                    unit = table.simpleGetNextUChar(UInt8(char + 0x80), UInt8(trailByte + 0x80), count: 2)
                    char = (char << 8) | trailByte
                } else if !(trailIsOk || CS.isControl(trailByte)) {
                    at += 1
                    char = ((char << 8) | trailByte) & 0xffff
                }
            } else if char <= 0x7f {
                unit = table.simpleGetNextUChar(UInt8(char), count: 1)
            }
            if unit < 0xfffe {
                out.append(UInt16(unit), at - (char <= 0xff ? 1 : 2))
            } else {
                return characterError(char, unit)
            }
        }
        return nil
    }

    /// ISO-2022-KR version 1: the bytes between the escape sequences go to the converter of the bytes.
    mutating func toUnicodeKRIBM(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8], flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        if key != 0, let error = changeState(input, &at, &extra) { return error }
        if key != 0 { return nil }
        while at < input.count {
            var end = at
            while end < input.count && input[end] != 0x1B { end += 1 }
            if at != end {
                korean!.pending = pending
                let error = korean!.toUnicode(Array(input[0..<end]), &at, flush: flush, &out)
                pending = korean!.pending
                if let error { return error }
            }
            if at == input.count { return nil }
            if let error = changeState(input, &at, &extra) { return error }
        }
        return nil
    }

    mutating func toUnicodeCN(_ input: [UInt8], _ at: inout Int, _ extra: inout [UInt8], _ out: inout UnicodeOutput) -> ConversionError? {
        var resumedLead: UInt32?
        if key != 0 {
            if let error = escape(input, &at, &extra, emptyCheck: true) { return error }
        } else if pending.count == 1 && at < input.count {
            resumedLead = UInt32(pending[0])
            pending = []
        }
        while resumedLead != nil || at < input.count {
            var unit: UInt32 = 0xffff
            var char: UInt32
            var inDBCS = resumedLead != nil
            if let lead = resumedLead {
                resumedLead = nil
                char = lead
            } else {
                char = UInt32(input[at])
                at += 1
                switch char {
                case 0x0F:
                    state.g = 0
                    if emptySegment {
                        emptySegment = false
                        pending = [0x0F]
                        return .illegalEscapeSequence
                    }
                    continue
                case 0x0E where state.cs[1] != 0:
                    state.g = 1
                    emptySegment = true
                    continue
                case 0x0E:
                    emptySegment = false
                case 0x1B:
                    at -= 1
                    if let error = escape(input, &at, &extra, emptyCheck: true) { return error }
                    continue
                default:
                    if char == 0x0D || char == 0x0A { state = ISO2022State() }
                    emptySegment = false
                    if state.g != 0 {
                        if at >= input.count {
                            pending = [UInt8(char)]
                            return nil
                        }
                        inDBCS = true
                    } else if char <= 0x7f {
                        unit = char
                    }
                }
            }
            if inDBCS {
                let trailByte = UInt32(input[at])
                let leadIsOk = (0x21...0x7e).contains(char), trailIsOk = (0x21...0x7e).contains(trailByte)
                if leadIsOk && trailIsOk {
                    at += 1
                    let cs = state.cs[state.g]
                    if cs >= CS.cns11643_0 {
                        unit = setup.tables[CS.cns11643]!.simpleGetNextUChar(UInt8(0x80 + cs - CS.cns11643_0), UInt8(char), UInt8(trailByte), count: 3)
                    } else {
                        unit = setup.tables[cs].map { $0.simpleGetNextUChar(UInt8(char), UInt8(trailByte), count: 2) } ?? 0xffff
                    }
                    char = (char << 8) | trailByte
                } else if !(trailIsOk || CS.isControl(trailByte)) {
                    at += 1
                    char = 0x10000 | (char << 8) | trailByte
                }
                if state.g >= 2 { state.g = state.prevG }
            }
            let start = at - (char <= 0xff ? 1 : 2)
            if unit < 0xfffe || unit > 0xffff {
                write(unit, start, &out)
            } else {
                return characterError(char, unit)
            }
        }
        return nil
    }
}

// MARK: - From Unicode

struct ISO2022FromUnicode: FromUnicodeMachine {
    let setup: ISO2022Setup
    let useFallback: Bool
    var ownPending: UInt32 = 0
    var state = ISO2022State()
    /// ISO-2022-KR: in the double-byte set (ICU4C's fromUnicodeStatus), and its escape sequence before the first byte
    /// of a conversion (ICU4C puts it in the charErrorBuffer).
    var koreanDBCS = false, headerPending = false
    /// ISO-2022-KR version 1: the converter of the bytes.
    var korean: MBCSFromUnicode?

    var pending: UInt32 {
        get { korean?.pending ?? ownPending }
        set { if korean != nil { korean!.pending = newValue } else { ownPending = newValue } }
    }

    init(_ setup: ISO2022Setup, useFallback: Bool) {
        (self.setup, self.useFallback) = (setup, useFallback)
        if setup.kind == .kr && setup.version == 1, let table = setup.korean { korean = MBCSFromUnicode(table, gb18030: false, useFallback: useFallback) }
        headerPending = setup.kind == .kr
    }

    mutating func reset() {
        (ownPending, state, koreanDBCS) = (0, ISO2022State(), false)
        korean?.reset()
        headerPending = setup.kind == .kr
    }

    mutating func writeSubstitute(subChar: [UInt8], subChar1: UInt8, invalid: [UInt16], offset: Int, out: inout BytesOutput) -> Bool {
        var bytes: [UInt8] = []
        let sub = subChar.first ?? 0x1A
        switch setup.kind {
        case .jp:
            if state.g == 1 {
                state.g = 0
                bytes.append(0x0F)
            }
            if state.cs[0] != CS.ascii && state.cs[0] != CS.jisx201 {
                state.cs[0] = CS.ascii
                bytes += [0x1B, 0x28, 0x42]
            }
            bytes.append(sub)
        case .cn:
            if state.g != 0 {
                state.g = 0
                bytes.append(0x0F)
            }
            bytes.append(sub)
        case .kr where setup.version == 1:
            // The converter of the bytes writes it, with its own byte for characters below U+0100 (ICU4C asks it with
            // its own list of the input of the error, which is never set: U+0000).
            return korean!.writeSubstitute(subChar: subChar, subChar1: setup.korean!.subChar1, invalid: [0], offset: offset, out: &out)
        case .kr:
            if subChar.count == 1 {
                if koreanDBCS {
                    koreanDBCS = false
                    bytes.append(0x0F)
                }
                bytes.append(sub)
            } else {
                if !koreanDBCS {
                    koreanDBCS = true
                    bytes.append(0x0E)
                }
                bytes += subChar.prefix(2)
            }
        }
        for byte in bytes { out.append(byte, offset) }
        return true
    }

    /// The place of the last character of the call before its end (for the shift back at the end): -1 if none.
    static func lastCharacter(_ source: [UInt16], _ first: Int, _ at: Int) -> Int {
        var index = at - first
        guard index > 0 else { return -1 }
        index -= 1
        if source[first + index] & 0xFC00 == 0xDC00 && (index == 0 || source[first + index - 1] & 0xFC00 == 0xD800) { index -= 1 }
        return index >= 0 ? first + index : -1
    }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        if headerPending {
            headerPending = false
            for byte: UInt8 in [0x1B, 0x24, 0x29, 0x43] { out.append(byte, -1) }
        }
        if setup.kind == .kr && setup.version == 1 {
            return korean!.fromUnicode(source, &position, flush: flush, &out)
        }
        let first = position
        var at = position
        defer { position = at }
        var resumed = ownPending
        ownPending = 0
        while resumed != 0 || at < source.count {
            var c: UInt32
            if resumed != 0 {
                c = resumed
                resumed = 0
            } else {
                c = UInt32(source[at])
                at += 1
            }
            if setup.kind == .kr {
                if let error = characterKR(c, source, &at, first, &out) { return error }
                continue
            }
            // A surrogate pair is one code point.
            if c & 0xF800 == 0xD800 {
                if c & 0x400 == 0 {
                    guard at < source.count else {
                        ownPending = c
                        break
                    }
                    guard source[at] & 0xFC00 == 0xDC00 else {
                        ownPending = c
                        return .illegalCharacter
                    }
                    c = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    at += 1
                } else {
                    ownPending = c
                    return .illegalCharacter
                }
            }
            let error = setup.kind == .jp ? characterJP(c, first, at, &out) : characterCN(c, first, at, &out)
            if let error {
                ownPending = c
                return error
            }
        }
        // The shift back to ASCII at the end.
        if flush && at >= source.count && ownPending == 0 {
            var bytes: [UInt8] = []
            switch setup.kind {
            case .jp:
                if state.g != 0 || state.cs[0] != CS.ascii {
                    if state.g != 0 {
                        bytes.append(0x0F)
                        state.g = 0
                    }
                    if state.cs[0] != CS.ascii {
                        bytes += CS.jpEscapes[CS.ascii]
                        state.cs[0] = CS.ascii
                    }
                }
            case .cn:
                if state.g != 0 {
                    state.g = 0
                    bytes.append(0x0F)
                }
            case .kr:
                if koreanDBCS {
                    koreanDBCS = false
                    bytes.append(0x0F)
                }
            }
            let index = ISO2022FromUnicode.lastCharacter(source, first, at)
            for byte in bytes { out.append(byte, index) }
        }
        return nil
    }

    /// One code point of ISO-2022-JP: nil, or the error (U_ILLEGAL for SO, SI and ESC, U_INVALID with no mapping).
    mutating func characterJP(_ c: UInt32, _ first: Int, _ at: Int, _ out: inout BytesOutput) -> ConversionError? {
        func place(_ back: Int) -> Int { at - back >= first ? at - back : -1 }
        if CS.isControl(c) { return .illegalCharacter }
        let version = setup.version
        var choices = CharsetChoices()
        var mask = CS.jpMasks[version]
        if version == 3 || version == 4 { choices.append(CS.hwkana7bit) }
        mask &= ~CS.mask(CS.hwkana7bit)
        choices.append(state.cs[0])
        mask &= ~CS.mask(state.cs[0])
        if state.cs[2] != 0 {
            choices.append(state.cs[2])
            mask &= ~CS.mask(state.cs[2])
        }
        for cs in CS.jpPreference where CS.mask(cs) & mask != 0 {
            choices.append(cs)
            mask &= ~CS.mask(cs)
        }
        var cs = 0, g = 0, length = 0, target: UInt32 = 0
        var useFallback = self.useFallback
        for k in 0..<choices.count where length <= 0 {
            let cs0 = choices[k]
            switch cs0 {
            case CS.ascii:
                if c <= 0x7f { (target, length, cs, g) = (c, 1, cs0, 0) }
            case CS.iso88591:
                if (0xa0...0xff).contains(c) { (target, length, cs, g) = (c - 0x80, 1, cs0, 2) }
            case CS.hwkana7bit:
                if (0xff61...0xff9f).contains(c) {
                    if version == 3 {
                        target = c - (0xff61 - 0x21)
                        length = 1
                        state.cs[1] = cs0
                        cs = cs0
                        g = 1
                    } else if version == 4 {
                        target = c - (0xff61 - 0xa1)
                        length = 1
                        cs = state.cs[0]
                        if CS.isJPDBCS(cs) { cs = CS.jisx201 }
                        g = 0
                    }
                }
            case CS.jisx201:
                let value: UInt32 = c <= 0x7f ? (c != 0x5c && c != 0x7e ? c : 0xfffe) : c == 0xa5 ? 0x5c : c == 0x203e ? 0x7e : 0xfffe
                if value <= 0x7f {
                    (target, length, cs, g) = (value, 1, cs0, 0)
                    useFallback = false
                }
            case CS.jisx208:
                let (length2, value) = setup.tables[cs0]!.fromUChar32ISO2022(c, useFallback: useFallback, threeBytes: false)
                if length2 == 2 || (length2 == -2 && length == 0) {
                    let jis = ISO2022FromUnicode.fromShiftJIS(value)
                    if jis != 0 {
                        (target, length, cs, g) = (jis, length2, cs0, 0)
                        useFallback = false
                    }
                } else if length == 0 && useFallback && (0xff61...0xff9f).contains(c) {
                    (target, length, cs, g) = (ISO2022Tables.halfwidthKatakanaFallbacks[Int(c - 0xff61)], -2, cs0, 0)
                    useFallback = false
                }
            case CS.iso88597:
                let (length2, value) = setup.tables[cs0]!.singleFromUChar32(c, useFallback: useFallback)
                if length2 != 0 && !(length2 < 0 && length != 0) && (0xa0...0xff).contains(value) {
                    (target, length, cs, g) = (value - 0x80, length2, cs0, 2)
                    useFallback = false
                }
            default:
                let (length2, value) = setup.tables[cs0]!.fromUChar32ISO2022(c, useFallback: useFallback, threeBytes: false)
                if length2 == 2 || (length2 == -2 && length == 0) {
                    var v = value
                    if cs0 == CS.ksc5601 {
                        v = ISO2022FromUnicode.fromGR94(value)
                        if v == 0 { break }
                    }
                    (target, length, cs, g) = (v, length2, cs0, 0)
                    useFallback = false
                }
            }
        }
        guard length != 0 else { return .invalidCharacter }
        length = abs(length)
        // The bytes go straight to the output (S2, 2026-11-24: they were gathered in an array for each character); how
        // many there are says which offset they have.
        var count = length
        let shiftIn = state.g == 1 && g == 0
        if shiftIn {
            state.g = 0
            count += 1
        }
        let escape: [UInt8]? = cs != state.cs[g] ? CS.jpEscapes[cs] : nil
        if let escape {
            state.cs[g] = cs
            count += escape.count
        }
        var shiftOut = false, singleShift = false
        if g != state.g {
            if g == 1 {
                shiftOut = true
                state.g = 1
                count += 1
            } else {
                singleShift = true
                count += 2
            }
        }
        if c == 0x0D || c == 0x0A { state.cs[2] = 0 }
        let index = count == 1 ? place(1) : place(c > 0xffff ? 2 : 1)
        if shiftIn { out.append(0x0F, index) }
        if let escape { for byte in escape { out.append(byte, index) } }
        if shiftOut { out.append(0x0E, index) }
        if singleShift {
            out.append(0x1B, index)
            out.append(0x4E, index)
        }
        if length == 2 { out.append(UInt8(target >> 8 & 0xff), index) }
        out.append(UInt8(target & 0xff), index)
        return nil
    }

    /// _2022FromSJIS: a Shift-JIS double byte to JIS X 0208 (0: none).
    static func fromShiftJIS(_ value: UInt32) -> UInt32 {
        if value > 0xEFFC { return 0 }
        let trail = value & 0xff
        var v = value & 0xff00
        v = v <= 0x9f00 ? v - 0x7000 : v - 0xb000
        v <<= 1
        if trail <= 0x9e {
            v -= 0x100
            v |= trail <= 0x7e ? trail - 0x1f : trail - 0x20
        } else {
            v |= trail - 0x7e
        }
        return v
    }

    /// _2022FromGR94DBCS.
    static func fromGR94(_ value: UInt32) -> UInt32 {
        (0xa1a1...0xfefe).contains(value) && (0xa1...0xfe).contains(value & 0xff) ? value - 0x8080 : 0
    }

    /// One code unit of ISO-2022-KR version 0.
    mutating func characterKR(_ c: UInt32, _ source: [UInt16], _ at: inout Int, _ first: Int, _ out: inout BytesOutput) -> ConversionError? {
        let place = at - 1 >= first ? at - 1 : -1
        if CS.isControl(c) {
            ownPending = c
            return .illegalCharacter
        }
        var (length, value) = setup.korean!.fromUChar32ISO2022(c, useFallback: useFallback, threeBytes: false)
        length = abs(length)
        let missing = length > 2 || length == 0 || (length == 1 && value > 0x7f)
            || (length == 2 && (!(0xa1a1...0xfefe).contains(value) || !(0xa1...0xfe).contains(value & 0xff)))
        if !missing {
            let wasDBCS = koreanDBCS
            koreanDBCS = value > 0xff
            if wasDBCS != koreanDBCS { out.append(koreanDBCS ? 0x0E : 0x0F, place) }
            if value <= 0xff {
                out.append(UInt8(value), place)
            } else {
                out.append(UInt8((value >> 8) - 0x80), place)
                out.append(UInt8((value & 0xff) - 0x80), place)
            }
            return nil
        }
        var code = c
        var error: ConversionError?
        if c & 0xF800 == 0xD800 {
            if c & 0x400 == 0 {
                if at < source.count {
                    if source[at] & 0xFC00 == 0xDC00 {
                        code = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                        at += 1
                        error = .invalidCharacter
                    } else {
                        error = .illegalCharacter
                    }
                }
            } else {
                error = .illegalCharacter
            }
        } else {
            error = .invalidCharacter
        }
        ownPending = code
        return error
    }

    /// One code point of ISO-2022-CN.
    mutating func characterCN(_ c: UInt32, _ first: Int, _ at: Int, _ out: inout BytesOutput) -> ConversionError? {
        func place(_ back: Int) -> Int { at - back >= first ? at - back : -1 }
        var bytes: [UInt8] = []
        if c <= 0x7f {
            if CS.isControl(c) { return .illegalCharacter }
            if state.g == 0 {
                bytes = [UInt8(c)]
            } else {
                bytes = [0x0F, UInt8(c)]
                state.g = 0
            }
            if c == 0x0D || c == 0x0A { state = ISO2022State() }
        } else {
            var choices = CharsetChoices()
            var first = state.cs[1]
            if first == 0 { first = CS.gb2312_1 }
            switch setup.version {
            case 0: choices = CharsetChoices(first, first == CS.gb2312_1 ? CS.cns11643_1 : CS.gb2312_1)
            case 1:
                switch first {
                case CS.gb2312_1: choices = CharsetChoices(first, CS.cns11643_1, CS.isoIR165)
                case CS.isoIR165: choices = CharsetChoices(first, CS.gb2312_1, CS.cns11643_1)
                default: choices = CharsetChoices(first, CS.gb2312_1, CS.isoIR165)
                }
            default:
                // ICU4C sets the choices of version 2 but not their count: no character set is tried.
                choices = CharsetChoices()
            }
            var cs = 0, g = 0, length = 0, target: UInt32 = 0
            var useFallback = self.useFallback
            for k in 0..<choices.count where length <= 0 && choices[k] > 0 {
                let cs0 = choices[k]
                if cs0 >= CS.cns11643_0 {
                    let (length2, value) = setup.tables[CS.cns11643]!.fromUChar32ISO2022(c, useFallback: useFallback, threeBytes: true)
                    if length2 == 3 || (length2 == -3 && length == 0) {
                        target = value
                        cs = CS.cns11643_0 + Int(value >> 16) - 0x80
                        if length2 >= 0 {
                            length = 2
                        } else {
                            length = -2
                            useFallback = false
                        }
                        if cs == CS.cns11643_1 {
                            g = 1
                        } else if cs == CS.cns11643_2 {
                            g = 2
                        } else if setup.version == 1 {
                            g = 3
                        } else {
                            length = 0
                        }
                    }
                } else {
                    let (length2, value) = setup.tables[cs0]!.fromUChar32ISO2022(c, useFallback: useFallback, threeBytes: false)
                    if length2 == 2 || (length2 == -2 && length == 0) {
                        (target, length, cs, g) = (value, length2, cs0, 1)
                        useFallback = false
                    }
                }
            }
            guard length != 0 else { return .invalidCharacter }
            if cs != state.cs[g] {
                bytes += cs < CS.cns11643 ? CS.cnEscapes[cs] : CS.cnEscapes[CS.cns11643 + cs - CS.cns11643_1]
                state.cs[g] = cs
            }
            if g != state.g {
                switch g {
                case 1:
                    bytes.append(0x0E)
                    state.g = 1
                case 2: bytes += [0x1B, 0x4E]
                default: bytes += [0x1B, 0x4F]
                }
            }
            bytes += [UInt8(target >> 8 & 0xff), UInt8(target & 0xff)]
        }
        let index = bytes.count == 1 ? place(1) : place(c > 0xffff ? 2 : 1)
        for byte in bytes { out.append(byte, index) }
        return nil
    }
}

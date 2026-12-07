// Conversion between Unicode and other charsets, as ICU4C's converters (common/ucnv.cpp and the files beside it).
// This file: what a caller sees, and the engine that every converter runs in (ICU4C's _toUnicodeWithCallback and
// _fromUnicodeWithCallback, and the callbacks of ucnv_err.cpp). The engine works on UTF-16, as ICU4C does, and
// gives for each unit of the result the place in the input that it comes from, so that ICU4C's own tests can run.
// A result has no limit of size here, so the parts of ICU4C's code for a full target buffer have no counterpart.

/// Why a part of the input cannot be converted. The cases are ICU4C's error codes.
public enum ConversionError: Error, Sendable, Equatable {
    /// Input that is not valid in the charset (U_ILLEGAL_CHAR_FOUND).
    case illegalCharacter
    /// Valid input with no counterpart on the other side (U_INVALID_CHAR_FOUND).
    case invalidCharacter
    /// The input ends in the middle of a character (U_TRUNCATED_CHAR_FOUND).
    case truncatedCharacter
    /// An escape sequence that is not valid in the charset (U_ILLEGAL_ESCAPE_SEQUENCE): in ISO-2022 and HZ, and a byte
    /// order mark missing or of the other order in Java's variants of UTF-16.
    case illegalEscapeSequence
    /// A valid escape sequence that the converter does not support (U_UNSUPPORTED_ESCAPE_SEQUENCE).
    case unsupportedEscapeSequence
}

/// How a part of the input that cannot be converted is written, for `ConversionCallback.escape`.
/// From Unicode: the code units or the code point. To Unicode: the bytes.
public enum ConversionEscape: Sendable, Equatable {
    /// "%U20AC" for a code unit; "%XE4" for a byte. ICU4C's default.
    case icu
    /// "€", "\U0001F600"; "\xE4".
    case c
    /// "&#8364;"; "&#228;".
    case xmlDecimal
    /// "&#x20AC;"; "&#xE4;".
    case xmlHex
    /// "€" for each code unit. From Unicode only.
    case java
    /// "{U+20AC}". From Unicode only.
    case unicode
    /// "\20AC ". From Unicode only.
    case css2
}

/// What a converter does with a part of the input that cannot be converted. ICU4C's callbacks.
public enum ConversionCallback: Sendable, Equatable {
    /// The conversion stops with the error.
    case stop
    /// The part is left out. `onlyUnassigned`: only a character with no counterpart; input that is not valid stops.
    case skip(onlyUnassigned: Bool = false)
    /// The substitution character takes its place: U+FFFD, or the substitution bytes of the charset.
    case substitute(onlyUnassigned: Bool = false)
    /// A text with the numbers of the part takes its place.
    case escape(ConversionEscape = .icu)
}

/// The input of a machine's call: what it kept from the last call, then the source from `position`. With nothing kept
/// and from the start, the source itself, with no copy (S2, 2026-11-24: the copy was made on every call).
@inline(__always)
package func joined<Element>(_ kept: [Element], _ source: [Element], from position: Int) -> [Element] {
    kept.isEmpty && position == 0 ? source : kept + source[position...]
}

/// The result of a conversion to Unicode, with the place of each unit.
package struct UnicodeOutput: Sendable {
    package var units: [UInt16] = []
    /// For each unit: the index in the input of the first byte of its character. -1: not known. Empty when the
    /// output keeps no offsets.
    package var offsets: [Int32] = []
    /// False: no offsets are written (`decode` and `decodeUnits` need none; S2, 2026-11-24: they cost an array and an
    /// append for each unit).
    package let keepsOffsets: Bool

    @inlinable
    package init(keepsOffsets: Bool = true) { self.keepsOffsets = keepsOffsets }

    @inlinable
    package mutating func append(_ unit: UInt16, _ offset: Int) {
        units.append(unit)
        if keepsOffsets { offsets.append(Int32(max(offset, -1))) }
    }

    /// A code point as 1 or 2 units.
    @inlinable
    package mutating func append(codePoint: UInt32, _ offset: Int) {
        if codePoint <= 0xFFFF {
            append(UInt16(codePoint), offset)
        } else {
            append(UInt16(0xD7C0 + (codePoint >> 10)), offset)
            append(UInt16(0xDC00 | (codePoint & 0x3FF)), offset)
        }
    }
}

/// The result of a conversion from Unicode, with the place of each byte.
package struct BytesOutput: Sendable {
    package var bytes: [UInt8] = []
    /// For each byte: the index in the input of the first unit of its character. -1: not known. Empty when the output
    /// keeps no offsets.
    package var offsets: [Int32] = []
    /// False: no offsets are written (`encode` and `encodeUnits` need none).
    package let keepsOffsets: Bool

    @inlinable
    package init(keepsOffsets: Bool = true) { self.keepsOffsets = keepsOffsets }

    @inlinable
    package mutating func append(_ byte: UInt8, _ offset: Int) {
        bytes.append(byte)
        if keepsOffsets { offsets.append(Int32(max(offset, -1))) }
    }
}

/// One charset in the direction to Unicode. It keeps what a piece of input leaves open for the next piece.
package protocol ToUnicodeMachine: Sendable {
    /// The bytes of a character that is not complete yet; after an error, the bytes of the error (ICU4C's toUBytes).
    var pending: [UInt8] { get set }
    /// Converts `source` from `position` on, up to its end or to an error. `flush`: no more input comes.
    /// A machine may keep bytes that it has read and must read again (ICU4C's replay); it reads them first.
    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError?
    /// Back to the state of a new converter.
    mutating func reset()
    /// True for a machine that, as ICU4C's single-byte code for the BMP (ucnv_MBCSSingleToBMPWithOffsets), writes
    /// one offset too many when a call stops at an illegal byte before it wrote anything. See `convert`.
    var leavesStaleOffset: Bool { get }
    /// ucnv_toUCountPending: the bytes held for the next piece of input.
    var pendingCount: Int { get }
}

extension ToUnicodeMachine {
    package var leavesStaleOffset: Bool { false }
    package var pendingCount: Int { pending.count }
}

/// One charset in the direction from Unicode.
package protocol FromUnicodeMachine: Sendable {
    /// A lead surrogate at the end of a piece of input; after an error, the code point of the error (ICU4C's fromUChar32).
    var pending: UInt32 { get set }
    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError?
    mutating func reset()
    /// Writes the substitution bytes in a way of the charset's own (ICU4C's writeSub). false: the charset has none.
    mutating func writeSubstitute(subChar: [UInt8], subChar1: UInt8, invalid: [UInt16], offset: Int, out: inout BytesOutput) -> Bool
    /// True for a machine that, as ICU4C's single-byte code for the BMP (ucnv_MBCSSingleFromBMPWithOffsets), writes
    /// one offset too many when a call stops at a surrogate alone before it wrote anything. See `convert`.
    var leavesStaleOffset: Bool { get }
    /// ucnv_fromUCountPending: the UTF-16 code units held for the next piece of input.
    var pendingCount: Int { get }
}

extension FromUnicodeMachine {
    package var pendingCount: Int { pending > 0 ? 1 : 0 }
    package mutating func writeSubstitute(subChar: [UInt8], subChar1: UInt8, invalid: [UInt16], offset: Int, out: inout BytesOutput) -> Bool { false }
    package var leavesStaleOffset: Bool { false }
}


/// A conversion to Unicode in pieces: ICU4C's ucnv_toUnicode.
package struct ToUnicodeConversion: Sendable {
    package var machine: any ToUnicodeMachine
    package var callback: ConversionCallback
    /// The substitution byte for a character below U+0100 (ICU4C's subChar1): with one, a single bad byte is
    /// U+001A and not U+FFFD.
    package var substitute1: UInt8 = 0
    /// The bytes of the last error (ucnv_getInvalidChars).
    package private(set) var invalidBytes: [UInt8] = []

    package init(machine: any ToUnicodeMachine, callback: ConversionCallback = .substitute()) {
        (self.machine, self.callback) = (machine, callback)
    }

    package mutating func reset() {
        machine.reset()
        invalidBytes = []
        overflow = []
    }

    /// Code units of a conversion that came out after the code point of nextCodePoint (ICU4C's UCharErrorBuffer).
    package var overflow: [UInt16] = []

    /// ucnv_getNextUChar: the next code point of `source` from `position`, which moves past its bytes. All of the
    /// input is there (ICU4C converts with flush). nil and no error: no more input (U_INDEX_OUTOFBOUNDS_ERROR);
    /// nil and an error: the error that the callback left (with "stop").
    package mutating func nextCodePoint(_ source: [UInt8], _ position: inout Int) -> (UInt32?, ConversionError?) {
        if let first = overflow.first {
            if first & 0xFC00 == 0xD800, overflow.count > 1, overflow[1] & 0xFC00 == 0xDC00 {
                let c = (UInt32(first) << 10) + UInt32(overflow[1]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                overflow.removeFirst(2)
                return (c, nil)
            }
            overflow.removeFirst()
            // A lead surrogate that is the last of the overflow: ICU4C reads on for its trail.
            guard first & 0xFC00 == 0xD800, overflow.isEmpty, position < source.count else { return (UInt32(first), nil) }
            let (units, error) = nextUnits(source, &position)
            if let error { return (UInt32(first), error) }
            if let trail = units.first, trail & 0xFC00 == 0xDC00 {
                overflow = Array(units.dropFirst())
                return ((UInt32(first) << 10) + UInt32(trail) - ((0xD800 << 10) + 0xDC00 - 0x10000), nil)
            }
            overflow = units
            return (UInt32(first), nil)
        }
        let (units, error) = nextUnits(source, &position)
        if let error {
            // ICU4C reads on for the trail of a lead surrogate that came out; with an error there, the lead is gone.
            overflow = units.first.map { $0 & 0xFC00 == 0xD800 } == true ? [] : units
            return (nil, error)
        }
        guard !units.isEmpty else { return (nil, nil) }
        var c = UInt32(units[0])
        var rest = units.dropFirst()
        if c & 0xFC00 == 0xD800, let trail = rest.first, trail & 0xFC00 == 0xDC00 {
            c = (c << 10) + UInt32(trail) - ((0xD800 << 10) + 0xDC00 - 0x10000)
            rest = rest.dropFirst()
        }
        overflow = Array(rest)
        return (c, nil)
    }

    /// The output of the shortest piece of the input from `position` that gives some (a lead surrogate only with what
    /// follows it, or at the end), or an error, on a copy of the state that then becomes the state.
    mutating func nextUnits(_ source: [UInt8], _ position: inout Int) -> ([UInt16], ConversionError?) {
        var end = position
        while true {
            end = end < source.count ? end + 1 : end
            var copy = self
            copy.stopAfterOutput = true
            var out = UnicodeOutput(keepsOffsets: false)
            let (error, consumed) = copy.convert(Array(source[position..<end]), flush: end == source.count, into: &out)
            copy.stopAfterOutput = false
            let units = out.units
            if error != nil || (!units.isEmpty && (units[0] & 0xFC00 != 0xD800 || units.count > 1 || end == source.count)) {
                self = copy
                position += consumed
                return (units, error)
            }
            if end == source.count {
                self = copy
                position = end
                return ([], nil)
            }
        }
    }

    /// Converts a piece of input. `flush`: it is the last one. The result is added to `out`. With an error, the
    /// conversion stops after the part that cannot be converted, and `consumed` says where.
    package mutating func convert(_ source: [UInt8], flush: Bool, into out: inout UnicodeOutput) -> (error: ConversionError?, consumed: Int) {
        var position = 0
        // ICU4C's offsets, as in FromUnicodeConversion.convert.
        var stale = 0
        while true {
            let callStart = position, before = out.units.count
            var problem = machine.toUnicode(source, &position, flush: flush, &out)
            let written = out.units.count - before
            if stale > 0 && written > 0 && out.keepsOffsets {
                let count = min(stale, written)
                let moved = Array(out.offsets[before..<(before + written - count)])
                for k in 0..<count { out.offsets[before + k] = Int32(callStart) }
                for (k, offset) in moved.enumerated() { out.offsets[before + count + k] = offset }
                stale = 0
            }
            if problem == .illegalCharacter && written == 0 && machine.leavesStaleOffset { stale += 1 }
            defer { if out.units.count > before + written { stale = 0 } }
            if problem == nil {
                if flush && !machine.pending.isEmpty {
                    // The input ends in the middle of a character.
                    problem = .truncatedCharacter
                } else {
                    if flush { machine.reset() }
                    return (nil, position)
                }
            }
            let invalid = machine.pending
            machine.pending = []
            invalidBytes = invalid
            // ICU4C calls the callback for an escape sequence that the charset does not support as for an unassigned one.
            let unassigned = problem == .invalidCharacter || problem == .unsupportedEscapeSequence
            let start = position - invalid.count
            switch callback {
            case .stop:
                return (problem, position)
            case .skip(let onlyUnassigned):
                if onlyUnassigned && !unassigned { return (problem, position) }
            case .substitute(let onlyUnassigned):
                if onlyUnassigned && !unassigned { return (problem, position) }
                out.append(invalid.count == 1 && substitute1 != 0 ? 0x1A : 0xFFFD, start)
            case .escape(let style):
                for byte in invalid {
                    let text: String
                    switch style {
                    case .xmlDecimal: text = "&#\(byte);"
                    case .xmlHex: text = "&#x" + String(byte, radix: 16, uppercase: true) + ";"
                    case .c: text = "\\x" + hex(UInt32(byte), 2)
                    default: text = "%X" + hex(UInt32(byte), 2)
                    }
                    for unit in text.utf16 { out.append(unit, start) }
                }
            }
            // For ucnv_getNextUChar: ICU4C's output holds one unit, so it stops after a callback that wrote one.
            if stopAfterOutput && !out.units.isEmpty { return (nil, position) }
        }
    }

    /// Stop after a callback that wrote output (for nextCodePoint).
    package var stopAfterOutput = false
}

/// A number in capital hexadecimal digits, with zeros up to `width` digits.
package func hex(_ value: UInt32, _ width: Int) -> String {
    let digits = String(value, radix: 16, uppercase: true)
    return String(repeating: "0", count: max(0, width - digits.count)) + digits
}

/// The code points that the callbacks leave out when a charset does not have them (ICU4C's
/// IS_DEFAULT_IGNORABLE_CODE_POINT, a list in its code).
@inlinable
package func isDefaultIgnorable(_ c: UInt32) -> Bool {
    c == 0x00AD || c == 0x034F || c == 0x061C || c == 0x115F || c == 0x1160 || (0x17B4...0x17B5).contains(c) || (0x180B...0x180F).contains(c)
        || (0x200B...0x200F).contains(c) || (0x202A...0x202E).contains(c) || (0x2060...0x206F).contains(c) || c == 0x3164
        || (0xFE00...0xFE0F).contains(c) || c == 0xFEFF || c == 0xFFA0 || (0xFFF0...0xFFF8).contains(c) || (0x1BCA0...0x1BCA3).contains(c)
        || (0x1D173...0x1D17A).contains(c) || (0xE0000...0xE0FFF).contains(c)
}

/// A conversion from Unicode in pieces: ICU4C's ucnv_fromUnicode.
package struct FromUnicodeConversion: Sendable {
    package var machine: any FromUnicodeMachine
    package var callback: ConversionCallback
    /// The substitution bytes of the charset (ucnv_setSubstChars).
    package var substitute: [UInt8]
    /// A substitution byte for a character below U+0100, in charsets that have one (ICU4C's subChar1). 0: none.
    package var substitute1: UInt8 = 0
    /// A text in the place of the substitution bytes (ucnv_setSubstString).
    package var substituteText: [UInt16]?
    /// The units of the last error (ucnv_getInvalidUChars).
    package private(set) var invalidUnits: [UInt16] = []
    /// ICU4C's own callbacks leave out an unassigned default ignorable code point; a callback of an app's own sees
    /// it. True: the callback sees it too (for tests that stand for such a callback, as ICU4C's tests have).
    package var callbackSeesDefaultIgnorables = false

    package init(machine: any FromUnicodeMachine, substitute: [UInt8], callback: ConversionCallback = .substitute()) {
        (self.machine, self.substitute, self.callback) = (machine, substitute, callback)
    }

    package mutating func reset() {
        machine.reset()
        invalidUnits = []
    }

    /// A text that a callback writes: through the charset, and what it cannot convert as substitution bytes.
    mutating func write(_ units: [UInt16], _ offset: Int, into out: inout BytesOutput) {
        var inner = BytesOutput(keepsOffsets: false)
        let kept = callback
        callback = .substitute()
        _ = convert(units, flush: false, into: &inner)
        callback = kept
        for byte in inner.bytes { out.append(byte, offset) }
    }

    package mutating func convert(_ source: [UInt16], flush: Bool, into out: inout BytesOutput) -> (error: ConversionError?, consumed: Int) {
        var position = 0
        // ICU4C's offsets: a machine with `leavesStaleOffset` moves its pointer to the offsets one place on, with no
        // byte, at a surrogate alone at the start of a call. ucnv_fromUnicode fixes that pointer only when bytes are
        // written, so after a callback that writes nothing (skip), the stale places come first in the offsets of the
        // next bytes, each with the offset of the start of that call, and the offsets of the bytes move back.
        var stale = 0
        while true {
            let callStart = position, before = out.bytes.count
            var problem = machine.fromUnicode(source, &position, flush: flush, &out)
            let written = out.bytes.count - before
            if stale > 0 && written > 0 && out.keepsOffsets {
                let count = min(stale, written)
                let moved = Array(out.offsets[before..<(before + written - count)])
                for k in 0..<count { out.offsets[before + k] = Int32(callStart) }
                for (k, offset) in moved.enumerated() { out.offsets[before + count + k] = offset }
                stale = 0
            }
            if problem == .illegalCharacter && written == 0 && machine.leavesStaleOffset { stale += 1 }
            defer { if out.bytes.count > before + written { stale = 0 } }
            if problem == nil {
                if flush && machine.pending != 0 {
                    // The input ends with a lead surrogate.
                    problem = .truncatedCharacter
                } else {
                    if flush { machine.reset() }
                    return (nil, position)
                }
            }
            let codePoint = machine.pending
            machine.pending = 0
            let units: [UInt16] = codePoint <= 0xFFFF ? [UInt16(codePoint)] : [UInt16(0xD7C0 + (codePoint >> 10)), UInt16(0xDC00 | (codePoint & 0x3FF))]
            invalidUnits = units
            let unassigned = problem == .invalidCharacter
            let start = position - units.count
            // A character that a reader does not see is left out, whatever the callback.
            if unassigned && !callbackSeesDefaultIgnorables && isDefaultIgnorable(codePoint) { continue }
            switch callback {
            case .stop:
                return (problem, position)
            case .skip(let onlyUnassigned):
                if onlyUnassigned && !unassigned { return (problem, position) }
            case .substitute(let onlyUnassigned):
                if onlyUnassigned && !unassigned { return (problem, position) }
                if let substituteText {
                    write(substituteText, start, into: &out)
                } else if machine.writeSubstitute(subChar: substitute, subChar1: substitute1, invalid: units, offset: start, out: &out) {
                    // The charset wrote it.
                } else if substitute1 != 0 && units[0] <= 0xFF {
                    out.append(substitute1, start)
                } else {
                    for byte in substitute { out.append(byte, start) }
                }
            case .escape(let style):
                var text = ""
                switch style {
                case .java: for unit in units { text += "\\u" + hex(UInt32(unit), 4) }
                case .c: text = units.count == 2 ? "\\U" + hex(codePoint, 8) : "\\u" + hex(UInt32(units[0]), 4)
                case .xmlDecimal: text = "&#\(units.count == 2 ? codePoint : UInt32(units[0]));"
                case .xmlHex: text = "&#x" + hex(units.count == 2 ? codePoint : UInt32(units[0]), 0) + ";"
                case .unicode: text = "{U+" + hex(units.count == 2 ? codePoint : UInt32(units[0]), 4) + "}"
                case .css2: text = "\\" + hex(codePoint, 0) + " "
                case .icu: for unit in units { text += "%U" + hex(UInt32(unit), 4) }
                }
                write(Array(text.utf16), start, into: &out)
            }
        }
    }
}

/// The fast paths and the machines of a converter with a mapping table (the product TableConverters, overnight T11):
/// what `Converter` asks a table for, so that the type does not need the code of the tables.
package protocol ConverterTablePaths: Sendable {
    /// The text of bytes that the table maps plainly, straight to UTF-8; nil when some byte sequence does not.
    func decodeMapped(_ bytes: [UInt8]) -> String?
    /// The bytes of a text up to the first character that the table does not map plainly, and where it stopped (in
    /// bytes of UTF-8); nil when the table has no such fast path.
    func encodeMapped(_ text: String, useFallback: Bool) -> ([UInt8], Int)?
    /// `Converter.encode` on from there: character by character where it can, else by the converter's machine; nil
    /// when the text has no contiguous UTF-8.
    func encodeByCharacters(_ text: String, _ converter: Converter, _ start: [UInt8], _ end: Int) throws(ConversionError) -> [UInt8]?
    /// The machine from Unicode, with or without the fallbacks.
    func fromUnicodeMachine(useFallback: Bool) -> @Sendable () -> any FromUnicodeMachine
}

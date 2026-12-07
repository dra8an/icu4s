// A converter: one charset, with its settings. This file has the converters with no data, and the way to the
// converters with a mapping table, whose data is the kind converters.

import Core
import CData

/// A converter between Unicode and one charset. The settings are those of ICU4C's UConverter; a converter does not
/// change: `with(toUnicode:fromUnicode:substitute:substituteText:useFallback:)` gives one with other settings, which
/// shares the tables.
// Decision 223: a final class of lets (a struct of these fields had about 1.2 KB of copy code in every converter app).
public final class Converter: Sendable {
    /// ICU4C's name of the converter: "UTF-8", "ISO-8859-1".
    public let name: String
    /// For input that cannot be converted to Unicode. ICU4C's default: U+FFFD in its place.
    public let toUnicodeCallback: ConversionCallback
    /// For a character that the charset does not have. ICU4C's default: the substitution bytes in its place.
    public let fromUnicodeCallback: ConversionCallback
    /// The substitution bytes (ucnv_setSubstChars).
    public let substitute: [UInt8]
    /// A text in the place of the substitution bytes (ucnv_setSubstString).
    public let substituteText: String?
    /// The substitution byte of the charset for a character below U+0100 (ICU4C's subChar1). 0: none.
    package let substitute1: UInt8
    /// Whether the fallbacks from Unicode of the charset are used (ucnv_setFallback). Fallbacks of private use
    /// characters and fallbacks to Unicode are always used, as in ICU4C.
    public let useFallback: Bool
    /// For a converter with states that reads tables: its machine from Unicode, with or without fallbacks.
    package let fromUnicodeWithFallback: (@Sendable (Bool) -> any FromUnicodeMachine)?
    /// A converter with a mapping table (the product TableConverters): its fast paths and its machines. nil for others.
    package let table: (any ConverterTablePaths)?

    let toUnicodeMachine: @Sendable () -> any ToUnicodeMachine
    let fromUnicodeMachine: @Sendable () -> any FromUnicodeMachine

    /// The code points that the converter can write and read back (ucnv_getUnicodeSet), as ranges in rising order.
    public var unicodeRanges: [ClosedRange<UInt32>] { unicodeSet().ranges }

    /// The set of the code points, and strings, that the converter can write and read back; with fallbacks, also
    /// those that it only writes (ucnv_getUnicodeSet).
    public func unicodeSet(_ kind: UnicodeSetKind = .roundtrip) -> ConverterUnicodeSet { unicodeSetMaker(kind) }
    package let unicodeSetMaker: @Sendable (UnicodeSetKind) -> ConverterUnicodeSet
    /// The static data that ucnv_getType and the like read.
    package let info: ConverterInfo
    /// How `encode` and `decode` write a text straight from or to its UTF-8 when they can (S2, 2026-11-24); nil: always
    /// the conversion.
    let directEncoding: DirectEncoding?

    /// The algorithmic encodings that `encode` and `decode` write straight from or to the UTF-8 of a text.
    package enum DirectEncoding: Sendable {
        /// Each code point up to `highest` as one byte (ISO-8859-1, US-ASCII); a higher one: the conversion, with its callback.
        case latin1(highest: UInt32)
        /// UTF-16 in a byte order, without a byte order mark: every code point of a String has its units.
        case utf16(bigEndian: Bool)
    }

    /// The text of bytes by a direct encoding; nil where the conversion is needed (a byte out of range, a surrogate alone
    /// or an odd count of bytes in UTF-16).
    static func decode(_ bytes: [UInt8], _ direct: DirectEncoding) -> String? {
        var failed = false
        let text = String(unsafeUninitializedCapacity: 3 * bytes.count) { buffer -> Int in
            var n = 0, i = 0
            switch direct {
            case .latin1(let highest):
                for byte in bytes {
                    if UInt32(byte) > highest { failed = true; return 0 }
                    n = encodeUTF8(UInt32(byte), buffer.baseAddress!, n)
                }
            case .utf16(let bigEndian):
                if bytes.count % 2 != 0 { failed = true; return 0 }
                func unit(_ at: Int) -> UInt32 { bigEndian ? UInt32(bytes[at]) << 8 | UInt32(bytes[at + 1]) : UInt32(bytes[at + 1]) << 8 | UInt32(bytes[at]) }
                while i < bytes.count {
                    var c = unit(i)
                    i += 2
                    if c & 0xF800 == 0xD800 {
                        guard c <= 0xDBFF, i < bytes.count, unit(i) & 0xFC00 == 0xDC00 else { failed = true; return 0 }
                        c = 0x10000 + ((c - 0xD800) << 10) + (unit(i) - 0xDC00)
                        i += 2
                    }
                    n = encodeUTF8(c, buffer.baseAddress!, n)
                }
            }
            return n
        }
        return failed ? nil : text
    }

    /// `text` by a direct encoding; nil where the conversion is needed (a code point out of range, UTF-8 that is not
    /// contiguous).
    static func encode(_ text: String, _ direct: DirectEncoding) -> [UInt8]? {
        text.utf8.withContiguousStorageIfAvailable { bytes -> [UInt8]? in
            var out: [UInt8] = []
            var i = 0
            switch direct {
            case .latin1(let highest):
                out.reserveCapacity(bytes.count)
                while i < bytes.count {
                    let (c, length) = decodeValidUTF8(bytes, i)
                    if c > highest { return nil }
                    out.append(UInt8(c))
                    i += length
                }
            case .utf16(let bigEndian):
                out.reserveCapacity(2 * bytes.count)
                func write(_ unit: UInt32) {
                    out.append(UInt8(bigEndian ? unit >> 8 : unit & 0xFF))
                    out.append(UInt8(bigEndian ? unit & 0xFF : unit >> 8))
                }
                while i < bytes.count {
                    let (c, length) = decodeValidUTF8(bytes, i)
                    if c < 0x10000 {
                        write(c)
                    } else {
                        write(0xD7C0 + (c >> 10))
                        write(0xDC00 | (c & 0x3FF))
                    }
                    i += length
                }
            }
            return out
        } ?? nil
    }

    /// All code points; all but the surrogates (a form of Unicode that has no place for a surrogate alone).
    package static let complete: [ClosedRange<UInt32>] = [0...0x10FFFF], noSurrogates: [ClosedRange<UInt32>] = [0...0xD7FF, 0xE000...0x10FFFF]

    /// A converter with no table. `fromWithFallback`: a converter with states whose machine from Unicode has a
    /// fallback setting; `unicodeSet`: its set, else `ranges`.
    package init(_ name: String, substitute: [UInt8], substituteText: String? = nil, ranges: [ClosedRange<UInt32>] = Converter.complete,
                 to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine, direct: DirectEncoding? = nil,
                 fromWithFallback: (@Sendable (Bool) -> any FromUnicodeMachine)? = nil,
                 unicodeSet: (@Sendable (UnicodeSetKind) -> ConverterUnicodeSet)? = nil) {
        (self.name, self.substitute, self.substituteText, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, substituteText, to, from)
        directEncoding = direct
        unicodeSetMaker = unicodeSet ?? { _ in ConverterUnicodeSet(ranges: ranges, strings: []) }
        info = ConverterInfo.fixed(named: name) ?? ConverterInfo(type: .mbcs, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0)
        (table, fromUnicodeWithFallback) = (nil, fromWithFallback)
        (toUnicodeCallback, fromUnicodeCallback, substitute1, useFallback) = (.substitute(), .substitute(), 0, false)
    }

    /// A converter with a mapping table (the product TableConverters makes it).
    package init(name: String, table: any ConverterTablePaths, info: ConverterInfo, substitute: [UInt8], substitute1: UInt8,
                 unicodeSet: @escaping @Sendable (UnicodeSetKind) -> ConverterUnicodeSet,
                 to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine) {
        (self.name, self.table, self.info, self.substitute) = (name, table, info, substitute)
        (unicodeSetMaker, toUnicodeMachine, fromUnicodeMachine) = (unicodeSet, to, from)
        self.substitute1 = substitute1
        (substituteText, directEncoding, fromUnicodeWithFallback) = (nil, nil, nil)
        (toUnicodeCallback, fromUnicodeCallback, useFallback) = (.substitute(), .substitute(), false)
    }

    /// A converter that is another one (the initializers of the other products, which a class reaches only through
    /// a designated initializer): it shares everything with it.
    @usableFromInline
    package init(_ other: Converter) {
        (name, table, info, unicodeSetMaker, toUnicodeMachine) = (other.name, other.table, other.info, other.unicodeSetMaker, other.toUnicodeMachine)
        (directEncoding, fromUnicodeWithFallback, fromUnicodeMachine) = (other.directEncoding, other.fromUnicodeWithFallback, other.fromUnicodeMachine)
        (toUnicodeCallback, fromUnicodeCallback, substitute, substituteText) = (other.toUnicodeCallback, other.fromUnicodeCallback, other.substitute, other.substituteText)
        (substitute1, useFallback) = (other.substitute1, other.useFallback)
    }

    /// The same converter with other settings.
    init(_ base: Converter, toUnicode: ConversionCallback, fromUnicode: ConversionCallback, substitute: [UInt8], substituteText: String?,
         substitute1: UInt8, useFallback: Bool) {
        (name, table, info, unicodeSetMaker, toUnicodeMachine) = (base.name, base.table, base.info, base.unicodeSetMaker, base.toUnicodeMachine)
        (directEncoding, fromUnicodeWithFallback) = (base.directEncoding, base.fromUnicodeWithFallback)
        (toUnicodeCallback, fromUnicodeCallback, self.substitute, self.substituteText) = (toUnicode, fromUnicode, substitute, substituteText)
        (self.substitute1, self.useFallback) = (substitute1, useFallback)
        if useFallback == base.useFallback {
            fromUnicodeMachine = base.fromUnicodeMachine
        } else if let table = base.table {
            fromUnicodeMachine = table.fromUnicodeMachine(useFallback: useFallback)
        } else if let withFallback = base.fromUnicodeWithFallback {
            fromUnicodeMachine = { withFallback(useFallback) }
        } else {
            fromUnicodeMachine = base.fromUnicodeMachine
        }
    }

    /// This converter with other settings; each one not given stays. `toUnicode`: for input that cannot be converted
    /// to Unicode; `fromUnicode`: for a character the charset does not have; `substitute`: the substitution bytes
    /// (ucnv_setSubstChars); `substituteText`: a text in their place (ucnv_setSubstString); `useFallback`: the
    /// charset's fallbacks from Unicode (ucnv_setFallback). As in ICU4C, new substitution bytes or text turn off the
    /// charset's substitution byte for characters below U+0100, and the last of the two that is set is used.
    public func with(toUnicode: ConversionCallback? = nil, fromUnicode: ConversionCallback? = nil, substitute: [UInt8]? = nil,
                     substituteText: String? = nil, useFallback: Bool? = nil) -> Converter {
        let changesSubstitute = substitute != nil || substituteText != nil
        return Converter(self, toUnicode: toUnicode ?? toUnicodeCallback, fromUnicode: fromUnicode ?? fromUnicodeCallback,
                         substitute: substitute ?? self.substitute,
                         substituteText: substituteText ?? (substitute != nil ? nil : self.substituteText),
                         substitute1: changesSubstitute ? 0 : substitute1, useFallback: useFallback ?? self.useFallback)
    }

    /// A converter of the forms of Unicode, Latin-1 or ASCII by ICU4C's name ("UTF-8", "UTF-16,version=1"), when the app
    /// links the product UnicodeConverters (overnight T18): through the hook of the app's data, as the converters with
    /// states. nil: no such converter, or the app does not link the product.
    package static func unicodeForm(named name: String) -> Converter? {
        guard let open = icu4s_unicode_converters_hook() else { return nil }
        var result: Converter? = nil
        let found = name.withCString { cName in withUnsafeMutablePointer(to: &result) { open(cName, $0) } }
        return found != 0 ? result : nil
    }

    /// A conversion to Unicode in pieces, with the settings of the converter.
    package func toUnicode() -> ToUnicodeConversion {
        var conversion = ToUnicodeConversion(machine: toUnicodeMachine(), callback: toUnicodeCallback)
        conversion.substitute1 = substitute1
        return conversion
    }

    /// A conversion from Unicode in pieces, with the settings of the converter.
    package func fromUnicode() -> FromUnicodeConversion {
        var conversion = FromUnicodeConversion(machine: fromUnicodeMachine(), substitute: substitute, callback: fromUnicodeCallback)
        conversion.substituteText = substituteText.map { Array($0.utf16) }
        conversion.substitute1 = substitute1
        return conversion
    }

    /// The text of bytes in the charset. With the callback `.stop`, input that cannot be converted is an error.
    public func decode(_ bytes: [UInt8]) throws(ConversionError) -> String {
        // A table of 1 to 4 bytes whose characters all map plainly: straight to UTF-8 (S2).
        if let table, let text = table.decodeMapped(bytes) { return text }
        if let directEncoding, let text = Converter.decode(bytes, directEncoding) { return text }
        var conversion = toUnicode(), out = UnicodeOutput(keepsOffsets: false)
        out.units.reserveCapacity(bytes.count)
        if let error = conversion.convert(bytes, flush: true, into: &out).error { throw error }
        return string(fromUTF16: out.units)
    }

    /// A text as bytes in the charset. With the callback `.stop`, a character that the charset does not have is an error.
    public func encode(_ text: String) throws(ConversionError) -> [UInt8] {
        // A table of one to four bytes: straight from the UTF-8 up to the first character it does not map plainly; the
        // conversion of the rest goes on from there (S2).
        var rest = text
        var out = BytesOutput(keepsOffsets: false)
        if let table, fromUnicodeWithFallback == nil, let (bytes, end) = table.encodeMapped(text, useFallback: useFallback) {
            if end == text.utf8.count { return bytes }
            // A character that does not map plainly is one the machine converts alone (a table with no shift states has
            // no state before or after it), and the fast path goes on after it, up to one with which a sequence of the
            // extension table may start (S2, 2026-11-28: Big5 on Chinese text with characters it does not have went the
            // slow way to the end, 3.8×).
            if let done = try table.encodeByCharacters(text, self, bytes, end) { return done }
            rest = String(text.utf8[text.utf8.index(text.utf8.startIndex, offsetBy: end)...])!
            out.bytes = bytes
        } else if let directEncoding, let bytes = Converter.encode(text, directEncoding) {
            return bytes
        }
        var conversion = fromUnicode()
        out.bytes.reserveCapacity(text.utf8.count)
        if let error = conversion.convert(utf16Units(of: rest), flush: true, into: &out).error { throw error }
        return out.bytes
    }

    /// ucnv_convert: bytes in the charset of `source` as bytes in this charset, through UTF-16, with the callbacks of
    /// both converters. An error of either one stops it.
    public func convert(_ bytes: [UInt8], from source: Converter) throws(ConversionError) -> [UInt8] {
        try encodeUnits(try source.decodeUnits(bytes))
    }

    /// The UTF-16 code units of bytes in the charset (ucnv_toUChars), which may hold a surrogate alone.
    public func decodeUnits(_ bytes: [UInt8]) throws(ConversionError) -> [UInt16] {
        var conversion = toUnicode(), out = UnicodeOutput(keepsOffsets: false)
        out.units.reserveCapacity(bytes.count)
        if let error = conversion.convert(bytes, flush: true, into: &out).error { throw error }
        return out.units
    }

    /// UTF-16 code units as bytes in the charset (ucnv_fromUChars).
    public func encodeUnits(_ units: [UInt16]) throws(ConversionError) -> [UInt8] {
        var conversion = fromUnicode(), out = BytesOutput(keepsOffsets: false)
        out.bytes.reserveCapacity(2 * units.count)
        if let error = conversion.convert(units, flush: true, into: &out).error { throw error }
        return out.bytes
    }
}

// A converter: one charset, with its settings. This file has the converters with no data, and the way to the
// converters with a mapping table, whose data is the kind converters.

import Core

/// A converter between Unicode and one charset. The settings are those of ICU4C's UConverter.
public struct Converter: Sendable {
    /// ICU4C's name of the converter: "UTF-8", "ISO-8859-1".
    public let name: String
    /// For input that cannot be converted to Unicode. ICU4C's default: U+FFFD in its place.
    public var toUnicodeCallback = ConversionCallback.substitute()
    /// For a character that the charset does not have. ICU4C's default: the substitution bytes in its place.
    public var fromUnicodeCallback = ConversionCallback.substitute()
    /// The substitution bytes (ucnv_setSubstChars). As in ICU4C, setting them turns off the substitution byte for
    /// characters below U+0100 that some charsets have.
    public var substitute: [UInt8] { didSet { substitute1 = 0 } }
    /// A text in the place of the substitution bytes (ucnv_setSubstString).
    public var substituteText: String? { didSet { substitute1 = 0 } }
    /// The substitution byte of the charset for a character below U+0100 (ICU4C's subChar1). 0: none.
    package var substitute1: UInt8 = 0
    /// Use the fallbacks from Unicode of the charset (ucnv_setFallback). Fallbacks of private use characters and
    /// fallbacks to Unicode are always used, as in ICU4C.
    public var useFallback = false {
        didSet {
            if let table { fromUnicodeMachine = table.fromUnicodeMachine(useFallback: useFallback) }
            if let withFallback = fromUnicodeWithFallback {
                let use = useFallback
                fromUnicodeMachine = { withFallback(use) }
            }
        }
    }
    /// For a converter with states that reads tables: its machine from Unicode, with or without fallbacks.
    package var fromUnicodeWithFallback: (@Sendable (Bool) -> any FromUnicodeMachine)?
    /// A converter with a mapping table (the product TableConverters): its fast paths and its machines. nil for others.
    package let table: (any ConverterTablePaths)?

    let toUnicodeMachine: @Sendable () -> any ToUnicodeMachine
    var fromUnicodeMachine: @Sendable () -> any FromUnicodeMachine

    /// The code points that the converter can write and read back (ucnv_getUnicodeSet), as ranges in rising order.
    public var unicodeRanges: [ClosedRange<UInt32>] { unicodeSet().ranges }

    /// The set of the code points, and strings, that the converter can write and read back; with fallbacks, also
    /// those that it only writes (ucnv_getUnicodeSet).
    public func unicodeSet(_ kind: UnicodeSetKind = .roundtrip) -> ConverterUnicodeSet { unicodeSetMaker(kind) }
    package var unicodeSetMaker: @Sendable (UnicodeSetKind) -> ConverterUnicodeSet
    /// The static data that ucnv_getType and the like read.
    package let info: ConverterInfo
    /// How `encode` and `decode` write a text straight from or to its UTF-8 when they can (S2, 2026-11-24); nil: always
    /// the conversion.
    var directEncoding: DirectEncoding?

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

    package init(_ name: String, substitute: [UInt8], substituteText: String? = nil, ranges: [ClosedRange<UInt32>] = Converter.complete,
         to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine, direct: DirectEncoding? = nil) {
        (self.name, self.substitute, self.substituteText, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, substituteText, to, from)
        directEncoding = direct
        unicodeSetMaker = { _ in ConverterUnicodeSet(ranges: ranges, strings: []) }
        info = ConverterInfo.fixed(named: name) ?? ConverterInfo(type: .mbcs, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0)
        table = nil
    }

    /// A converter with a mapping table (the product TableConverters makes it).
    package init(name: String, table: any ConverterTablePaths, info: ConverterInfo, substitute: [UInt8], substitute1: UInt8,
                 unicodeSet: @escaping @Sendable (UnicodeSetKind) -> ConverterUnicodeSet,
                 to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine) {
        (self.name, self.table, self.info, self.substitute) = (name, table, info, substitute)
        (unicodeSetMaker, toUnicodeMachine, fromUnicodeMachine) = (unicodeSet, to, from)
        self.substitute1 = substitute1
    }

    /// UTF-8. The substitute for a character that cannot be written is U+FFFD.
    public static let utf8 = Converter("UTF-8", substitute: [0xEF, 0xBF, 0xBD], ranges: noSurrogates, to: { UTF8ToUnicode() }, from: { UTF8FromUnicode() })
    /// CESU-8: UTF-8 with a supplementary character as its two surrogates, 3 bytes each.
    public static let cesu8 = Converter("CESU-8", substitute: [0xEF, 0xBF, 0xBD], to: { UTF8ToUnicode(isCESU8: true) }, from: { UTF8FromUnicode(isCESU8: true) })
    /// ISO-8859-1: the code points U+0000 to U+00FF as single bytes.
    public static let latin1 = Converter("ISO-8859-1", substitute: [0x1A], ranges: [0...0xFF], to: { Latin1ToUnicode(isASCII: false) }, from: { Latin1FromUnicode(isASCII: false) }, direct: .latin1(highest: 0xFF))
    /// US-ASCII: the code points U+0000 to U+007F as single bytes.
    public static let ascii = Converter("US-ASCII", substitute: [0x1A], ranges: [0...0x7F], to: { Latin1ToUnicode(isASCII: true) }, from: { Latin1FromUnicode(isASCII: true) }, direct: .latin1(highest: 0x7F))

    /// UTF-16 with the byte order of a byte order mark, or else big endian. It writes the byte order of the machine, with a mark.
    public static let utf16 = Converter("UTF-16", substitute: platformIsLittleEndian ? [0xFD, 0xFF] : [0xFF, 0xFD], ranges: noSurrogates,
                                           to: { UTF16ToUnicode(.detect) }, from: { UTF16FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) })
    /// UTF-16, big endian, with no byte order mark.
    public static let utf16BE = Converter("UTF-16BE", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.big) }, from: { UTF16FromUnicode(bigEndian: true, mark: false) }, direct: .utf16(bigEndian: true))
    /// UTF-16, little endian, with no byte order mark.
    public static let utf16LE = Converter("UTF-16LE", substitute: [0xFD, 0xFF], ranges: noSurrogates, to: { UTF16ToUnicode(.little) }, from: { UTF16FromUnicode(bigEndian: false, mark: false) }, direct: .utf16(bigEndian: false))
    /// UTF-32 with the byte order of a byte order mark, or else big endian. It writes the byte order of the machine, with a mark.
    public static let utf32 = Converter("UTF-32", substitute: platformIsLittleEndian ? [0xFD, 0xFF, 0, 0] : [0, 0, 0xFF, 0xFD], ranges: noSurrogates,
                                           to: { UTF32ToUnicode(.detect) }, from: { UTF32FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) })
    /// UTF-32, big endian, with no byte order mark.
    public static let utf32BE = Converter("UTF-32BE", substitute: [0, 0, 0xFF, 0xFD], ranges: noSurrogates, to: { UTF32ToUnicode(.big) }, from: { UTF32FromUnicode(bigEndian: true, mark: false) })
    /// UTF-32, little endian, with no byte order mark.
    public static let utf32LE = Converter("UTF-32LE", substitute: [0xFD, 0xFF, 0, 0], ranges: noSurrogates, to: { UTF32ToUnicode(.little) }, from: { UTF32FromUnicode(bigEndian: false, mark: false) })

    /// ICU4C's variants for the charsets of Java: "Unicode" (a byte order mark must be there), "UnicodeBig" and
    /// "UnicodeLittle" (a mark of the other byte order is an error; they write a mark), and UTF-16 that writes big endian.
    static let javaVariants: [Converter] = [
        Converter("UTF-16,version=1", substitute: platformIsLittleEndian ? [0xFD, 0xFF] : [0xFF, 0xFD], ranges: noSurrogates,
                     to: { UTF16ToUnicode(.detect, version: 1) }, from: { UTF16FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) }),
        Converter("UTF-16,version=2", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.detect, version: 2) }, from: { UTF16FromUnicode(bigEndian: true, mark: true) }),
        Converter("UTF-16BE,version=1", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.big, version: 1) }, from: { UTF16FromUnicode(bigEndian: true, mark: true) }),
        Converter("UTF-16LE,version=1", substitute: [0xFD, 0xFF], ranges: noSurrogates, to: { UTF16ToUnicode(.little, version: 1) }, from: { UTF16FromUnicode(bigEndian: false, mark: true) }),
    ]

    /// The converters of this product that need no data: the forms of Unicode, Latin-1 and ASCII (the algorithmic
    /// converters with states, UTF-7, SCSU, BOCU-1, ..., are in the product StatefulConverters).
    public static let algorithmic: [Converter] = [.utf8, .cesu8, .latin1, .ascii, .utf16, .utf16BE, .utf16LE, .utf32, .utf32BE, .utf32LE]
        + javaVariants

    /// A converter that needs no data, by ICU4C's name of it. nil: no such converter.
    public static func algorithmic(named name: String) -> Converter? {
        algorithmic.first { $0.name == name }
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

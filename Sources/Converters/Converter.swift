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
    var substitute1: UInt8 = 0
    /// Use the fallbacks from Unicode of the charset (ucnv_setFallback). Fallbacks of private use characters and
    /// fallbacks to Unicode are always used, as in ICU4C.
    public var useFallback = false {
        didSet {
            if let table = mbcs { fromUnicodeMachine = Converter.machines(table, useFallback: useFallback, gb18030: isGB18030).1 }
            if let withFallback = fromUnicodeWithFallback {
                let use = useFallback
                fromUnicodeMachine = { withFallback(use) }
            }
        }
    }
    /// For a converter with states that reads tables: its machine from Unicode, with or without fallbacks.
    var fromUnicodeWithFallback: (@Sendable (Bool) -> any FromUnicodeMachine)?
    /// The tables of a converter with a mapping table.
    let mbcs: MBCSTable?
    /// ICU4C's option for GB 18030 (a table whose name has "gb18030" or "GB18030"): its 4-byte sequences that are ranges
    /// of code points, and all code points but the surrogates in its set.
    let isGB18030: Bool

    let toUnicodeMachine: @Sendable () -> any ToUnicodeMachine
    var fromUnicodeMachine: @Sendable () -> any FromUnicodeMachine

    /// The code points that the converter can write and read back (ucnv_getUnicodeSet), as ranges in rising order.
    public var unicodeRanges: [ClosedRange<UInt32>] { unicodeSet().ranges }

    /// The set of the code points, and strings, that the converter can write and read back; with fallbacks, also
    /// those that it only writes (ucnv_getUnicodeSet).
    public func unicodeSet(_ kind: UnicodeSetKind = .roundtrip) -> ConverterUnicodeSet { unicodeSetMaker(kind) }
    var unicodeSetMaker: @Sendable (UnicodeSetKind) -> ConverterUnicodeSet
    /// The static data that ucnv_getType and the like read.
    let info: ConverterInfo
    /// How `encode` and `decode` write a text straight from or to its UTF-8 when they can (S2, 2026-11-24); nil: always
    /// the conversion.
    var directEncoding: DirectEncoding?

    /// The algorithmic encodings that `encode` and `decode` write straight from or to the UTF-8 of a text.
    enum DirectEncoding: Sendable {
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
    static let complete: [ClosedRange<UInt32>] = [0...0x10FFFF], noSurrogates: [ClosedRange<UInt32>] = [0...0xD7FF, 0xE000...0x10FFFF]

    init(_ name: String, substitute: [UInt8], substituteText: String? = nil, ranges: [ClosedRange<UInt32>] = Converter.complete,
         to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine, direct: DirectEncoding? = nil) {
        (self.name, self.substitute, self.substituteText, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, substituteText, to, from)
        directEncoding = direct
        unicodeSetMaker = { _ in ConverterUnicodeSet(ranges: ranges, strings: []) }
        info = ConverterInfo.fixed(named: name) ?? ConverterInfo(type: .mbcs, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0)
        mbcs = nil
        isGB18030 = false
    }

    /// A converter with a mapping table.
    init(table: MBCSTable, name: String) {
        self.name = name
        mbcs = table
        info = ConverterInfo(table: table)
        substitute = table.subChar
        isGB18030 = name.contains("gb18030") || name.contains("GB18030")
        // The option for GB 18030 (ucnv_MBCSGetUnicodeSet): all but the surrogates.
        if isGB18030 {
            unicodeSetMaker = { _ in ConverterUnicodeSet(ranges: Converter.noSurrogates, strings: []) }
        } else {
            unicodeSetMaker = { kind in
                var builder = UnicodeSetBuilder()
                table.addUnicodeSet(&builder, kind)
                return builder.set
            }
        }
        let machines = Converter.machines(table, useFallback: false, gb18030: isGB18030)
        (toUnicodeMachine, fromUnicodeMachine) = (machines.0, machines.1)
        substitute1 = table.subChar1
    }

    static func machines(_ table: MBCSTable, useFallback: Bool, gb18030: Bool)
        -> (@Sendable () -> any ToUnicodeMachine, @Sendable () -> any FromUnicodeMachine) {
        return ({ MBCSToUnicode(table, gb18030: gb18030) }, { MBCSFromUnicode(table, gb18030: gb18030, useFallback: useFallback) })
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

    /// UTF-7. It writes the optional signs of RFC 2152 ("!", "#", ...) as themselves.
    public static let utf7 = Converter("UTF-7", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 0) })
    /// UTF-7 that writes the optional signs in base64, as mail headers need it.
    public static let utf7Restricted = Converter("UTF-7,version=1", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 1) })

    /// The names of mailboxes in IMAP (RFC 2060): a stricter UTF-7.
    public static let imapMailboxName = Converter("IMAP-mailbox-name", substitute: [0x3F], to: { IMAPToUnicode() }, from: { IMAPFromUnicode() })

    /// BOCU-1: a compact form of Unicode whose bytes sort as the code points do.
    public static let bocu1 = Converter("BOCU-1", substitute: [0x1A], to: { BOCU1ToUnicode() }, from: { BOCU1FromUnicode() })

    /// SCSU, the Standard Compression Scheme for Unicode. Its substitution is U+FFFD, as a text.
    public static let scsu = Converter("SCSU", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                          to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: false) })
    /// SCSU that keeps the windows that Japanese text needs for longer.
    public static let scsuJapanese = Converter("SCSU,locale=ja", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                                  to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: true) })

    /// The converters that need no data.
    public static let algorithmic: [Converter] = [.utf8, .cesu8, .latin1, .ascii, .utf16, .utf16BE, .utf16LE, .utf32, .utf32BE, .utf32LE, .utf7, .utf7Restricted,
                                                     .imapMailboxName, .bocu1, .scsu, .scsuJapanese]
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
        if let table = mbcs, let text = table.decodeMapped(bytes) { return text }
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
        if let table = mbcs, fromUnicodeWithFallback == nil, let (bytes, end) = table.encodeMapped(text, useFallback: useFallback) {
            if end == text.utf8.count { return bytes }
            // A character that does not map plainly is one the machine converts alone (a table with no shift states has
            // no state before or after it), and the fast path goes on after it, up to one with which a sequence of the
            // extension table may start (S2, 2026-11-28: Big5 on Chinese text with characters it does not have went the
            // slow way to the end, 3.8×).
            if let done = try encodeByCharacters(text, table, bytes, end) { return done }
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

    /// `encode` on a table with no shift states: the plain characters by the fast path; a character of the BMP that the
    /// table and its extension do not have, with the callback `.substitute` and no substitute text, as the machine
    /// writes it (nothing for a default ignorable, else `substituteBytes`); each other character by the machine alone;
    /// from a character with which a sequence of the extension may start, the rest by the machine. nil: the text has no
    /// contiguous UTF-8.
    func encodeByCharacters(_ text: String, _ table: MBCSTable, _ start: [UInt8], _ end: Int) throws(ConversionError) -> [UInt8]? {
        var conversion: FromUnicodeConversion? = nil   // made for the first character that needs the machine
        var out = BytesOutput(keepsOffsets: false)
        out.bytes = start
        out.bytes.reserveCapacity(text.utf8.count)
        let ext = table.ext.map { ExtensionTable(cx: $0) }
        var substitutes = false
        if case .substitute = fromUnicodeCallback, substituteText == nil { substitutes = true }
        // The machine of GB 18030 writes its ranges of code points where the table has nothing.
        if isGB18030 { substitutes = false }
        let failure: ConversionError?? = text.utf8.withContiguousStorageIfAvailable { bytes -> ConversionError? in
            var i = end
            while i < bytes.count {
                let (c, length) = decodeValidUTF8(bytes, i)
                if let ext, ext.startsSequences(c) {
                    var machine = conversion ?? fromUnicode()
                    machine.reset()
                    let rest = utf16Units(of: String(decoding: UnsafeBufferPointer(rebasing: bytes[i...]), as: UTF8.self))
                    return machine.convert(rest, flush: true, into: &out).error
                }
                // simpleBytes had nothing for it (that stopped encodeMapped): unassigned unless the extension maps it.
                let match = c < 0x10000 && substitutes ? ext.map { $0.matchFromU(firstCP: c, pre: [], src: [], useFallback: useFallback, flush: true).0 } ?? 0 : 2
                if match < 2 {
                    if !isDefaultIgnorable(c) {
                        out.bytes += table.substituteBytes(subChar: substitute, subChar1: substitute1, firstUnit: UInt16(c), useSubChar1: match == 1)
                    }
                } else {
                    if conversion == nil { conversion = fromUnicode() }
                    conversion!.reset()
                    let units: [UInt16] = c < 0x10000 ? [UInt16(c)] : [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))]
                    if let error = conversion!.convert(units, flush: true, into: &out).error { return error }
                }
                i = table.encodeMapped(bytes, from: i + length, useFallback: useFallback, into: &out.bytes)
            }
            return nil
        }
        guard let failure else { return nil }
        if let error = failure { throw error }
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

extension ConverterTables: @unchecked @retroactive Sendable {}

extension ConverterTables {
    /// A converter with a mapping table, by ICU4C's name of it ("ibm-1252_P100-2000"). nil: the data does not have it.
    @usableFromInline
    package func converter(named name: String) -> Converter? { converter(named: name, swapLFNL: false) }

    /// With `swapLFNL`: ICU4C's option swaplfnl, for EBCDIC with LF and NL the other way round; the name of the
    /// converter then ends with ",swaplfnl". On a table where it does not apply, the option is left out, as in ICU4C.
    @usableFromInline
    package func converter(named name: String, swapLFNL: Bool) -> Converter? {
        let reader = TableReader(table: self.table, locales: self.locales, kind: 15, name: "converters")
        let root = LocaleStart(table: reader, kind: "converters", identifier: "und").start
        func data(_ name: String) -> RawBytes? {
            let value = TableReader.fnv1a(name)
            let key = Int((value ^ (value >> 28)) & 0xFFF_FFFF)
            guard let found = reader.find(from: root, key: key) else { return nil }
            return RawBytes(base: reader.largeValue(found.reference).baseAddress!)
        }
        // The converters with states, which read the tables of other converters.
        if name.hasPrefix("ISO_2022,") {
            var pieces = ConverterNamePieces()
            guard pieces.parse(name) == "ISO_2022", let kind = ISO2022Setup.kind(locale: pieces.locale, version: pieces.version) else { return nil }
            // As ICU4C: ISO-2022-KR has versions 0 and 1, and any other version but 1 is 0.
            let version = kind == .kr && pieces.version != 1 ? 0 : pieces.version
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in ISO2022Setup.tableNames(kind, version) {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let locale = kind == .jp ? "ja" : kind == .kr ? "ko" : "zh"
            let korean = kind == .kr ? tables[0] : nil
            let setup = ISO2022Setup(kind: kind, version: version, name: "ISO_2022,locale=\(locale),version=\(version)", tables: CharsetTables(tables), korean: korean)
            let substitute = kind == .kr && version == 1 ? korean!.subChar : [0x1A]
            var converter = Converter(setup.name, substitute: substitute, ranges: [], to: { ISO2022ToUnicode(setup) },
                                         from: { ISO2022FromUnicode(setup, useFallback: false) })
            converter.fromUnicodeWithFallback = { ISO2022FromUnicode(setup, useFallback: $0) }
            converter.unicodeSetMaker = { setup.unicodeSet($0) }
            return converter
        }
        if name == "x11-compound-text" {
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in CompoundText.tableNames {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let sets = tables
            var converter = Converter(name, substitute: [0xEF], ranges: [], to: { CompoundTextToUnicode(sets) },
                                         from: { CompoundTextFromUnicode(sets, useFallback: false) })
            converter.fromUnicodeWithFallback = { CompoundTextFromUnicode(sets, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.compoundText(sets, $0) }
            return converter
        }
        if name.hasPrefix("ISCII,") {
            var pieces = ConverterNamePieces()
            guard pieces.parse(name) == "ISCII" else { return nil }
            return Converter.iscii(version: pieces.version)
        }
        if name.hasPrefix("LMBCS-") {
            var pieces = ConverterNamePieces()
            guard let base = pieces.parse(name), let group = Int(base.dropFirst(6)), LMBCS.optGroups.contains(group) else { return nil }
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in LMBCS.tableNames {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let setup = LMBCSSetup(optGroup: group, localeGroup: LMBCS.group(ofLocale: pieces.locale), tables: tables)
            return Converter(base, substitute: [0x3F], to: { LMBCSToUnicode(setup) }, from: { LMBCSFromUnicode(setup) })
        }
        if name == "HZ" {
            guard let gbData = data("windows-936-2000"), let gb = MBCSTable(gbData, base: data) else { return nil }
            var converter = Converter("HZ", substitute: [0x1A], ranges: [], to: { HZToUnicode(gb) }, from: { HZFromUnicode(gb, useFallback: false) })
            converter.fromUnicodeWithFallback = { HZFromUnicode(gb, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.hz(gb, $0) }
            return converter
        }
        guard let bytes = data(name), let table = MBCSTable(bytes, base: data) else { return nil }
        if swapLFNL && table.swapLFNL() { return Converter(table: table, name: name + ",swaplfnl") }
        return Converter(table: table, name: name)
    }
}

extension Converter {
    /// A converter with a mapping table from the bytes of its table in memory, which must stay (ICU4C's test
    /// converters, for the ported tests). `base`: the bytes of another table, for an extension-only one.
    package static func fromTable(_ data: UnsafeRawPointer, name: String, base: @escaping (String) -> UnsafeRawPointer?) -> Converter? {
        guard let table = MBCSTable(RawBytes(base: data), base: { base($0).map { RawBytes(base: $0) } }) else { return nil }
        return Converter(table: table, name: name)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension Converter {
    /// A converter with a mapping table, by ICU4C's name of it ("ibm-1252_P100-2000"). nil: the data does not have it.
    @_alwaysEmitIntoClient
    public init?(named name: String) {
        guard let made = ConverterTables.table.converter(named: name) else { return nil }
        self = made
    }

    /// With `swapLFNL`: ICU4C's option swaplfnl, for EBCDIC with LF and NL the other way round; the name of the
    /// converter then ends with ",swaplfnl". On a table where it does not apply, the option is left out, as in ICU4C.
    @_alwaysEmitIntoClient
    public init?(named name: String, swapLFNL: Bool) {
        guard let made = ConverterTables.table.converter(named: name, swapLFNL: swapLFNL) else { return nil }
        self = made
    }
}

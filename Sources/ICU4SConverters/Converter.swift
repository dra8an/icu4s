// A converter: one charset, with its settings. This file has the converters with no data, and the way to the
// converters with a mapping table, whose data is the kind converters.

import ICU4S

/// A converter between Unicode and one charset. The settings are those of ICU4C's UConverter.
public struct ICUConverter: Sendable {
    /// ICU4C's name of the converter: "UTF-8", "ISO-8859-1".
    public let name: String
    /// For input that cannot be converted to Unicode. ICU4C's default: U+FFFD in its place.
    public var toUnicodeCallback = ICUConversionCallback.substitute()
    /// For a character that the charset does not have. ICU4C's default: the substitution bytes in its place.
    public var fromUnicodeCallback = ICUConversionCallback.substitute()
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
            if let table = mbcs { fromUnicodeMachine = ICUConverter.machines(table, useFallback: useFallback, name: name).1 }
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

    let toUnicodeMachine: @Sendable () -> any ToUnicodeMachine
    var fromUnicodeMachine: @Sendable () -> any FromUnicodeMachine

    /// The code points that the converter can write and read back (ucnv_getUnicodeSet), as ranges in rising order.
    public var unicodeRanges: [ClosedRange<UInt32>] { unicodeSet().ranges }

    /// The set of the code points, and strings, that the converter can write and read back; with fallbacks, also
    /// those that it only writes (ucnv_getUnicodeSet).
    public func unicodeSet(_ kind: ICUUnicodeSetKind = .roundtrip) -> ICUConverterUnicodeSet { unicodeSetMaker(kind) }
    var unicodeSetMaker: @Sendable (ICUUnicodeSetKind) -> ICUConverterUnicodeSet
    /// The static data that ucnv_getType and the like read.
    let info: ConverterInfo

    /// All code points; all but the surrogates (a form of Unicode that has no place for a surrogate alone).
    static let complete: [ClosedRange<UInt32>] = [0...0x10FFFF], noSurrogates: [ClosedRange<UInt32>] = [0...0xD7FF, 0xE000...0x10FFFF]

    init(_ name: String, substitute: [UInt8], substituteText: String? = nil, ranges: [ClosedRange<UInt32>] = ICUConverter.complete,
         to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine) {
        (self.name, self.substitute, self.substituteText, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, substituteText, to, from)
        unicodeSetMaker = { _ in ICUConverterUnicodeSet(ranges: ranges, strings: []) }
        info = ConverterInfo.fixed(named: name) ?? ConverterInfo(type: .mbcs, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0)
        mbcs = nil
    }

    /// A converter with a mapping table.
    init(table: MBCSTable, name: String) {
        self.name = name
        mbcs = table
        info = ConverterInfo(table: table)
        substitute = table.subChar
        // The option for GB 18030 (ucnv_MBCSGetUnicodeSet): all but the surrogates.
        if name.contains("gb18030") || name.contains("GB18030") {
            unicodeSetMaker = { _ in ICUConverterUnicodeSet(ranges: ICUConverter.noSurrogates, strings: []) }
        } else {
            unicodeSetMaker = { kind in
                var builder = UnicodeSetBuilder()
                table.addUnicodeSet(&builder, kind)
                return builder.set
            }
        }
        let machines = ICUConverter.machines(table, useFallback: false, name: name)
        (toUnicodeMachine, fromUnicodeMachine) = (machines.0, machines.1)
        substitute1 = table.subChar1
    }

    static func machines(_ table: MBCSTable, useFallback: Bool, name: String)
        -> (@Sendable () -> any ToUnicodeMachine, @Sendable () -> any FromUnicodeMachine) {
        // ICU4C's option for GB 18030: its 4-byte sequences that are ranges of code points.
        let gb18030 = name.contains("gb18030") || name.contains("GB18030")
        return ({ MBCSToUnicode(table, gb18030: gb18030) }, { MBCSFromUnicode(table, gb18030: gb18030, useFallback: useFallback) })
    }

    public static let utf8 = ICUConverter("UTF-8", substitute: [0xEF, 0xBF, 0xBD], ranges: noSurrogates, to: { UTF8ToUnicode() }, from: { UTF8FromUnicode() })
    public static let cesu8 = ICUConverter("CESU-8", substitute: [0xEF, 0xBF, 0xBD], to: { UTF8ToUnicode(isCESU8: true) }, from: { UTF8FromUnicode(isCESU8: true) })
    public static let latin1 = ICUConverter("ISO-8859-1", substitute: [0x1A], ranges: [0...0xFF], to: { Latin1ToUnicode(isASCII: false) }, from: { Latin1FromUnicode(isASCII: false) })
    public static let ascii = ICUConverter("US-ASCII", substitute: [0x1A], ranges: [0...0x7F], to: { Latin1ToUnicode(isASCII: true) }, from: { Latin1FromUnicode(isASCII: true) })

    /// UTF-16 with the byte order of a byte order mark, or else big endian. It writes the byte order of the machine, with a mark.
    public static let utf16 = ICUConverter("UTF-16", substitute: platformIsLittleEndian ? [0xFD, 0xFF] : [0xFF, 0xFD], ranges: noSurrogates,
                                           to: { UTF16ToUnicode(.detect) }, from: { UTF16FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) })
    public static let utf16BE = ICUConverter("UTF-16BE", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.big) }, from: { UTF16FromUnicode(bigEndian: true, mark: false) })
    public static let utf16LE = ICUConverter("UTF-16LE", substitute: [0xFD, 0xFF], ranges: noSurrogates, to: { UTF16ToUnicode(.little) }, from: { UTF16FromUnicode(bigEndian: false, mark: false) })
    public static let utf32 = ICUConverter("UTF-32", substitute: platformIsLittleEndian ? [0xFD, 0xFF, 0, 0] : [0, 0, 0xFF, 0xFD], ranges: noSurrogates,
                                           to: { UTF32ToUnicode(.detect) }, from: { UTF32FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) })
    public static let utf32BE = ICUConverter("UTF-32BE", substitute: [0, 0, 0xFF, 0xFD], ranges: noSurrogates, to: { UTF32ToUnicode(.big) }, from: { UTF32FromUnicode(bigEndian: true, mark: false) })
    public static let utf32LE = ICUConverter("UTF-32LE", substitute: [0xFD, 0xFF, 0, 0], ranges: noSurrogates, to: { UTF32ToUnicode(.little) }, from: { UTF32FromUnicode(bigEndian: false, mark: false) })

    /// ICU4C's variants for the charsets of Java: "Unicode" (a byte order mark must be there), "UnicodeBig" and
    /// "UnicodeLittle" (a mark of the other byte order is an error; they write a mark), and UTF-16 that writes big endian.
    static let javaVariants: [ICUConverter] = [
        ICUConverter("UTF-16,version=1", substitute: platformIsLittleEndian ? [0xFD, 0xFF] : [0xFF, 0xFD], ranges: noSurrogates,
                     to: { UTF16ToUnicode(.detect, version: 1) }, from: { UTF16FromUnicode(bigEndian: !platformIsLittleEndian, mark: true) }),
        ICUConverter("UTF-16,version=2", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.detect, version: 2) }, from: { UTF16FromUnicode(bigEndian: true, mark: true) }),
        ICUConverter("UTF-16BE,version=1", substitute: [0xFF, 0xFD], ranges: noSurrogates, to: { UTF16ToUnicode(.big, version: 1) }, from: { UTF16FromUnicode(bigEndian: true, mark: true) }),
        ICUConverter("UTF-16LE,version=1", substitute: [0xFD, 0xFF], ranges: noSurrogates, to: { UTF16ToUnicode(.little, version: 1) }, from: { UTF16FromUnicode(bigEndian: false, mark: true) }),
    ]

    /// UTF-7. It writes the optional signs of RFC 2152 ("!", "#", ...) as themselves.
    public static let utf7 = ICUConverter("UTF-7", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 0) })
    /// UTF-7 that writes the optional signs in base64, as mail headers need it.
    public static let utf7Restricted = ICUConverter("UTF-7,version=1", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 1) })

    /// The names of mailboxes in IMAP (RFC 2060): a stricter UTF-7.
    public static let imapMailboxName = ICUConverter("IMAP-mailbox-name", substitute: [0x3F], to: { IMAPToUnicode() }, from: { IMAPFromUnicode() })

    /// BOCU-1: a compact form of Unicode whose bytes sort as the code points do.
    public static let bocu1 = ICUConverter("BOCU-1", substitute: [0x1A], to: { BOCU1ToUnicode() }, from: { BOCU1FromUnicode() })

    /// SCSU, the Standard Compression Scheme for Unicode. Its substitution is U+FFFD, as a text.
    public static let scsu = ICUConverter("SCSU", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                          to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: false) })
    /// SCSU that keeps the windows that Japanese text needs for longer.
    public static let scsuJapanese = ICUConverter("SCSU,locale=ja", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                                  to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: true) })

    /// The converters that need no data.
    public static let algorithmic: [ICUConverter] = [.utf8, .cesu8, .latin1, .ascii, .utf16, .utf16BE, .utf16LE, .utf32, .utf32BE, .utf32LE, .utf7, .utf7Restricted,
                                                     .imapMailboxName, .bocu1, .scsu, .scsuJapanese]
        + javaVariants

    /// A converter that needs no data, by ICU4C's name of it. nil: no such converter.
    public static func algorithmic(named name: String) -> ICUConverter? {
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
    public func decode(_ bytes: [UInt8]) throws(ICUConversionError) -> String {
        var conversion = toUnicode(), out = UnicodeOutput()
        if let error = conversion.convert(bytes, flush: true, into: &out).error { throw error }
        return String(decoding: out.units, as: UTF16.self)
    }

    /// A text as bytes in the charset. With the callback `.stop`, a character that the charset does not have is an error.
    public func encode(_ text: String) throws(ICUConversionError) -> [UInt8] {
        var conversion = fromUnicode(), out = BytesOutput()
        if let error = conversion.convert(Array(text.utf16), flush: true, into: &out).error { throw error }
        return out.bytes
    }

    /// ucnv_convert: bytes in the charset of `source` as bytes in this charset, through UTF-16, with the callbacks of
    /// both converters. An error of either one stops it.
    public func convert(_ bytes: [UInt8], from source: ICUConverter) throws(ICUConversionError) -> [UInt8] {
        try encodeUnits(try source.decodeUnits(bytes))
    }

    /// The UTF-16 code units of bytes in the charset (ucnv_toUChars), which may hold a surrogate alone.
    public func decodeUnits(_ bytes: [UInt8]) throws(ICUConversionError) -> [UInt16] {
        var conversion = toUnicode(), out = UnicodeOutput()
        if let error = conversion.convert(bytes, flush: true, into: &out).error { throw error }
        return out.units
    }

    /// UTF-16 code units as bytes in the charset (ucnv_fromUChars).
    public func encodeUnits(_ units: [UInt16]) throws(ICUConversionError) -> [UInt8] {
        var conversion = fromUnicode(), out = BytesOutput()
        if let error = conversion.convert(units, flush: true, into: &out).error { throw error }
        return out.bytes
    }
}

extension ICUConverterTables: @unchecked @retroactive Sendable {}

extension ICUConverterTables {
    /// A converter with a mapping table, by ICU4C's name of it ("ibm-1252_P100-2000"). nil: the data does not have it.
    public func converter(named name: String) -> ICUConverter? { converter(named: name, swapLFNL: false) }

    /// With `swapLFNL`: ICU4C's option swaplfnl, for EBCDIC with LF and NL the other way round; the name of the
    /// converter then ends with ",swaplfnl". On a table where it does not apply, the option is left out, as in ICU4C.
    public func converter(named name: String, swapLFNL: Bool) -> ICUConverter? {
        let reader = TableReader(table: self.table, locales: self.locales, kind: 15, name: "converters")
        let root = LocaleStart(table: reader, kind: "converters", identifier: "und").start
        func data(_ name: String) -> RawBytes? {
            var value: UInt32 = 0x811C9DC5
            for byte in name.utf8 { value = (value ^ UInt32(byte)) &* 0x01000193 }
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
            let setup = ISO2022Setup(kind: kind, version: version, name: "ISO_2022,locale=\(locale),version=\(version)", tables: tables, korean: korean)
            let substitute = kind == .kr && version == 1 ? korean!.subChar : [0x1A]
            var converter = ICUConverter(setup.name, substitute: substitute, ranges: [], to: { ISO2022ToUnicode(setup) },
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
            var converter = ICUConverter(name, substitute: [0xEF], ranges: [], to: { CompoundTextToUnicode(sets) },
                                         from: { CompoundTextFromUnicode(sets, useFallback: false) })
            converter.fromUnicodeWithFallback = { CompoundTextFromUnicode(sets, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.compoundText(sets, $0) }
            return converter
        }
        if name.hasPrefix("ISCII,") {
            var pieces = ConverterNamePieces()
            guard pieces.parse(name) == "ISCII" else { return nil }
            return ICUConverter.iscii(version: pieces.version)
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
            return ICUConverter(base, substitute: [0x3F], to: { LMBCSToUnicode(setup) }, from: { LMBCSFromUnicode(setup) })
        }
        if name == "HZ" {
            guard let gbData = data("windows-936-2000"), let gb = MBCSTable(gbData, base: data) else { return nil }
            var converter = ICUConverter("HZ", substitute: [0x1A], ranges: [], to: { HZToUnicode(gb) }, from: { HZFromUnicode(gb, useFallback: false) })
            converter.fromUnicodeWithFallback = { HZFromUnicode(gb, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.hz(gb, $0) }
            return converter
        }
        guard let bytes = data(name), var table = MBCSTable(bytes, base: data) else { return nil }
        if swapLFNL && table.swapLFNL() { return ICUConverter(table: table, name: name + ",swaplfnl") }
        return ICUConverter(table: table, name: name)
    }
}

extension ICUConverter {
    /// A converter with a mapping table from the bytes of its table in memory, which must stay (ICU4C's test
    /// converters, for the ported tests). `base`: the bytes of another table, for an extension-only one.
    package static func fromTable(_ data: UnsafeRawPointer, name: String, base: @escaping (String) -> UnsafeRawPointer?) -> ICUConverter? {
        guard let table = MBCSTable(RawBytes(base: data), base: { base($0).map { RawBytes(base: $0) } }) else { return nil }
        return ICUConverter(table: table, name: name)
    }
}


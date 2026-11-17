// A converter: one charset, with its settings. This file has the converters with no data.

/// A converter between Unicode and one charset. The settings are those of ICU4C's UConverter.
public struct ICUConverter: Sendable {
    /// ICU4C's name of the converter: "UTF-8", "ISO-8859-1".
    public let name: String
    /// For input that cannot be converted to Unicode. ICU4C's default: U+FFFD in its place.
    public var toUnicodeCallback = ICUConversionCallback.substitute()
    /// For a character that the charset does not have. ICU4C's default: the substitution bytes in its place.
    public var fromUnicodeCallback = ICUConversionCallback.substitute()
    /// The substitution bytes (ucnv_setSubstChars).
    public var substitute: [UInt8]
    /// A text in the place of the substitution bytes (ucnv_setSubstString).
    public var substituteText: String?

    let toUnicodeMachine: @Sendable () -> any ToUnicodeMachine
    let fromUnicodeMachine: @Sendable () -> any FromUnicodeMachine

    /// The code points that the converter can write and read back (ucnv_getUnicodeSet), as ranges in rising order.
    public let unicodeRanges: [ClosedRange<UInt32>]

    /// All code points; all but the surrogates (a form of Unicode that has no place for a surrogate alone).
    static let complete: [ClosedRange<UInt32>] = [0...0x10FFFF], noSurrogates: [ClosedRange<UInt32>] = [0...0xD7FF, 0xE000...0x10FFFF]

    init(_ name: String, substitute: [UInt8], substituteText: String? = nil, ranges: [ClosedRange<UInt32>] = ICUConverter.complete,
         to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine) {
        (self.name, self.substitute, self.substituteText, unicodeRanges, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, substituteText, ranges, to, from)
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
        ToUnicodeConversion(machine: toUnicodeMachine(), callback: toUnicodeCallback)
    }

    /// A conversion from Unicode in pieces, with the settings of the converter.
    package func fromUnicode() -> FromUnicodeConversion {
        var conversion = FromUnicodeConversion(machine: fromUnicodeMachine(), substitute: substitute, callback: fromUnicodeCallback)
        conversion.substituteText = substituteText.map { Array($0.utf16) }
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
}

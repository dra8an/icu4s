// The converters of the forms of Unicode, Latin-1 and ASCII (overnight T18, the review of 2026-12-04's item 3, option
// C): a product of their own, so that an app that converts only with tables (windows-1252) or only with states carries
// none of them. `Converter(named:)` of TableConverters opens them through a hook of the app's data
// (icu4s_unicode_converters_hook), which the data tool writes only for an app that links this product (or
// AllConverters); an app that uses them by their constants (`Converter.utf8`) lists this product.

import CData
import Core
import Converters

extension Converter {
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

}

/// The opener of the forms of Unicode, which the hook of the app's data hands to Converters: the converter of the name
/// (with its options) into `out` (a `Converter?`), and 1; 0 when there is none of that name.
@_cdecl("icu4s_unicode_converter")
@_spi(DataHooks) public func icu4sUnicodeConverter(_ name: UnsafePointer<CChar>, _ out: UnsafeMutableRawPointer) -> Int32 {
    guard let converter = Converter.algorithmic(named: String(cString: name)) else { return 0 }
    out.assumingMemoryBound(to: Converter?.self).pointee = converter
    return 1
}

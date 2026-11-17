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

    init(_ name: String, substitute: [UInt8], to: @escaping @Sendable () -> any ToUnicodeMachine, from: @escaping @Sendable () -> any FromUnicodeMachine) {
        (self.name, self.substitute, toUnicodeMachine, fromUnicodeMachine) = (name, substitute, to, from)
    }

    public static let utf8 = ICUConverter("UTF-8", substitute: [0xEF, 0xBF, 0xBD], to: { UTF8ToUnicode() }, from: { UTF8FromUnicode() })
    public static let cesu8 = ICUConverter("CESU-8", substitute: [0xEF, 0xBF, 0xBD], to: { UTF8ToUnicode(isCESU8: true) }, from: { UTF8FromUnicode(isCESU8: true) })
    public static let latin1 = ICUConverter("ISO-8859-1", substitute: [0x1A], to: { Latin1ToUnicode(isASCII: false) }, from: { Latin1FromUnicode(isASCII: false) })
    public static let ascii = ICUConverter("US-ASCII", substitute: [0x1A], to: { Latin1ToUnicode(isASCII: true) }, from: { Latin1FromUnicode(isASCII: true) })

    /// The converters that need no data.
    public static let algorithmic: [ICUConverter] = [.utf8, .cesu8, .latin1, .ascii]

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

// Streaming conversion (overnight T24, decision 222): text that comes in pieces (a file read in blocks, a network
// response), as ICU4C's ucnv_toUnicode and ucnv_fromUnicode with `flush`, and encoding_rs's Decoder and Encoder.

import Core

extension Converter {
    /// A decoder of bytes that come in pieces: `decode(_:)` gives the text of each piece that is complete and keeps a
    /// partial character for the next piece; `finish()` ends the input. With the converter's settings.
    public final class Decoder {
        var conversion: ToUnicodeConversion
        /// A lead surrogate that ended the last piece's output (CESU-8 and UTF-16 write the 2 halves of a character
        /// apart): it goes before the next piece's output.
        var lead: UInt16 = 0

        init(_ converter: Converter) { conversion = converter.toUnicode() }

        func text(_ bytes: [UInt8], flush: Bool) throws(ConversionError) -> String {
            var out = UnicodeOutput(keepsOffsets: false)
            out.units.reserveCapacity(bytes.count + 1)
            if lead != 0 { out.units.append(lead); lead = 0 }
            let error = conversion.convert(bytes, flush: flush, into: &out).error
            if !flush, error == nil, let last = out.units.last, last & 0xFC00 == 0xD800 { lead = out.units.removeLast() }
            if let error { throw error }
            return string(fromUTF16: out.units)
        }

        /// The text of the next piece of bytes: what is complete so far. A character whose bytes go on in the next piece
        /// waits for it. With the callback `.stop`, input that cannot be converted is an error.
        public func decode(_ bytes: [UInt8]) throws(ConversionError) -> String { try text(bytes, flush: false) }

        /// The end of the input: the text of what is left. A character that the input ends in the middle of is an error
        /// (`.truncatedCharacter`) or the callback's substitute. The decoder is then as new.
        public func finish() throws(ConversionError) -> String { try text([], flush: true) }

        /// ucnv_toUCountPending: the bytes that the decoder holds for the next piece (a partial character, or a partial
        /// match of a sequence of several characters).
        public var pendingByteCount: Int { conversion.machine.pendingCount }
    }

    /// An encoder of text that comes in pieces: `encode(_:)` gives the bytes of each piece; `finish()` ends the input
    /// (a stateful encoding, such as ISO-2022-JP, then goes back to its first state). With the converter's settings.
    public final class Encoder {
        var conversion: FromUnicodeConversion

        init(_ converter: Converter) { conversion = converter.fromUnicode() }

        /// The bytes of the next piece of text. A character that may start a sequence the charset writes as one waits
        /// for the next piece. With the callback `.stop`, a character that the charset does not have is an error.
        public func encode(_ text: String) throws(ConversionError) -> [UInt8] {
            var out = BytesOutput(keepsOffsets: false)
            out.bytes.reserveCapacity(text.utf8.count)
            if let error = conversion.convert(utf16Units(of: text), flush: false, into: &out).error { throw error }
            return out.bytes
        }

        /// The end of the input: the bytes of what is left, and those that close a stateful encoding. The encoder is
        /// then as new.
        public func finish() throws(ConversionError) -> [UInt8] {
            var out = BytesOutput(keepsOffsets: false)
            if let error = conversion.convert([], flush: true, into: &out).error { throw error }
            return out.bytes
        }

        /// ucnv_fromUCountPending: the UTF-16 code units that the encoder holds for the next piece.
        public var pendingCount: Int { conversion.machine.pendingCount }
    }

    /// A decoder of bytes that come in pieces, with this converter's settings.
    public func decoder() -> Decoder { Decoder(self) }

    /// An encoder of text that comes in pieces, with this converter's settings.
    public func encoder() -> Encoder { Encoder(self) }
}

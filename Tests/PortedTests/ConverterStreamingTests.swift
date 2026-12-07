// Streaming conversion (overnight T24, decision 222): a text split at every position decodes and encodes as the whole.

import Testing
@testable import Converters
@testable import TableConverters
@testable import StatefulConverters
@testable import UnicodeConverters
import TestSupport

@Suite struct ConverterStreamingTests {
    static let names = full.converterNames
    static let tables = full.converterTables

    static func open(_ name: String) -> Converter? { Converter(named: name, names: names, tables: tables) }

    /// Each converter's bytes of a text, split in 2 at every position and in pieces of 1 byte: the same text as the
    /// whole; the text split at every character: the same bytes as the whole.
    @Test func splitsAtEveryPosition() throws {
        let text = "Grüße, 日本語のテキスト, Ελληνικά, Русский, 한국어, 中文 😀 €5"
        for name in ["UTF-8", "UTF-16", "UTF-16BE", "UTF-32", "CESU-8", "Shift_JIS", "EUC-JP", "ISO-2022-JP-2", "GB18030", "Big5",
                     "EUC-KR", "UTF-7", "SCSU", "BOCU-1", "HZ", "ibm-930", "ibm-1390", "windows-1252", "ISO-8859-7", "x11-compound-text"] {
            let converter = try #require(Self.open(name), "\(name)")
            let bytes = try converter.encode(text)
            let whole = try converter.decode(bytes)
            for cut in 0...bytes.count {
                let decoder = converter.decoder()
                let joined = try decoder.decode(Array(bytes[..<cut])) + decoder.decode(Array(bytes[cut...])) + decoder.finish()
                #expect(joined == whole, "\(name) cut at \(cut)")
            }
            let byteDecoder = converter.decoder()
            var oneByOne = ""
            for byte in bytes { oneByOne += try byteDecoder.decode([byte]) }
            oneByOne += try byteDecoder.finish()
            #expect(oneByOne == whole, "\(name) byte by byte")
            let characters = Array(text)
            for cut in 0...characters.count {
                let encoder = converter.encoder()
                let joined = try encoder.encode(String(characters[..<cut])) + encoder.encode(String(characters[cut...])) + encoder.finish()
                #expect(joined == bytes, "\(name) text cut at \(cut)")
            }
        }
    }

    /// ccapitst.c TestToUCountPending, its first half: the bytes test3 holds after an m:n prefix (the second half
    /// stops on a full output buffer, which the API does not have: not applicable).
    @Test func TestToUCountPending() throws {
        for (input, expected) in [([0x05, 0x01, 0x02], 3), ([0x01, 0x02], 2), ([0x07, 0x00, 0x01, 0x02], 4)] as [([UInt8], Int)] {
            let decoder = try #require(ConverterCTests.converter("@test3")).with(toUnicode: .stop).decoder()
            _ = try decoder.decode(input)
            #expect(decoder.pendingByteCount == expected, "\(input)")
        }
    }

    /// ccapitst.c TestFromUCountPending, its first half: the UTF-16 units test3 holds after an m:n prefix.
    @Test func TestFromUCountPending() throws {
        for (input, expected) in [([0xDBC4], 1), ([0xDBC4, 0xDE34, 0xD84D], 1), ([0xDBC4, 0xDE34, 0xD900], 3)] as [([UInt16], Int)] {
            let converter = try #require(ConverterCTests.converter("@test3"))
            var conversion = converter.fromUnicode(), out = BytesOutput(keepsOffsets: false)
            _ = conversion.convert(input, flush: false, into: &out)
            #expect(conversion.machine.pendingCount == expected, "\(input)")
        }
    }

    /// A partial character at the end: kept for the next piece (pendingByteCount), an error or a substitute at finish.
    @Test func partialCharacters() throws {
        let decoder = Converter.utf8.decoder()
        #expect(try decoder.decode([0x47, 0xC3]) == "G" && decoder.pendingByteCount == 1)
        #expect(try decoder.decode([0xBC]) == "ü" && decoder.pendingByteCount == 0)
        #expect(try decoder.decode([0xE2, 0x82]) == "" && decoder.pendingByteCount == 2)
        #expect(try decoder.finish() == "\u{FFFD}")
        let stopping = Converter.utf8.with(toUnicode: .stop).decoder()
        _ = try stopping.decode([0xE2, 0x82])
        #expect(throws: ConversionError.truncatedCharacter) { try stopping.finish() }
        // ISO-2022-JP goes back to ASCII at the end.
        let iso = try #require(Self.open("ISO-2022-JP")).encoder()
        #expect(try iso.encode("日") == [0x1B, 0x24, 0x42, 0x46, 0x7C])
        #expect(try iso.finish() == [0x1B, 0x28, 0x42])
    }
}

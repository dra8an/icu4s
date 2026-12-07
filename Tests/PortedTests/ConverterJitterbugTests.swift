// The Jitterbug tests of ICU4C's nucnvtst.c (bugs of ICU4C, kept as tests), in Swift.

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterJitterbugTests {
    let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables

    func open(_ name: String) -> Converter? { Converter(named: name, names: names, tables: tables) }

    /// ISO-2022-JP: CR LF after ESC ( J, twice; and back.
    @Test func TestJitterbug2346() throws {
        let converter = try #require(open("ISO_2022_JP"))
        let source: [UInt8] = [0x1b, 0x24, 0x42, 0x3d, 0x45, 0x1b, 0x28, 0x4a, 0x0d, 0x0a, 0x1b, 0x24, 0x42, 0x3d, 0x45, 0x1b, 0x28, 0x4a, 0x0d, 0x0a]
        let units = try converter.decodeUnits(source)
        #expect(units == [0x91CD, 0x000D, 0x000A, 0x91CD, 0x000D, 0x000A])
        #expect((try? converter.encodeUnits(units)) != nil)
    }

    /// ISO-2022-KR and ibm-25546: more than one escape sequence of the header.
    @Test func TestJitterbug2411() throws {
        let source = Array(("\u{1b}$)Ckknnjhpoiuyqwehg\n" + "\u{1b}$)Cjasdfjasdfhoiuy\u{1b}$)C").utf8)
        // As in ICU4C, the second conversion uses the first converter again (a slip of the test); both must work.
        #expect((try? open("iso-2022-kr")!.decodeUnits(source)) != nil)
        #expect((try? open("ibm-25546")!.decodeUnits(source)) != nil)
    }

    /// Shift-JIS: getNextUChar over the bytes, with no error.
    @Test func TestJitterbug255() throws {
        let converter = try #require(open("shift-jis"))
        let bytes: [UInt8] = [0x95, 0xcf, 0x8a, 0xb7, 0x0d, 0x0a, 0x00]
        var conversion = converter.toUnicode(), position = 0
        while position < bytes.count {
            let (c, error) = conversion.nextCodePoint(bytes, &position)
            #expect(error == nil)
            if c == nil { break }
        }
    }

    /// Empty segments of ISO-2022-JP, -KR, -CN and HZ: an error that the callback substitutes. ICU4C's test checks
    /// the callback's reason (UCNV_IRREGULAR), which the library does not give; here: the error is an illegal escape
    /// sequence, and with substitution the conversion goes through.
    @Test func TestJitterbug6175() throws {
        let cases: [(String, [UInt8])] = [
            ("ISO-2022-JP", [0x61, 0x62, 0x1B, 0x24, 0x42, 0x1B, 0x28, 0x42, 0x63, 0x64, 0x0D, 0x0A]),
            ("ISO-2022-KR", [0x1B, 0x24, 0x29, 0x43, 0x61, 0x0E, 0x0F, 0x62, 0x0D, 0x0A]),
            ("ISO-2022-CN", [0x61, 0x1B, 0x24, 0x29, 0x41, 0x62, 0x0E, 0x0F, 0x1B, 0x24, 0x2A, 0x48, 0x1B, 0x4E, 0x6A, 0x65, 0x63, 0x0D, 0x0A]),
            ("ISO-2022-CN", [0x61, 0x1B, 0x24, 0x29, 0x41, 0x62, 0x0E, 0x1B, 0x24, 0x29, 0x47, 0x68, 0x64, 0x0F, 0x63, 0x0D, 0x0A]),
            ("HZ-GB-2312", [0x61, 0x62, 0x7E, 0x7B, 0x7E, 0x7D, 0x63, 0x64]),
        ]
        for (name, bytes) in cases {
            var converter = try #require(open(name))
            #expect((try? converter.decodeUnits(bytes)) != nil, "\(name)")
            converter = converter.with(toUnicode: .stop)
            do {
                _ = try converter.decodeUnits(bytes)
            } catch {
                #expect(error == .illegalEscapeSequence, "\(name)")
            }
        }
    }

    /// Shift-JIS from UChars, with no error. (ICU4C's test also asks the size first, preflighting, which the library
    /// does not have: its output is an array.)
    @Test func TestJitterbug1293() throws {
        let converter = try #require(open("shift-jis"))
        #expect((try? converter.encodeUnits([0x30DE, 0x30A4, 0x5E83, 0x544A, 0x30BF, 0x30A4, 0x30D7])) != nil)
    }

    /// ebcdic-xml-us: 0x25 and 0x15 are both LF, and LF is 0x25.
    @Test func TestEBCDICUS4XML() throws {
        let converter = try #require(open("ebcdic-xml-us"))
        #expect(try converter.decodeUnits([0x25, 0x15, 0x0D]) == [0x000A, 0x000A, 0x000D])
        #expect(try converter.encodeUnits([0x000A, 0x000A, 0x000D]) == [0x25, 0x25, 0x0D])
    }

    /// ISCII: scripts switched with ATR, and Gurmukhi's special sequences.
    @Test func TestJB5275() throws {
        let data = [0xEF, 0x4B, 0xC0, 0xE9, 0xBF, 0xE9, 0xE8, 0xD8, 0x0A, 0xEF, 0x4A, 0xC0, 0xD4, 0xBF, 0xD4, 0xE8, 0xD8, 0x0A,
                    0xEF, 0x48, 0x38, 0xB3, 0x0A, 0xEF, 0x49, 0x39, 0xB3, 0x0A, 0xEF, 0x4A, 0x3A, 0xB3, 0x0A, 0xEF, 0x4B, 0x3B, 0xB3, 0x0A].map(UInt8.init)
        let expected: [UInt16] = [0x0A5C, 0x0A4D, 0x0A39, 0x0A5C, 0x0A4D, 0x0A39, 0x000A, 0x0AA2, 0x0AB5, 0x0AA1, 0x0AB5, 0x0ACD, 0x0AB9, 0x000A,
                                  0x0038, 0x0C95, 0x000A, 0x0039, 0x0D15, 0x000A, 0x003A, 0x0A95, 0x000A, 0x003B, 0x0A15, 0x000A]
        let converter = try #require(open("iscii"))
        #expect(try converter.decodeUnits(data) == expected)
    }

    /// ISCII Gurmukhi: a line feed goes back to the first script.
    @Test func TestJB5275_1() throws {
        let data = [0x3B, 0xB3, 0x0A, 0xC0, 0xE9, 0xBF, 0xE9, 0xE8, 0xD8, 0x0A, 0xEF, 0x43, 0xC0, 0xE9, 0xBF, 0xE9, 0xE8, 0xD8, 0x0A,
                    0x3B, 0xB3, 0x0A, 0xEF, 0x40, 0x3B, 0xB3, 0x0A].map(UInt8.init)
        let expected: [UInt16] = [0x003b, 0x0a15, 0x000a, 0x0a5c, 0x0a4d, 0x0a39, 0x0a5c, 0x0a4d, 0x0a39, 0x000a, 0x09dd, 0x09dc, 0x09cd, 0x09b9, 0x000a,
                                  0x003b, 0x0a15, 0x000a, 0x003b, 0x0a15, 0x000a]
        let converter = try #require(open("iscii-gur"))
        #expect(try converter.decodeUnits(data) == expected)
    }

    /// ibm-1363: a2 ae, then a2 cut off: getNextUChar gives U+00A1, a substitution, and then no more input.
    @Test func TestICCRunout() throws {
        let converter = try #require(open("ibm-1363"))
        let bytes: [UInt8] = [0xa2, 0xae, 0xa2]
        var conversion = converter.toUnicode(), position = 0
        let first = conversion.nextCodePoint(bytes, &position), second = conversion.nextCodePoint(bytes, &position)
        let third = conversion.nextCodePoint(bytes, &position)
        #expect(first.0 == 0xa1 && first.1 == nil && second.0 == 0x1a && second.1 == nil)
        #expect(third.0 == nil && third.1 == nil)  // U_INDEX_OUTOFBOUNDS_ERROR, 0xFFFF
    }

    /// Jitterbug 930: one offset for each byte written, in a call that does not flush and in the one that does.
    @Test func TestJitterbug930() throws {
        for name in ["csISO2022JP", "csISO2022KR", "csISO2022CN"] {
            let converter = try #require(open(name))
            var conversion = converter.fromUnicode(), out = BytesOutput()
            _ = conversion.convert([0x41, 0x4E01, 0x4E02], flush: false, into: &out)
            #expect(out.offsets.count == out.bytes.count, "\(name)")
            _ = conversion.convert([0x4E03], flush: true, into: &out)
            #expect(out.offsets.count == out.bytes.count, "\(name)")
        }
    }
}


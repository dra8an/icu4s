// Tests of ICU4C's nucnvtst.c about what a converter is: TestConverterTypesAndStarters, TestAmbiguous (with
// TestAmbiguousConverter), TestIsFixedWidth.

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterInfoTests {
    let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables

    func open(_ name: String) -> Converter? { Converter(named: name, names: names, tables: tables) }

    @Test func TestConverterTypesAndStarters() throws {
        let ksc = try #require(open("ksc"))
        #expect(ksc.type == .mbcs && ksc.starters != nil)
        for (name, type) in [("ibm-930", ConverterType.ebcdicStateful), ("ibm-878", .sbcs), ("iso-8859-1", .latin1), ("ibm-1208", .utf8),
                             ("utf-8", .utf8), ("UTF-16BE", .utf16BigEndian), ("UTF-16LE", .utf16LittleEndian), ("UTF-32BE", .utf32BigEndian),
                             ("UTF-32LE", .utf32LittleEndian), ("hz", .hz), ("scsu", .scsu), ("x-iscii-de", .iscii), ("ascii", .usASCII),
                             ("utf-7", .utf7), ("IMAP-mailbox-name", .imapMailbox), ("bocu-1", .bocu1)] {
            #expect(open(name)?.type == type, "\(name)")
        }
    }

    @Test func TestAmbiguous() throws {
        // TestAmbiguousConverter for every available converter: a converter that reads 0x5C as other than a
        // backslash, in an ASCII-like charset, is exactly an ambiguous one, and fixFileSeparator mends it.
        var wrong: [String] = []
        let available = Converter.available(names: names, tables: tables)
        #expect(available.count == 232)
        for name in available {
            let converter = open(name)!
            guard let units = try? converter.decodeUnits([0x61, 0x5B, 0x5C]), units.count >= 3, units[0] == 0x61, units[1] == 0x5B, units[2] != 0xFFFD else { continue }
            if (units[2] != 0x5C) != converter.isAmbiguous { wrong.append(name) }
            var fixed = units
            converter.fixFileSeparator(&fixed)
            if fixed[2] != 0x5C { wrong.append(name + ": not fixed") }
        }
        #expect(wrong == [])
        // A path in Shift-JIS: yen signs, which the fix makes backslashes again, as in Latin-1.
        let target = Array("\\usr\\local\\share\\data\\icutest.txt".utf8)
        let sjis = try #require(open("ibm-943")), latin1 = try #require(open("LATIN-1"))
        var sjisResult = try sjis.decodeUnits(target)
        let latin1Result = try latin1.decodeUnits(target)
        #expect(sjis.isAmbiguous && sjisResult != latin1Result)
        sjis.fixFileSeparator(&sjisResult)
        #expect(sjisResult == latin1Result)
    }

    @Test func TestIsFixedWidth() {
        for name in ["US-ASCII", "UTF32", "ibm-5478_P100-1995"] { #expect(open(name)?.isFixedWidth == true, "\(name)") }
        for name in ["GB18030", "UTF8", "windows-949-2000", "UTF16"] { #expect(open(name)?.isFixedWidth == false, "\(name)") }
    }

    @Test func TestSignatureDetection() {
        // With strings that end at their first NUL (sourceLength -1).
        let strings: [([UInt8], String, Int)] = [
            ([0xFE, 0xFF, 0x00, 0x00], "UTF-16BE", 2), ([0xFF, 0xFE, 0x00, 0x00], "UTF-16LE", 2), ([0xEF, 0xBB, 0xBF, 0x00], "UTF-8", 3),
            ([0x0E, 0xFE, 0xFF, 0x00], "SCSU", 3), ([0xFE, 0xFF], "UTF-16BE", 2), ([0xFF, 0xFE], "UTF-16LE", 2), ([0xEF, 0xBB, 0xBF], "UTF-8", 3),
            ([0x0E, 0xFE, 0xFF], "SCSU", 3), ([0xFE, 0xFF, 0x41, 0x42], "UTF-16BE", 2), ([0xFF, 0xFE, 0x41, 0x41], "UTF-16LE", 2),
            ([0xEF, 0xBB, 0xBF, 0x41], "UTF-8", 3), ([0x0E, 0xFE, 0xFF, 0x41], "SCSU", 3), ([0x2B, 0x2F, 0x76, 0x38, 0x2D], "UTF-7", 5),
            ([0x2B, 0x2F, 0x76, 0x38, 0x41], "UTF-7", 4), ([0x2B, 0x2F, 0x76, 0x39, 0x41], "UTF-7", 4), ([0x2B, 0x2F, 0x76, 0x2B, 0x41], "UTF-7", 4),
            ([0x2B, 0x2F, 0x76, 0x2F, 0x41], "UTF-7", 4), ([0xDD, 0x73, 0x66, 0x73], "UTF-EBCDIC", 4),
        ]
        for (bytes, name, length) in strings {
            let found = Converter.detectUnicodeSignature(Array(bytes.prefix { $0 != 0 }))
            #expect(found?.name == name && found?.length == length, "\(bytes)")
        }
        // With lengths.
        let lengths: [([UInt8], String?, Int)] = [
            ([0xFE, 0xFF, 0x00], "UTF-16BE", 2), ([0xFF, 0xFE, 0x00], "UTF-16LE", 2), ([0xEF, 0xBB, 0xBF, 0x00], "UTF-8", 3),
            ([0x0E, 0xFE, 0xFF, 0x00], "SCSU", 3), ([0x00, 0x00, 0xFE, 0xFF], "UTF-32BE", 4), ([0xFF, 0xFE, 0x00, 0x00], "UTF-32LE", 4),
            ([0xFE, 0xFF], "UTF-16BE", 2), ([0xFF, 0xFE], "UTF-16LE", 2), ([0xEF, 0xBB, 0xBF], "UTF-8", 3), ([0x0E, 0xFE, 0xFF], "SCSU", 3),
            ([0x00, 0x00, 0xFE, 0xFF], "UTF-32BE", 4), ([0xFF, 0xFE, 0x00, 0x00], "UTF-32LE", 4), ([0xFE, 0xFF, 0x41, 0x42], "UTF-16BE", 2),
            ([0xFF, 0xFE, 0x41, 0x41], "UTF-16LE", 2), ([0xEF, 0xBB, 0xBF, 0x41], "UTF-8", 3), ([0x0E, 0xFE, 0xFF, 0x41], "SCSU", 3),
            ([0x00, 0x00, 0xFE, 0xFF, 0x41], "UTF-32BE", 4), ([0xFF, 0xFE, 0x00, 0x00, 0x42], "UTF-32LE", 4), ([0xFB, 0xEE, 0x28], "BOCU-1", 3),
            ([0xFF, 0x41, 0x42], nil, 0),
        ]
        for (bytes, name, length) in lengths {
            let found = Converter.detectUnicodeSignature(bytes)
            #expect(found?.name == name && (found?.length ?? 0) == length, "\(bytes)")
        }
    }
}


// Tests of ICU4C's nucnvtst.c about what a converter is: TestConverterTypesAndStarters, TestAmbiguous (with
// TestAmbiguousConverter), TestIsFixedWidth.

import Testing
@testable import ICU4SConverters
import ICU4STestSupport

@Suite struct ICU4CConverterInfoTests {
    let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables

    func open(_ name: String) -> ICUConverter? { ICUConverter(named: name, names: names, tables: tables) }

    @Test func TestConverterTypesAndStarters() throws {
        let ksc = try #require(open("ksc"))
        #expect(ksc.type == .mbcs && ksc.starters != nil)
        for (name, type) in [("ibm-930", ICUConverterType.ebcdicStateful), ("ibm-878", .sbcs), ("iso-8859-1", .latin1), ("ibm-1208", .utf8),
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
        let available = ICUConverter.available(names: names, tables: tables)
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
}

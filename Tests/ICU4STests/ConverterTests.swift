// Conversion between Unicode and other charsets (the product ICU4SConverters). The values are those of ICU4C 80.

import Foundation
import Testing
@testable import ICU4SConverters
import ICU4STestSupport

@Suite struct ConverterTests {
    @Test func textAndBytes() throws {
        #expect(try ICUConverter.utf8.encode("Grüße €") == [0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65, 0x20, 0xE2, 0x82, 0xAC])
        #expect(try ICUConverter.utf8.decode([0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65]) == "Grüße")
        #expect(try ICUConverter.latin1.encode("Grüße") == [0x47, 0x72, 0xFC, 0xDF, 0x65] && ICUConverter.latin1.decode([0xFC, 0xDF]) == "üß")
        #expect(try ICUConverter.utf16BE.encode("a😀") == [0, 0x61, 0xD8, 0x3D, 0xDE, 0x00] && ICUConverter.utf16LE.decode([0x61, 0, 0x3D, 0xD8, 0x00, 0xDE]) == "a😀")
        #expect(try ICUConverter.utf32BE.encode("a😀") == [0, 0, 0, 0x61, 0, 1, 0xF6, 0])
        // A byte order mark says the byte order, and is not a part of the text.
        #expect(try ICUConverter.utf16.decode([0xFF, 0xFE, 0x61, 0]) == "a" && ICUConverter.utf16.decode([0xFE, 0xFF, 0, 0x61]) == "a" && ICUConverter.utf16.decode([0, 0x61]) == "a")
        #expect(try ICUConverter.utf32.decode([0xFF, 0xFE, 0, 0, 0x61, 0, 0, 0]) == "a")
        // CESU-8: a character above U+FFFF as 2 surrogates of 3 bytes each.
        #expect(try ICUConverter.cesu8.encode("😀") == [0xED, 0xA0, 0xBD, 0xED, 0xB8, 0x80] && ICUConverter.cesu8.decode([0xED, 0xA0, 0xBD, 0xED, 0xB8, 0x80]) == "😀")
        // UTF-7 and the names of IMAP mailboxes.
        #expect(try ICUConverter.utf7.encode("Hi Mom -☺-!") == Array("Hi Mom -+Jjo--!".utf8) && ICUConverter.utf7.decode(Array("Hi Mom -+Jjo--!".utf8)) == "Hi Mom -☺-!")
        #expect(try ICUConverter.imapMailboxName.encode("~peter/mail/日本語") == Array("~peter/mail/&ZeVnLIqe-".utf8))
        #expect(try ICUConverter.imapMailboxName.decode(Array("~peter/mail/&ZeVnLIqe-/&U,BTFw-".utf8)) == "~peter/mail/日本語/台北")
        // BOCU-1: text of one script is one byte for each character; there and back.
        let russian = "Привет, мир"
        let bytes: [UInt8] = [0xD3, 0xD3, 0x90, 0x88, 0x82, 0x85, 0x92, 0x4B, 0xF8, 0x20, 0xD3, 0xF0, 0x88, 0x90]
        #expect(try ICUConverter.bocu1.encode(russian) == bytes && ICUConverter.bocu1.decode(bytes) == russian)
        // SCSU: the same text is a command for the Cyrillic window and then one byte for each character.
        let compressed: [UInt8] = [0x12, 0x9F, 0xC0, 0xB8, 0xB2, 0xB5, 0xC2, 0x2C, 0x20, 0xBC, 0xB8, 0xC0]
        #expect(try ICUConverter.scsu.encode(russian) == compressed && ICUConverter.scsu.decode(compressed) == russian)
    }

    @Test func whatCannotBeConverted() throws {
        // ICU4C's default: a substitution character.
        #expect(try ICUConverter.utf8.decode([0x61, 0xFF, 0x62]) == "a\u{FFFD}b" && ICUConverter.ascii.encode("aéb") == [0x61, 0x1A, 0x62])
        var converter = ICUConverter.ascii
        converter.fromUnicodeCallback = .skip()
        #expect(try converter.encode("aéb") == [0x61, 0x62])
        converter.fromUnicodeCallback = .escape(.xmlDecimal)
        #expect(try converter.encode("aéb") == Array("a&#233;b".utf8))
        converter.fromUnicodeCallback = .escape(.c)
        #expect(try converter.encode("a😀b") == Array("a\\U0001F600b".utf8))
        converter.fromUnicodeCallback = .stop
        #expect(throws: ICUConversionError.invalidCharacter) { try converter.encode("aéb") }
        converter.fromUnicodeCallback = .substitute()
        converter.substitute = [0x3F]
        #expect(try converter.encode("aéb") == Array("a?b".utf8))
        converter.substituteText = "[?]"
        #expect(try converter.encode("aéb") == Array("a[?]b".utf8))
        // A character that a reader does not see (the soft hyphen) is left out, whatever the callback.
        #expect(try converter.encode("a\u{AD}b") == [0x61, 0x62])
        var utf8 = ICUConverter.utf8
        utf8.toUnicodeCallback = .escape(.c)
        #expect(try utf8.decode([0x61, 0xC3, 0x28]) == "a\\xC3(")
        utf8.toUnicodeCallback = .stop
        #expect(throws: ICUConversionError.illegalCharacter) { try utf8.decode([0x61, 0xC3, 0x28]) }
        #expect(throws: ICUConversionError.truncatedCharacter) { try utf8.decode([0x61, 0xE2, 0x82]) }
    }

    /// Input in pieces: a character can begin in one piece and end in the next.
    @Test func inPieces() {
        var conversion = ICUConverter.utf8.toUnicode(), out = UnicodeOutput()
        for (index, piece) in [[0x61, 0xE2], [0x82], [0xAC, 0xF0, 0x9F], [0x98, 0x80]].enumerated() {
            #expect(conversion.convert(piece.map { UInt8($0) }, flush: index == 3, into: &out).error == nil)
        }
        #expect(String(decoding: out.units, as: UTF16.self) == "a€😀")
        var back = ICUConverter.utf8.fromUnicode(), bytes = BytesOutput()
        let units = Array("a😀".utf16)
        for index in units.indices { #expect(back.convert([units[index]], flush: index == units.count - 1, into: &bytes).error == nil) }
        #expect(bytes.bytes == [0x61, 0xF0, 0x9F, 0x98, 0x80])
    }

    @Test func namesOfTheConverters() {
        #expect(ICUConverter.algorithmic.count == 20 && Set(ICUConverter.algorithmic.map(\.name)).count == 20)
        #expect(ICUConverter.algorithmic(named: "UTF-16BE")?.name == "UTF-16BE" && ICUConverter.algorithmic(named: "no-such") == nil)
    }

    /// ICU4C 80: each 97th of 767,826 conversions with 20 converters (the result, the offsets, the error and its input).
    @Test func againstICU4C() {
        var same = 0, different: [String] = []
        for line in golden("conversions-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let ours = conversionCase(fields[0..<5].joined(separator: "\t"))
            if ours == line { same += 1 } else if different.count < 5 { different.append("\(line): \(ours)") }
        }
        #expect(different == [] && same == 7_916)
    }

    /// ICU4C 80: each 2003rd of 6,404,304 conversions with the 190 converters that have a mapping table.
    @Test func tablesAgainstICU4C() {
        let tables = LoadedData.full.converterTables
        var same = 0, different: [String] = []
        for line in golden("conversions-tables-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let ours = conversionCase(fields[0..<5].joined(separator: "\t"), tables: tables)
            if ours == line { same += 1 } else if different.count < 5 { different.append("\(line): \(ours)") }
        }
        #expect(different == [] && same == 3_198)
    }

    @Test func tableConvertersByName() throws {
        let tables = LoadedData.full.converterTables
        #expect(tables.converter(named: "ibm-1252_P100-2000")?.name == "ibm-1252_P100-2000")
        // Only ICU4C's canonical names, for now; no aliases and no option swaplfnl.
        #expect(tables.converter(named: "windows-1252") == nil && tables.converter(named: "no-such") == nil)
        #expect(tables.converter(named: "ibm-1047_P100-1995,swaplfnl") == nil)
        let euc = try #require(tables.converter(named: "ibm-33722_P12A_P12A-2009_U2"))
        #expect(try euc.encode("日本") == [0xC6, 0xFC, 0xCB, 0xDC] && (try euc.decode([0xC6, 0xFC, 0xCB, 0xDC])) == "日本")
        let ebcdic = try #require(tables.converter(named: "ibm-1047_P100-1995"))
        #expect(try ebcdic.encode("A1") == [0xC1, 0xF1])
    }
}

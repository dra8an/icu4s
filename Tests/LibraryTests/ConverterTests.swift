// Conversion between Unicode and other charsets (the product Converters). The values are those of ICU4C 80.

import Foundation
import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterTests {
    @Test func textAndBytes() throws {
        #expect(try Converter.utf8.encode("Grüße €") == [0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65, 0x20, 0xE2, 0x82, 0xAC])
        #expect(try Converter.utf8.decode([0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65]) == "Grüße")
        #expect(try Converter.latin1.encode("Grüße") == [0x47, 0x72, 0xFC, 0xDF, 0x65] && Converter.latin1.decode([0xFC, 0xDF]) == "üß")
        #expect(try Converter.utf16BE.encode("a😀") == [0, 0x61, 0xD8, 0x3D, 0xDE, 0x00] && Converter.utf16LE.decode([0x61, 0, 0x3D, 0xD8, 0x00, 0xDE]) == "a😀")
        #expect(try Converter.utf32BE.encode("a😀") == [0, 0, 0, 0x61, 0, 1, 0xF6, 0])
        // A byte order mark says the byte order, and is not a part of the text.
        #expect(try Converter.utf16.decode([0xFF, 0xFE, 0x61, 0]) == "a" && Converter.utf16.decode([0xFE, 0xFF, 0, 0x61]) == "a" && Converter.utf16.decode([0, 0x61]) == "a")
        #expect(try Converter.utf32.decode([0xFF, 0xFE, 0, 0, 0x61, 0, 0, 0]) == "a")
        // CESU-8: a character above U+FFFF as 2 surrogates of 3 bytes each.
        #expect(try Converter.cesu8.encode("😀") == [0xED, 0xA0, 0xBD, 0xED, 0xB8, 0x80] && Converter.cesu8.decode([0xED, 0xA0, 0xBD, 0xED, 0xB8, 0x80]) == "😀")
        // UTF-7 and the names of IMAP mailboxes.
        #expect(try Converter.utf7.encode("Hi Mom -☺-!") == Array("Hi Mom -+Jjo--!".utf8) && Converter.utf7.decode(Array("Hi Mom -+Jjo--!".utf8)) == "Hi Mom -☺-!")
        #expect(try Converter.imapMailboxName.encode("~peter/mail/日本語") == Array("~peter/mail/&ZeVnLIqe-".utf8))
        #expect(try Converter.imapMailboxName.decode(Array("~peter/mail/&ZeVnLIqe-/&U,BTFw-".utf8)) == "~peter/mail/日本語/台北")
        // BOCU-1: text of one script is one byte for each character; there and back.
        let russian = "Привет, мир"
        let bytes: [UInt8] = [0xD3, 0xD3, 0x90, 0x88, 0x82, 0x85, 0x92, 0x4B, 0xF8, 0x20, 0xD3, 0xF0, 0x88, 0x90]
        #expect(try Converter.bocu1.encode(russian) == bytes && Converter.bocu1.decode(bytes) == russian)
        // SCSU: the same text is a command for the Cyrillic window and then one byte for each character.
        let compressed: [UInt8] = [0x12, 0x9F, 0xC0, 0xB8, 0xB2, 0xB5, 0xC2, 0x2C, 0x20, 0xBC, 0xB8, 0xC0]
        #expect(try Converter.scsu.encode(russian) == compressed && Converter.scsu.decode(compressed) == russian)
    }

    @Test func whatCannotBeConverted() throws {
        // ICU4C's default: a substitution character.
        #expect(try Converter.utf8.decode([0x61, 0xFF, 0x62]) == "a\u{FFFD}b" && Converter.ascii.encode("aéb") == [0x61, 0x1A, 0x62])
        var converter = Converter.ascii
        converter = converter.with(fromUnicode: .skip())
        #expect(try converter.encode("aéb") == [0x61, 0x62])
        converter = converter.with(fromUnicode: .escape(.xmlDecimal))
        #expect(try converter.encode("aéb") == Array("a&#233;b".utf8))
        converter = converter.with(fromUnicode: .escape(.c))
        #expect(try converter.encode("a😀b") == Array("a\\U0001F600b".utf8))
        converter = converter.with(fromUnicode: .stop)
        #expect(throws: ConversionError.invalidCharacter) { try converter.encode("aéb") }
        converter = converter.with(fromUnicode: .substitute())
        converter = converter.with(substitute: [0x3F])
        #expect(try converter.encode("aéb") == Array("a?b".utf8))
        converter = converter.with(substituteText: "[?]")
        #expect(try converter.encode("aéb") == Array("a[?]b".utf8))
        // A character that a reader does not see (the soft hyphen) is left out, whatever the callback.
        #expect(try converter.encode("a\u{AD}b") == [0x61, 0x62])
        var utf8 = Converter.utf8
        utf8 = utf8.with(toUnicode: .escape(.c))
        #expect(try utf8.decode([0x61, 0xC3, 0x28]) == "a\\xC3(")
        utf8 = utf8.with(toUnicode: .stop)
        #expect(throws: ConversionError.illegalCharacter) { try utf8.decode([0x61, 0xC3, 0x28]) }
        #expect(throws: ConversionError.truncatedCharacter) { try utf8.decode([0x61, 0xE2, 0x82]) }
    }

    /// Input in pieces: a character can begin in one piece and end in the next.
    @Test func inPieces() {
        var conversion = Converter.utf8.toUnicode(), out = UnicodeOutput()
        for (index, piece) in [[0x61, 0xE2], [0x82], [0xAC, 0xF0, 0x9F], [0x98, 0x80]].enumerated() {
            #expect(conversion.convert(piece.map { UInt8($0) }, flush: index == 3, into: &out).error == nil)
        }
        #expect(String(decoding: out.units, as: UTF16.self) == "a€😀")
        var back = Converter.utf8.fromUnicode(), bytes = BytesOutput()
        let units = Array("a😀".utf16)
        for index in units.indices { #expect(back.convert([units[index]], flush: index == units.count - 1, into: &bytes).error == nil) }
        #expect(bytes.bytes == [0x61, 0xF0, 0x9F, 0x98, 0x80])
    }

    @Test func namesOfTheConverters() {
        // 14 in the product Converters; the 6 with states (UTF-7, IMAP, BOCU-1, SCSU) in StatefulConverters (overnight T11).
        #expect(Converter.algorithmic.count == 14 && Set(Converter.algorithmic.map(\.name)).count == 14)
        #expect(Converter.statefulAlgorithmic.count == 6 && Converter.utf7.name == "UTF-7")
        #expect(Converter.algorithmic(named: "UTF-16BE")?.name == "UTF-16BE" && Converter.algorithmic(named: "no-such") == nil)
    }

    /// ICU4C 80: each 97th of 791,145 conversions with 20 converters (the result, the offsets, the error and its input).
    @Test func againstICU4C() {
        var same = 0, different: [String] = []
        for line in golden("conversions-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let ours = conversionCase(fields[0..<5].joined(separator: "\t"))
            if ours == line { same += 1 } else if different.count < 5 { different.append("\(line): \(ours)") }
        }
        #expect(different == [] && same == 8_157)
    }

    /// ICU4C 80: each 2003rd of 6,802,890 conversions with the 190 converters that have a mapping table, and 5 with swaplfnl.
    @Test func tablesAgainstICU4C() {
        let tables = LoadedData.full.converterTables
        var same = 0, different: [String] = []
        for line in golden("conversions-tables-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let ours = conversionCase(fields[0..<5].joined(separator: "\t"), tables: tables)
            if ours == line { same += 1 } else if different.count < 5 { different.append("\(line): \(ours)") }
        }
        #expect(different == [] && same == 3_397)
    }

    /// ICU4C 80: each 401st of 1,359,702 conversions with the 36 converters with states (HZ, ISO-2022, LMBCS, ISCII, compound text).
    @Test func statesAgainstICU4C() {
        let tables = LoadedData.full.converterTables
        var same = 0, different: [String] = []
        for line in golden("conversions-states-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let ours = conversionCase(fields[0..<5].joined(separator: "\t"), tables: tables)
            if ours == line { same += 1 } else if different.count < 5 { different.append("\(line): \(ours)") }
        }
        #expect(different == [] && same == 3_391)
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
        #expect(try ebcdic.encode("A1\n") == [0xC1, 0xF1, 0x25])
        // ICU4C's option swaplfnl: LF is 0x15, NL 0x25. It does not apply to a table that is not EBCDIC.
        let swapped = try #require(tables.converter(named: "ibm-1047_P100-1995", swapLFNL: true))
        #expect(swapped.name == "ibm-1047_P100-1995,swaplfnl")
        #expect(try swapped.encode("\n\u{85}") == [0x15, 0x25])
        #expect(try swapped.decode([0x15, 0x25]) == "\n\u{85}")
        #expect(tables.converter(named: "ibm-5348_P100-1997", swapLFNL: true)?.name == "ibm-5348_P100-1997")
    }

    @Test func convertersByAnyName() throws {
        let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
        #expect(names.canonicalName(of: "windows-1252") == "ibm-5348_P100-1997" && names.canonicalName(of: "x-UTF_8") == "UTF-8")
        #expect(names.standardName(of: "ibm-5348_P100-1997", standard: "IANA") == "windows-1252" && names.standardName(of: "windows-1252", standard: "MIME") == nil)
        // A name of 2 converters: it opens the one of the standard listed first (WINDOWS before the names of no standard).
        #expect(names.isAmbiguous("windows-936") && names.canonicalName(of: "windows-936") == "windows-936-2000")
        #expect(names.canonicalName(of: "windows-936", standard: "WINDOWS") == "windows-936-2000" && names.canonicalName(of: "windows-936", standard: "") == "ibm-1386_P100-2001")
        #expect(names.aliases(of: "latin1").first == "ISO-8859-1" && names.standards.first == "UTR22" && names.standards.last == "")
        #expect(Converter(named: "Shift_JIS", names: names, tables: tables)?.name == "ibm-943_P15A-2003")
        #expect(Converter(named: "UnicodeBig", names: names)?.name == "UTF-16BE,version=1")
        #expect(Converter(named: "utf-16,version=3", names: names) == nil && Converter(named: "ibm-1047-s390", names: names, tables: tables)?.name == "ibm-1047_P100-1995,swaplfnl")
        // A name of ICU4C whose converter this library does not have yet.
        #expect(names.canonicalName(of: "ISO-2022-JP") == "ISO_2022,locale=ja,version=0")
        #expect(Converter(named: "ISO-2022-JP", names: names, tables: tables)?.name == "ISO_2022,locale=ja,version=0")
        #expect(Converter(named: "ISO_2022,locale=ja,version=5", names: names, tables: tables) == nil)
        #expect(Converter(named: "csISO2022KR", names: names, tables: tables)?.name == "ISO_2022,locale=ko,version=0")
        #expect(try Converter(named: "HZ-GB-2312", names: names, tables: tables)!.encode("a中b") == Array("~}a~{VP~}b".utf8))
    }
}

/// The direct path of `encode` for tables of 1 to 4 bytes (S2, 2026-11-24) against the full conversion
/// (`encodeUnits`, which always takes it): every converter with such a table, random texts of characters that it maps,
/// mixed with others that it does not (in a table without an extension, each of them is converted alone and the direct
/// path goes on after it, 2026-11-28; else the conversion goes on from the first of them), with and without fallbacks,
/// with each callback.
@Suite struct ConverterDirectEncodeTests {
    @Test func directEncodeGivesWhatTheConversionGives() {
        let names = full.converterNames, tables = full.converterTables
        var state: UInt64 = 2026_11_24
        func next(_ n: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(n))
        }
        var checked = 0, direct = 0
        for name in names.allNames {
            guard var converter = Converter(named: name, names: names, tables: tables), let table = converter.mbcs,
                  [MBCS.output1, MBCS.output2, MBCS.output3, MBCS.output4].contains(table.outputKind) else { continue }
            let mapped = converter.unicodeSet(.roundtrip).ranges.flatMap { $0.lowerBound...min($0.upperBound, $0.lowerBound + 40) }
                .filter { $0 < 0x10000 && Unicode.Scalar($0) != nil }
            guard !mapped.isEmpty else { continue }
            let others: [UInt32] = [0x20AC, 0x4E00, 0xAC00, 0x1F600, 0x10400, 0xFFFD, 0x0301, 0xE000, 0xFEFF, 0x00A0]
            let callbacks: [ConversionCallback] = [.substitute(), .substitute(), .stop, .skip(), .escape(.icu), .escape(.xmlHex), .escape(.java)]
            for fallback in [false, true] {
                converter = converter.with(useFallback: fallback)
                for _ in 0..<60 {
                    converter = converter.with(fromUnicode: callbacks[next(callbacks.count)])
                    var scalars = String.UnicodeScalarView()
                    for _ in 0..<next(16) {
                        let c = next(8) == 0 ? others[next(others.count)] : mapped[next(mapped.count)]
                        scalars.append(Unicode.Scalar(c)!)
                    }
                    let text = String(scalars)
                    let viaEncode = try? converter.encode(text), viaConversion = try? converter.encodeUnits(Array(text.utf16))
                    #expect(viaEncode == viaConversion, "\(name) fallback \(fallback) \(converter.fromUnicodeCallback): \(text.unicodeScalars.map { String($0.value, radix: 16) })")
                    if let (_, end) = table.encodeMapped(text, useFallback: fallback), end > 0 { direct += 1 }
                    checked += 1
                }
            }
        }
        // The direct path is taken for most texts (8 of 9 characters are mapped), so the comparison covers it.
        #expect(checked > 10_000 && direct > checked / 10, "\(checked) texts, \(direct) by the direct path")
    }

    /// The direct encodings of ISO-8859-1, US-ASCII, UTF-16BE and UTF-16LE against the conversion, both ways (the bytes
    /// to decode with a byte left out or put in at times).
    @Test func algorithmicDirectEncodeGivesWhatTheConversionGives() {
        var state: UInt64 = 1124
        func next(_ n: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(n))
        }
        let pool: [UInt32] = [0x41, 0x7A, 0x7F, 0x80, 0xA0, 0xE9, 0xFF, 0x100, 0x20AC, 0xFEFF, 0xFFFD, 0x10000, 0x1F600, 0x10FFFF, 0x0, 0xD7FF, 0xE000]
        var direct = 0
        for converter in [Converter.latin1, .ascii, .utf16BE, .utf16LE] {
            #expect(converter.directEncoding != nil, "\(converter.name)")
            for _ in 0..<3_000 {
                var scalars = String.UnicodeScalarView()
                for _ in 0..<next(10) { scalars.append(Unicode.Scalar(pool[next(pool.count)])!) }
                let text = String(scalars)
                #expect((try? converter.encode(text)) == (try? converter.encodeUnits(Array(text.utf16))), "\(converter.name) \(text.unicodeScalars.map { String($0.value, radix: 16) })")
                if Converter.encode(text, converter.directEncoding!) != nil { direct += 1 }
                if let bytes = try? converter.encodeUnits(Array(text.utf16)) {
                    var changed = bytes
                    if next(3) == 0, !changed.isEmpty { changed.remove(at: next(changed.count)) }
                    if next(4) == 0 { changed.insert(UInt8(next(256)), at: next(changed.count + 1)) }
                    let viaDecode = try? converter.decode(changed)
                    let viaConversion = (try? converter.decodeUnits(changed)).map { String(decoding: $0, as: UTF16.self) }
                    #expect(viaDecode == viaConversion, "\(converter.name) decode \(changed.map { String($0, radix: 16) })")
                }
            }
        }
        #expect(direct > 3_000)
    }

    /// The direct decode of tables of 1 to 4 bytes against the conversion: the bytes of random mapped texts, some with
    /// random bytes in them (illegal and unassigned sequences, characters cut at the end).
    @Test func directDecodeGivesWhatTheConversionGives() {
        let names = full.converterNames, tables = full.converterTables
        var state: UInt64 = 2411
        func next(_ n: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(n))
        }
        var checked = 0, direct = 0
        for name in names.allNames {
            guard let converter = Converter(named: name, names: names, tables: tables), let table = converter.mbcs,
                  [MBCS.output1, MBCS.output2, MBCS.output3, MBCS.output4].contains(table.outputKind) else { continue }
            let mapped = converter.unicodeSet(.roundtrip).ranges.flatMap { $0.lowerBound...min($0.upperBound, $0.lowerBound + 40) }
                .filter { $0 < 0x10000 && Unicode.Scalar($0) != nil }
            guard !mapped.isEmpty else { continue }
            for _ in 0..<40 {
                var scalars = String.UnicodeScalarView()
                for _ in 0..<next(12) { scalars.append(Unicode.Scalar(mapped[next(mapped.count)])!) }
                guard var bytes = try? converter.encode(String(scalars)) else { continue }
                if next(3) == 0 { for _ in 0..<(1 + next(3)) { bytes.insert(UInt8(next(256)), at: next(bytes.count + 1)) } }
                let viaDecode = try? converter.decode(bytes)
                let viaConversion = (try? converter.decodeUnits(bytes)).map { String(decoding: $0, as: UTF16.self) }
                #expect(viaDecode == viaConversion, "\(name): \(bytes.map { String($0, radix: 16) })")
                if table.decodeMapped(bytes) != nil { direct += 1 }
                checked += 1
            }
        }
        #expect(checked > 5_000 && direct > checked / 3, "\(checked) texts, \(direct) by the direct path")
    }
}

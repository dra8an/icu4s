// ICU4C's ccapitst.c (the C API of converters), in Swift. The parts with no counterpart here (buffer sizes,
// preflighting, null arguments, C error codes passed in, safeClone, the converter cache) are left out; the
// row of ccapitst.c in Verification/icu4c-tests.md lists them.

import Foundation
import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterAPITests {
    static let names = LoadedData.full.converterNames
    static let tables = LoadedData.full.converterTables

    func open(_ name: String) -> Converter? { Converter(named: name, names: Self.names, tables: Self.tables) }

    /// ucnv_convertEx as convertExStreaming calls it: at most `chunk` bytes of input at a time, the source converter
    /// and the pivot keeping their state; when all input is used, a flush with no input.
    func convertStreaming(_ bytes: [UInt8], from source: Converter, to target: Converter, chunk: Int)
        -> (bytes: [UInt8], error: ConversionError?, invalid: [UInt8]) {
        var toU = source.toUnicode(), fromU = target.fromUnicode(), out = BytesOutput(), start = 0
        func step(_ input: [UInt8], flush: Bool) -> ConversionError? {
            var pivot = UnicodeOutput()
            // What the source converter gave before an error still goes on to the target.
            let error = toU.convert(input, flush: flush, into: &pivot).error
            let targetError = fromU.convert(pivot.units, flush: flush && error == nil, into: &out).error
            return error ?? targetError
        }
        while start < bytes.count {
            let end = min(bytes.count, start + chunk)
            if let error = step(Array(bytes[start..<end]), flush: false) { return (out.bytes, error, toU.invalidBytes) }
            start = end
        }
        let error = step([], flush: true)
        return (out.bytes, error, toU.invalidBytes)
    }

    // MARK: TestConvert

    @Test func TestConvertOpen() {
        #expect(open("ibm-943") != nil)
        // Names that sort before and after all others, and a name too long for a converter name.
        #expect(open("!") == nil && open("~") == nil)
        #expect(open(Array(repeating: "ibm-943", count: 10).joined(separator: " ")) == nil)
        // An option that ICU4C does not know is left alone.
        #expect(open("ibm-949,Madhu") != nil)
        #expect(Converter(ccsid: 949, names: Self.names, tables: Self.tables) != nil)
        #expect(Converter(ccsid: 1051, names: Self.names, tables: Self.tables) != nil)
        #expect(open("utf8")?.name == "UTF-8")
    }

    /// ucnv_convert from ibm-1363 to ibm-1364: all of the input, up to its NUL (length -1), and none.
    @Test func TestConvertBetween() throws {
        let source: [UInt8] = [0x00, 0x04, 0x05, 0x06, 0xa2, 0xb4, 0x00]
        let from = try #require(open("ibm-1363")), to = try #require(open("ibm-1364"))
        #expect(try to.convert(source, from: from) == [0x00, 0x37, 0x2d, 0x2e, 0x0e, 0x49, 0x62, 0x0f, 0x00])
        #expect(try to.convert(Array(source[1...].prefix { $0 != 0 }), from: from).count == 7)
        #expect(try to.convert([], from: from) == [])
    }

    /// ibm-949: its name, sizes, substitution bytes, CCSID and platform; then ICU4C's uni-text.bin (UTF-16 with a
    /// byte order mark, up to its first NUL) to ibm-949 and back.
    @Test func TestConvertIBM949() throws {
        var converter = try #require(open("ibm-949"))
        #expect(converter.name == "ibm-949_P110-1999")
        #expect(converter.maxCharSize == 2 && converter.minCharSize == 1)
        #expect(converter.substituteChars == [0xAF, 0xFE])
        let saved = converter.substituteChars
        let setSame = converter.settingSubstituteChars(saved)
        #expect(setSame?.substituteChars == saved)
        // ucnv_setSubstChars: no bytes, or more than maxCharSize, is an error that changes nothing.
        let setNone = converter.settingSubstituteChars([]), setThree = converter.settingSubstituteChars(Array("abc".utf8))
        #expect(setNone == nil && setThree == nil && converter.substituteChars == saved)
        converter = setSame ?? converter
        #expect(converter.ccsid(names: Self.names) == 949 && converter.platform == 0)

        let file = [UInt8](try Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/uni-text.bin")))
        let littleEndian = file[0] == 0xFF && file[1] == 0xFE
        #expect(littleEndian || (file[0] == 0xFE && file[1] == 0xFF))
        var text: [UInt16] = []
        for i in stride(from: 2, to: file.count - 1, by: 2) {
            let unit = littleEndian ? UInt16(file[i]) | UInt16(file[i + 1]) << 8 : UInt16(file[i]) << 8 | UInt16(file[i + 1])
            if unit == 0 { break }
            text.append(unit)
        }
        #expect(text.count > 100)
        let bytes = try converter.encodeUnits(text)
        #expect(try converter.decodeUnits(bytes) == text)
        // ucnv_fromUnicode with flush, then ucnv_toUnicode without flush.
        var fromU = converter.fromUnicode(), out = BytesOutput()
        #expect(fromU.convert(text, flush: true, into: &out).error == nil && out.bytes == bytes)
        var toU = converter.toUnicode(), units = UnicodeOutput()
        #expect(toU.convert(out.bytes, flush: false, into: &units).error == nil && units.units == text)
    }

    @Test func TestCCSID() throws {
        for ccsid in [37, 850, 943, 949, 950, 1047, 1252, 1392, 33722] {
            let converter = try #require(Converter(ccsid: ccsid, names: Self.names, tables: Self.tables), "\(ccsid)")
            #expect(converter.ccsid(names: Self.names) == ccsid, "\(ccsid)")
            // gb18030 (1392) is not left out of the platform check by chance: it has no IBM platform.
            if ccsid != 1392 { #expect(converter.platform == 0, "\(ccsid)") }
        }
    }

    // MARK: Aliases

    @Test func TestAlias() {
        let names = Self.names
        for name in Converter.available(names: names, tables: Self.tables) {
            let aliases = names.aliases(of: name)
            guard let alias0 = aliases.first else {
                Issue.record("\(name) has no aliases")
                continue
            }
            if !name.contains("PlatformEndian") && !name.contains("OppositeEndian") { #expect(open(name)?.name == name, "\(name)") }
            for alias in aliases.dropFirst() {
                guard let mapBack = names.aliases(of: alias).first else {
                    Issue.record("\(name) → \(alias): no aliases")
                    continue
                }
                // A different converter only for an ambiguous alias that the other converter has too.
                if mapBack != alias0 { #expect(names.isAmbiguous(alias) && names.aliases(of: mapBack).contains(alias), "\(name) → \(alias) → \(mapBack)") }
            }
        }
        for alias in ["ISO-2022-JP-2", "csISO2022JP2", "Iso-2022jP2", "isO-2022_Jp_2", "iSo--2022,locale=ja,version=2"] {
            if let first = names.aliases(of: alias).first { #expect(first == "ISO_2022,locale=ja,version=2", "\(alias)") }
        }
        for alias in ["utf-8", "utf8", "ibm-1208", "utf_8", "ibm1208", "cp1208"] {
            if let first = names.aliases(of: alias).first { #expect(first == "UTF-8", "\(alias)") }
        }
        for (name, alias) in [("UTF-32BE", "UTF32_BigEndian"), ("UTF-32LE", "UTF32_LittleEndian"), ("UTF-32", "ISO-10646-UCS-4"),
                              ("UTF32_PlatformEndian", "UTF32_PlatformEndian"), ("UTF-32", "ucs-4")] {
            if let first = names.aliases(of: alias).first { #expect(first == name, "\(alias)") }
        }
    }

    @Test func TestDuplicateAlias() {
        let names = Self.names
        #expect(names.standardName(of: "Shift_JIS", standard: "IBM") == "ibm-943" && names.isAmbiguous("Shift_JIS"))
        #expect(names.standardName(of: "ibm-943", standard: "IANA") == "Shift_JIS" && names.isAmbiguous("ibm-943"))
        #expect(names.standardName(of: "ibm-943_P130-2000", standard: "IANA") == nil && !names.isAmbiguous("ibm-943_P130-2000"))
    }

    // MARK: ucnv_convert: the whole output (the C tests check the size that preflighting gives)

    /// bug1: a surrogate pair from gb18030 at each place around the end of ICU4C's pivot buffer of 1024 units.
    @Test func bug1() throws {
        let from = try #require(open("gb18030")), to = try #require(open("us-ascii"))
        for i in (0...4).reversed() {
            var input = [UInt8](repeating: 0x61, count: 1024 + 32)
            input.replaceSubrange((1024 - i)..<(1024 - i + 4), with: [0x90, 0x30, 0x81, 0x30])
            // U+10000 is not in US-ASCII: its substitute 0x1A.
            #expect(try to.convert(input, from: from) == [UInt8](repeating: 0x61, count: 1024 - i) + [0x1A] + [UInt8](repeating: 0x61, count: 28 + i), "\(i)")
        }
    }

    @Test func bug2() throws {
        let digits: [UInt8] = Array("0123456789".utf8)
        #expect(try #require(open("iso-8859-1")).convert(digits, from: try #require(open("us-ascii"))).count == 10)
        let utf8: [UInt8] = Array("0123456".utf8) + [0xef, 0x80, 0x80]
        #expect(try #require(open("UTF-32BE")).convert(utf8, from: try #require(open("UTF-8"))).count == 32)
        let utf32: [UInt8] = Array("012345678".utf8).flatMap { [0, 0, 0, $0] } + [0, 0, 0xf0, 0]
        #expect(try #require(open("UTF-8")).convert(utf32, from: try #require(open("UTF-32BE"))).count == 12)
    }

    /// bug3: US-ASCII to LMBCS, 4096 bytes; 0x08 becomes 0x0F 0x28, two bytes.
    @Test func bug3() throws {
        let from = try #require(open("us-ascii")), to = try #require(open("lmbcs"))
        #expect(try to.convert([UInt8](repeating: 0x61, count: 4096), from: from).count == 4096)
        #expect(try to.convert([UInt8](repeating: 0x08, count: 4096), from: from).count == 8192)
    }

    // MARK: ucnv_convertEx

    @Test func TestConvertEx() throws {
        let utf8: [UInt8] = [0xe4, 0xb8, 0x80, 0xe3, 0x82, 0xa1, 0xef, 0xbd, 0xa1, 0xd0, 0x90]
        let shiftJIS: [UInt8] = [0x88, 0xea, 0x83, 0x40, 0xa1, 0x84, 0x40]
        // shiftJIS[] read as UTF-8: SUB, SUB, 0x40, SUB, SUB, 0x40 in Shift-JIS.
        let errorTarget: [UInt8] = [0xfc, 0xfc, 0xfc, 0xfc, 0x40, 0xfc, 0xfc, 0xfc, 0xfc, 0x40]
        let utf8Converter = try #require(open("UTF-8")), sjis = try #require(open("Shift-JIS"))
        for chunk in [1, 3, 7] {
            let a = convertStreaming(utf8, from: utf8Converter, to: sjis, chunk: chunk)
            #expect(a.error == nil && a.bytes == shiftJIS, "UTF-8 → Shift-JIS \(chunk)")
            let b = convertStreaming(shiftJIS, from: sjis, to: utf8Converter, chunk: chunk)
            #expect(b.error == nil && b.bytes == utf8, "Shift-JIS → UTF-8 \(chunk)")
            let c = convertStreaming(shiftJIS, from: utf8Converter, to: sjis, chunk: chunk)
            #expect(c.error == nil && c.bytes == errorTarget, "shiftJIS[] UTF-8 → Shift-JIS \(chunk)")
        }
        // NUL-terminated source: up to the NUL.
        #expect(try sjis.convert(utf8, from: utf8Converter) == shiftJIS)
    }

    /// Some character of the converter (the middle one of its round-trip set), in UTF-8, and its bytes from the
    /// first state and from the state after it (getTestChar).
    func testChar(_ converter: Converter) -> (utf8: [UInt8], char0: [UInt8], char1: [UInt8]) {
        let set = converter.unicodeSet()
        var index = set.ranges.reduce(0) { $0 + Int($1.upperBound - $1.lowerBound) + 1 } / 2, c: UInt32 = 0
        for range in set.ranges {
            let size = Int(range.upperBound - range.lowerBound) + 1
            if index < size { c = range.lowerBound + UInt32(index); break }
            index -= size
        }
        let scalar = Unicode.Scalar(c)!
        var fromU = converter.fromUnicode(), out = BytesOutput()
        let units = Array(String(Character(scalar)).utf16)
        _ = fromU.convert(units, flush: false, into: &out)
        let char0 = out.bytes
        out = BytesOutput()
        _ = fromU.convert(units, flush: false, into: &out)
        return (Array(String(Character(scalar)).utf8), char0, out.bytes)
    }

    static let badUTF8: [[UInt8]] = [
        [0x80], [0xd0], [0xe0], [0xe1], [0xed], [0xee], [0xf0], [0xf1], [0xf4], [0xf8], [0xfc],
        [0xe0, 0x80], [0xe0, 0xa0], [0xe1, 0x80], [0xed, 0x80], [0xed, 0xa0], [0xee, 0x80], [0xf0, 0x80], [0xf0, 0x90], [0xf1, 0x80],
        [0xf4, 0x80], [0xf4, 0x90], [0xf8, 0x80], [0xfc, 0x80],
        [0xf0, 0x80, 0x80], [0xf0, 0x90, 0x80], [0xf1, 0x80, 0x80], [0xf4, 0x80, 0x80], [0xf4, 0x90, 0x80], [0xf8, 0x80, 0x80], [0xfc, 0x80, 0x80],
        [0xf8, 0x80, 0x80, 0x80], [0xfc, 0x80, 0x80, 0x80], [0xfc, 0x80, 0x80, 0x80, 0x80],
        [0xc0, 0x80], [0xe0, 0x80, 0x80], [0xed, 0xa0, 0x80], [0xf0, 0x80, 0x80, 0x80], [0xf4, 0x90, 0x80, 0x80],
        [0xf8, 0x80, 0x80, 0x80, 0x80], [0xfc, 0x80, 0x80, 0x80, 0x80, 0x80], [0xfe], [0xff],
    ]

    /// isOneTruncatedUTF8: the bytes start one well-formed UTF-8 character and end before it does.
    func isOneTruncated(_ s: [UInt8]) -> Bool {
        guard let lead = s.first, (0xc2...0xf4).contains(lead) else { return false }
        let count = lead >= 0xf0 ? 3 : lead >= 0xe0 ? 2 : 1
        guard s.count <= count else { return false }
        var length = 1
        while length < s.count {
            let byte = s[length]
            let range: ClosedRange<UInt8> = length > 1 ? 0x80...0xbf : lead == 0xe0 ? 0xa0...0xbf : lead == 0xed ? 0x80...0x9f
                : lead == 0xf0 ? 0x90...0xbf : lead == 0xf4 ? 0x80...0x8f : 0x80...0xbf
            guard range.contains(byte) else { break }
            length += 1
        }
        return length == s.count
    }

    @Test func TestConvertExFromUTF8() throws {
        for name in ["windows-1252", "shift-jis", "us-ascii", "iso-8859-1", "utf-8"] {
            let converter = try #require(open(name))
            let (char, char0, char1) = testChar(converter)
            // Truncated sequences: with the stop callback, U_TRUNCATED_CHAR_FOUND and the sequence as invalid bytes.
            var stopping = try #require(open("UTF-8"))
            stopping = stopping.with(toUnicode: .stop)
            var truncated = 0
            for bad in Self.badUTF8 where isOneTruncated(bad) {
                truncated += 1
                let result = convertStreaming(char + bad, from: stopping, to: converter, chunk: 1000)
                #expect(result.error == .truncatedCharacter && result.invalid == bad && result.bytes == char0, "\(name) \(bad)")
            }
            #expect(truncated == 18)
            // Bad sequences with the skip callback: each is left out.
            var skipping = try #require(open("UTF-8"))
            skipping = skipping.with(toUnicode: .skip())
            let input = char + Self.badUTF8.flatMap { $0 + char }
            let expected = char0 + Self.badUTF8.flatMap { _ in char1 }
            for chunk in [1, 3, 7] {
                let result = convertStreaming(input, from: skipping, to: converter, chunk: chunk)
                #expect(result.error == nil && result.bytes == expected, "\(name) \(chunk)")
            }
        }
    }

    /// UTF-8 C5 F0 with the substitute callback is two U+FFFD; to UTF-8 they are written, to the others they are
    /// decimal character references.
    @Test func TestConvertExFromUTF8_C5F0() throws {
        let utf8 = try #require(open("UTF-8"))
        for name in ["windows-1251", "shift-jis", "us-ascii", "iso-8859-1", "utf-8"] {
            var converter = try #require(open(name))
            converter = converter.with(fromUnicode: .escape(.xmlDecimal))
            let expected = name == "utf-8" ? [0xef, 0xbf, 0xbd, 0xef, 0xbf, 0xbd] : Array("&#65533;&#65533;".utf8)
            #expect(try converter.convert([0xC5, 0xF0], from: utf8) == expected, "\(name)")
        }
    }

    // MARK: Names

    @Test func ListNames() {
        let names = Self.names
        #expect(!names.allNames.isEmpty && !names.allNames.contains(""))
        let utf8 = names.aliases(of: "utf-8")
        #expect(utf8.first == "UTF-8" && utf8.allSatisfy { $0.utf8.count <= 20 })
    }

    @Test func TestCompareNames() {
        func check(_ relation: Int, _ list: [String]) {
            for (a, b) in zip(list, list.dropFirst()) { #expect(Converter.compareNames(a, b).signum() == relation, "\(a) \(b)") }
        }
        check(0, ["UTF-8", "utf_8", "u*T@f08", "Utf 8"])
        check(0, ["ibm-37", "IBM037", "i-B-m  00037", "ibm-0037", "IBM00037"])
        check(-1, ["macos-0_1-10.2", "macos-1-10.0.2", "macos-1-10.2"])
        check(-1, ["UTF-0008", "utf$080", "u*T@f0800", "Utf 0000000009"])
    }

    @Test func TestGetName() {
        for (name, expected) in [("Unicode", "UTF-16"), ("UnicodeBigUnmarked", "UTF-16BE"), ("UnicodeBig", "UTF-16BE,version=1"),
                                 ("UnicodeLittleUnmarked", "UTF-16LE"), ("UnicodeLittle", "UTF-16LE,version=1"), ("x-UTF-16LE-BOM", "UTF-16LE,version=1")] {
            #expect(open(name)?.name == expected, "\(name)")
        }
    }

    /// TestJ1968: names longer than a converter name can be (60 bytes) do not open, nor names that are not there.
    @Test func TestJ1968() {
        let long = "My really really really really really really really really really really really"
            + " really really really really really really really really really really really"
            + " really really really really really really really really long converter name"
        var bytes = Array(long.utf8)
        func opens(_ b: [UInt8]) -> Bool { open(String(decoding: b.prefix { $0 != 0 }, as: UTF8.self)) != nil }
        #expect(!opens(Array(bytes.prefix(61))) && !opens(Array(bytes.prefix(60))) && !opens(Array(bytes.prefix(59))))
        #expect(!opens(bytes))
        bytes[60] = 0x2C
        #expect(!opens(bytes))
        bytes[59] = 0x2C
        #expect(!opens(bytes))
        bytes.replaceSubrange(60..<67, with: Array("locale=".utf8))
        #expect(!opens(bytes))
        bytes[60] = 0
        #expect(!opens(bytes))
        bytes[59] = 0x20
        #expect(!opens(bytes))
        bytes[59] = 0
        #expect(!opens(bytes))
    }

    // MARK: Sizes, algorithmic conversion, substitution

    /// "ISO-2022" (3) is left out: ICU4C builds without the generic ISO-2022 converter and does not open it either.
    @Test func TestLMBCSMaxChar() throws {
        let cases: [(Int, String)] = [
            (1, "US-ASCII"), (1, "ISO-8859-1"), (2, "UTF-16"), (2, "UTF-16BE"), (3, "UTF-8"), (3, "CESU-8"), (3, "SCSU"), (4, "UTF-32"),
            (4, "UTF-7"), (4, "IMAP-mailbox-name"), (4, "BOCU-1"), (1, "windows-1256"), (2, "Shift-JIS"), (2, "ibm-16684"), (3, "ibm-930"),
            (3, "ibm-1390"), (4, "@test3"), (16, "@test4"), (4, "ISCII"), (4, "HZ"), (8, "ISO-2022-KR"), (6, "ISO-2022-JP"),
            (8, "ISO-2022-CN"), (3, "LMBCS-1"), (3, "LMBCS-2"), (3, "LMBCS-3"), (3, "LMBCS-4"), (3, "LMBCS-5"), (3, "LMBCS-6"), (3, "LMBCS-8"),
            (3, "LMBCS-11"), (3, "LMBCS-16"), (3, "LMBCS-17"), (3, "LMBCS-18"), (3, "LMBCS-19"),
        ]
        for (size, name) in cases {
            let converter = try #require(ConverterCTests.converter(name), "\(name)")
            #expect(converter.maxCharSize == size, "\(name)")
        }
    }

    /// ucnv_fromAlgorithmic and ucnv_toAlgorithmic: a conversion with UTF-8, UTF-16 or UTF-32 on one side.
    @Test func TestConvertAlgorithmic() throws {
        let utf8: [UInt8] = [0xe4, 0xb8, 0x80, 0xe3, 0x82, 0xa1, 0xef, 0xbd, 0xa1, 0xd0, 0x90]
        let shiftJIS: [UInt8] = [0x88, 0xea, 0x83, 0x40, 0xa1, 0x84, 0x40]
        let sjis = try #require(open("Shift-JIS"))
        #expect(try sjis.convert(utf8, from: .utf8) == shiftJIS)
        #expect(try Converter.utf8.convert(shiftJIS, from: sjis) == utf8)
        #expect(try Converter.utf8.convert([], from: sjis) == [])
        // A byte order mark and no text.
        #expect(try sjis.convert([0xfe, 0xff], from: .utf16) == [])
        #expect(try sjis.convert([0xff, 0xfe, 0, 0], from: .utf32) == [])
    }

    @Test func TestSubstString() throws {
        // UTF-16 and UTF-32 write their byte order mark before the substitute of a lone surrogate.
        let utf16 = try Converter.utf16.encodeUnits([0xd900])
        #expect(utf16.count == 4 && Converter.detectUnicodeSignature(utf16) != nil)
        let utf32 = try Converter.utf32.encodeUnits([0xd900])
        #expect(utf32.count == 8 && Converter.detectUnicodeSignature(utf32) != nil)
        // A stateless converter keeps the bytes; a stateful one the text, and then has no substitution bytes.
        let latin1 = try #require(open("ISO-8859-1"))
        let setLatin1 = latin1.settingSubstituteString("abcde")
        #expect(setLatin1?.substituteChars == Array("abcde".utf8))
        let hz = try #require(open("HZ"))
        let setHZ = hz.settingSubstituteString("abcde")
        #expect(setHZ?.substituteChars == [])
    }

    @Test func TestUTFBOM() throws {
        let cases: [(String, [UInt8])] = [
            ("UTF-16", [0xff, 0xfe, 0x61, 0]), ("UTF-16,version=1", [0xff, 0xfe, 0x61, 0]), ("UTF-16BE", [0, 0x61]),
            ("UnicodeBig", [0xfe, 0xff, 0, 0x61]), ("UTF-16LE", [0x61, 0]), ("UnicodeLittle", [0xff, 0xfe, 0x61, 0]),
        ]
        for (name, expected) in cases { #expect(try #require(open(name)).encodeUnits([0x61]) == expected, "\(name)") }
    }

    /// testSwap: a converter with ",swaplfnl" writes and reads EBCDIC LF and NL the other way round, if it swaps.
    @Test func TestEBCDICSwapLFNL() throws {
        let text: [UInt16] = [0x61, 0xd, 0x62, 0xa, 0x4e00, 0x3000, 0xfffd, 0xa, 0x20, 0x85, 0xff5e, 0x7a]
        for (name, swaps) in [("ibm-37", true), ("ibm-1047", true), ("ibm-1140", true), ("ibm-930", true), ("iso-8859-3", false)] {
            let normal = try #require(open(name)), swapped = try #require(open(name + ",swaplfnl"))
            #expect(swapped.name.contains(",swaplfnl") == swaps, "\(name)")
            let a = try normal.encodeUnits(text), b = try swapped.encodeUnits(text)
            #expect(a.map { swaps && $0 == 0x15 ? 0x25 : swaps && $0 == 0x25 ? 0x15 : $0 } == b, "\(name)")
            let u = try normal.decodeUnits(a), v = try swapped.decodeUnits(a)
            #expect(u.map { swaps && $0 == 0xa ? 0x85 : swaps && $0 == 0x85 ? 0xa : $0 } == v, "\(name)")
        }
    }

    // MARK: Clones

    /// TestConvertClone: here a converter and a conversion are values, so a copy is a clone. Each converter, copied:
    /// "XYZ" to bytes, ESC $ B to Unicode without error, and the first character of the bytes is "X". Also: a copy
    /// of a conversion in the middle of its input goes on as the original does.
    @Test func TestConvertClone() throws {
        for name in ["ibm-1047", "ISO_2022,locale=zh,version=1", "SCSU", "HZ", "lmbcs", "ISCII,version=0", "ISO_2022,locale=kr,version=1",
                     "ISO_2022,locale=jp,version=2", "BOCU-1", "UTF-7", "IMAP-mailbox-name", "ibm-1047-s390"] {
            let original = try #require(open(name), "\(name)")
            let clone = original
            let bytes = try clone.encodeUnits([0x58, 0x59, 0x5a])
            #expect((try? clone.decodeUnits([0x1b, 0x24, 0x42])) != nil, "\(name)")
            var conversion = clone.toUnicode(), position = 0
            #expect(conversion.nextCodePoint(bytes, &position).0 == 0x58, "\(name)")

            // A copy in the middle.
            let text: [UInt16] = Array("aä€ 中文 \u{10000}z".utf16)
            var fromU = original.fromUnicode(), first = BytesOutput()
            _ = fromU.convert(Array(text.prefix(4)), flush: false, into: &first)
            var copy = fromU, second = first
            _ = fromU.convert(Array(text.dropFirst(4)), flush: true, into: &first)
            _ = copy.convert(Array(text.dropFirst(4)), flush: true, into: &second)
            #expect(first.bytes == second.bytes, "\(name)")
        }
    }
}


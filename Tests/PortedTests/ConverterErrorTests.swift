// ICU4C's ncnvtst.c (errors, surrogates, flushing, reset), in Swift: the cases of its helpers, taken out by
// Verification/c_ncnvtst_cases.py (Tests/Golden/c-ncnvtst-cases.tsv).
//   convertFromU / convertToU ("single"): one call, with or without flush; the status must be the expected one.
//   testConvertFromU / testConvertToU ("sizes"), run by TestWithBufferSize with input and output buffers of 999 or 1:
//   from Unicode, all at once without flush (with offsets), all at once with flush, in pieces of one flushed at the
//   end; to Unicode, all at once with flush (with offsets), all at once without flush, in pieces of one never flushed.
//   The toUnicode helpers compare the expected units with a buffer filled with U+FFFE first.

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterErrorTests {
    static let cases: [[String]] = golden("c-ncnvtst-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    /// A run: input pieces (0: all at once), and whether the last piece flushes.
    func run(_ converter: Converter, _ kind: String, _ input: String, pieces: Int, flushAtEnd: Bool) -> (output: [UInt32], offsets: [Int32], error: ConversionError?) {
        if kind == "fromUnicode" {
            let source = ConverterCTests.hex(input, width: 4).map(UInt16.init)
            var conversion = converter.fromUnicode(), out = BytesOutput(), start = 0, error: ConversionError?
            repeat {
                let end = pieces == 0 ? source.count : min(source.count, start + pieces)
                error = conversion.convert(Array(source[start..<end]), flush: flushAtEnd && end == source.count, into: &out).error
                start = end
            } while start < source.count && error == nil
            return (out.bytes.map(UInt32.init), out.offsets, error)
        }
        let source = ConverterCTests.hex(input, width: 2).map(UInt8.init)
        var conversion = converter.toUnicode(), out = UnicodeOutput(), start = 0, error: ConversionError?
        repeat {
            let end = pieces == 0 ? source.count : min(source.count, start + pieces)
            error = conversion.convert(Array(source[start..<end]), flush: flushAtEnd && end == source.count, into: &out).error
            start = end
        } while start < source.count && error == nil
        return (out.units.map(UInt32.init), out.offsets, error)
    }

    @Test func ncnvtstHelpers() {
        let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
        var wrong: [String] = []
        for fields in ConverterErrorTests.cases {
            let (function, helper, kind, codepage) = (fields[0], fields[1], fields[2], fields[3])
            guard var converter = Converter(named: codepage, names: names, tables: tables) else {
                wrong.append("\(function) \(codepage): no converter")
                continue
            }
            let width = kind == "fromUnicode" ? 2 : 4
            let expected = ConverterCTests.hex(fields[5], width: width)
            let offsets = fields[6].isEmpty ? nil : fields[6].split(separator: ",").map { Int32($0)! }
            func check(_ result: (output: [UInt32], offsets: [Int32], error: ConversionError?), _ label: String, offsetsToo: Bool) {
                var problems: [String] = []
                // To Unicode: as many units as expected, from a buffer filled with U+FFFE first.
                let output = kind == "toUnicode" ? Array((result.output + [UInt32](repeating: 0xFFFE, count: max(0, expected.count - result.output.count))).prefix(expected.count)) : result.output
                if output != expected { problems.append("output \(result.output.map { String($0, radix: 16) })") }
                if offsetsToo, let offsets, result.offsets != Array(offsets.prefix(result.offsets.count)) { problems.append("offsets \(result.offsets)") }
                if !problems.isEmpty { wrong.append("\(function) \(kind) \(codepage) \(label): \(problems.joined(separator: ", "))") }
            }
            if helper == "single" {
                let result = run(converter, kind, fields[4], pieces: 0, flushAtEnd: fields[7] == "1")
                check(result, "single", offsetsToo: true)
                // The status: an error, or for an ambiguous alias the warning of ucnv_open.
                let status = fields[8] == "ambiguous" ? (names.isAmbiguousToOpen(codepage) ? "ambiguous" : "not ambiguous") : result.error.map { conversionErrorNames[$0]! } ?? ""
                if result.error == nil && fields[8] == "ambiguous" ? status != "ambiguous" : status != fields[8] {
                    wrong.append("\(function) \(kind) \(codepage): status \(status), not \(fields[8])")
                }
            } else {
                let callback = conversionCallback(fields[7])
                if kind == "fromUnicode" { converter = converter.with(fromUnicode: callback) } else { converter = converter.with(toUnicode: callback) }
                let runs: [(Int, Bool, Bool, String)] = kind == "fromUnicode"
                    ? [(0, false, true, "all at once"), (0, true, false, "all at once, flush"), (1, true, false, "pieces of one")]
                    : [(0, true, true, "all at once"), (0, false, false, "all at once, no flush"), (1, false, false, "pieces of one")]
                for (pieces, flush, offsetsToo, label) in runs {
                    let result = run(converter, kind, fields[4], pieces: pieces, flushAtEnd: flush)
                    check(result, label, offsetsToo: offsetsToo)
                    if let error = result.error { wrong.append("\(function) \(kind) \(codepage) \(label): error \(error)") }
                }
            }
        }
        #expect(wrong == [])
        #expect(ConverterErrorTests.cases.count == 113)
    }

    func open(_ name: String) -> Converter? { Converter(named: name, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables) }

    @Test func TestGetNextErrorBehaviour() throws {
        // ibm-424: 0x70 is unassigned; getNextUChar gives U_INVALID_CHAR_FOUND or U+FFFD.
        var conversion = try #require(open("ibm-424")).toUnicode(), position = 0
        let (c, error) = conversion.nextCodePoint([0x70], &position)
        #expect(error == .invalidCharacter || c == 0xFFFD)
    }

    @Test func TestAvailableConverters() {
        let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
        for name in Converter.available(names: names, tables: tables) { #expect(open(name) != nil, "\(name)") }
    }

    /// Bytes that start a character and end there: with flush off, no error and no output; then no input with flush,
    /// or the bytes with flush: U_TRUNCATED_CHAR_FOUND and no output.
    @Test func TestTruncated() throws {
        let cases: [(String, [UInt8])] = [
            ("IMAP-mailbox-name", [0x26]), ("IMAP-mailbox-name", [0x26, 0x42]), ("IMAP-mailbox-name", [0x26, 0x42, 0x42]),
            ("IMAP-mailbox-name", [0x26, 0x41, 0x41]), ("UTF-7", [0x2b, 0x42]), ("UTF-8", [0xd1]), ("UTF-16BE", [0x4e]), ("UTF-16LE", [0x4e]),
            ("UTF-16", [0x4e]), ("UTF-16", [0xff]), ("UTF-16", [0xfe, 0xff, 0x4e]), ("UTF-32BE", [0, 0, 0x4e]), ("UTF-32LE", [0x4e]),
            ("UTF-32", [0, 0, 0x4e]), ("UTF-32", [0xff]), ("UTF-32", [0, 0, 0xfe, 0xff, 0]), ("SCSU", [0x0e, 0x4e]), ("BOCU-1", [0xd5]),
            ("Shift-JIS", [0xe0]), ("ibm-939", [0x0e, 0x41]),
        ]
        for (name, bytes) in cases {
            var converter = try #require(open(name))
            converter = converter.with(toUnicode: .stop)
            var conversion = converter.toUnicode(), out = UnicodeOutput()
            let first = conversion.convert(bytes, flush: false, into: &out)
            #expect(first.error == nil && first.consumed == bytes.count && out.units.isEmpty, "\(name) \(bytes) 1a")
            let second = conversion.convert([], flush: true, into: &out)
            #expect(second.error == .truncatedCharacter && out.units.isEmpty, "\(name) \(bytes) 1b")
            conversion.reset()
            let third = conversion.convert(bytes, flush: true, into: &out)
            #expect(third.error == .truncatedCharacter && third.consumed == bytes.count && out.units.isEmpty, "\(name) \(bytes) 2")
        }
    }

    /// ISO-2022-CN-CNS with the escape callback on input that once made ICU4C crash: it must convert.
    @Test func TestISO2022Crash() throws {
        var converter = try #require(open("ISO_2022,locale=zh,version=2"))
        converter = converter.with(toUnicode: .escape(.icu))
        let text: [UInt8] = [0x6d, 0x1b, 0x24, 0x29, 0x45, 0x65, 0x6c, 0x3a, 0x6c, 0x2e, 0x27, 0x41, 0x41, 0x0e, 0x41, 0x6c]
        #expect((try? converter.decodeUnits(text)) != nil)
    }

    /// Every code point, in chunks as the C test makes them (999 bytes at most), to UTF-8 or UTF-32 and back.
    func regression(_ name: String, maxBytesPerChar: Int, encode: (UInt32) -> [UInt8]) throws {
        let converter = try #require(open(name))
        var c: UInt32 = 0
        while c <= 0x10FFFF {
            var units: [UInt16] = [], bytes: [UInt8] = []
            while c <= 0x10FFFF && units.count < 999 / 2 - 2 && bytes.count < 999 - maxBytesPerChar {
                if c == 0xD800 { c = 0xE000 }
                units += c > 0xFFFF ? [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))] : [UInt16(c)]
                bytes += encode(c)
                c += 1
            }
            #expect(try converter.encodeUnits(units) == bytes, "\(name) from Unicode before U+\(String(c, radix: 16))")
            #expect(try converter.decodeUnits(bytes) == units, "\(name) to Unicode before U+\(String(c, radix: 16))")
        }
    }

    /// Input that stops in the middle of a character, then goes on.
    func split(_ name: String, _ bytes: [UInt8], at cut: Int, _ expected: [UInt16]) throws {
        let converter = try #require(open(name))
        var conversion = converter.toUnicode(), out = UnicodeOutput()
        let first = conversion.convert(Array(bytes[..<cut]), flush: false, into: &out)
        let second = conversion.convert(Array(bytes[cut...]), flush: true, into: &out)
        #expect(first.consumed == cut && second.consumed == bytes.count - cut && first.error == nil && second.error == nil && out.units == expected, "\(name)")
    }

    @Test func TestRegressionUTF8() throws {
        try regression("UTF8", maxBytesPerChar: 4) { Array(String(Character(Unicode.Scalar($0)!)).utf8) }
        try split("UTF-8", [0xCC, 0x81, 0xCC, 0x80], at: 3, [0x0301, 0x0300])
    }

    @Test func TestRegressionUTF32() throws {
        // UTF32_PlatformEndian: little-endian on Apple's platforms.
        try regression("UTF32_PlatformEndian", maxBytesPerChar: 4) { [UInt8($0 & 0xff), UInt8($0 >> 8 & 0xff), UInt8($0 >> 16 & 0xff), UInt8($0 >> 24)] }
        try split("UTF-32BE", [0, 0, 0, 0x31, 0, 0, 0, 0x30], at: 5, [0x0031, 0x0030])
        try split("UTF-32LE", [0x31, 0, 0, 0, 0x30, 0, 0, 0], at: 5, [0x0031, 0x0030])
    }

    @Test func TestUnicodeSet() throws {
        let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
        func contains(_ set: ConverterUnicodeSet, _ range: ClosedRange<UInt32>) -> Bool {
            set.ranges.contains { $0.lowerBound <= range.lowerBound && range.upperBound <= $0.upperBound }
        }
        // Every available converter has a set that is not empty.
        for name in Converter.available(names: names, tables: tables) { #expect(!(open(name)!.unicodeSet().ranges.isEmpty), "\(name)") }
        for name in ["UTF-7", "UTF-8", "UTF-16", "UTF-16BE", "UTF-16LE", "UTF-32", "UTF-32BE", "UTF-32LE", "SCSU", "BOCU-1", "CESU-8", "gb18030", "IMAP-mailbox-name"] {
            let set = try #require(open(name)).unicodeSet()
            #expect(contains(set, 0...0xd7ff) && contains(set, 0xe000...0x10ffff), "\(name)")
        }
        for name in ["LMBCS-1", "LMBCS-2", "LMBCS-3", "LMBCS-4", "LMBCS-5", "LMBCS-6", "LMBCS-8", "LMBCS-11", "LMBCS-16", "LMBCS-17", "LMBCS-18", "LMBCS-19"] {
            let set = try #require(open(name)).unicodeSet()
            #expect(contains(set, 0...0xf5ff) && contains(set, 0xf700...0x10ffff), "\(name)")
        }
        let ranges: [(String, ClosedRange<UInt32>, ClosedRange<UInt32>?, ClosedRange<UInt32>)] = [
            ("US-ASCII", 0...0x7f, nil, 0x80...0x10ffff), ("ibm-367", 0...0x7f, nil, 0x80...0x10ffff), ("ISO-8859-1", 0...0x7f, nil, 0x100...0x10ffff),
            ("UTF-8", 0...0xd7ff, 0xe000...0x10ffff, 0xd800...0xdfff), ("windows-1251", 0...0x7f, 0x410...0x44f, 0x3000...0xd7ff),
            ("shift-jis", 0x3041...0x3093, 0x30a1...0x30f3, 0x900...0x1cff),
        ]
        for (name, first, second, outside) in ranges {
            let set = try #require(open(name)).unicodeSet()
            #expect(contains(set, first) && (second.map { contains(set, $0) } ?? true), "\(name)")
            #expect(!set.ranges.contains { $0.overlaps(outside) }, "\(name)")
        }
    }
}


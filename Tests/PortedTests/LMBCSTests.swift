// ICU4C's TestLMBCS of nucnvtst.c, in Swift. Not here: its calls with a source limit before the source or a full
// target buffer, which the library's API cannot express (arrays in, arrays out).

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct LMBCSTests {
    let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
    func open(_ name: String) -> Converter? { Converter(named: name, names: names, tables: tables) }

    static let lmbcs: [UInt8] = [0x61, 0x01, 0x29, 0x81, 0xA0, 0x0F, 0x27, 0x0F, 0x91, 0x14, 0x0a, 0x74, 0x14, 0xF6, 0x02,
                                 0x14, 0xd8, 0x4d, 0x14, 0xdc, 0x56, 0x10, 0x88, 0xA0]
    static let unicode32: [UInt32] = [0x61, 0x2013, 0xFC, 0xE1, 0x07, 0x91, 0x0a74, 0x0200, 0x23456, 0x5516]
    static let unicode: [UInt16] = [0x0061, 0x2013, 0x00FC, 0x00E1, 0x0007, 0x0091, 0x0a74, 0x0200, 0xD84D, 0xDC56, 0x5516]
    static let offsets32 = [0, 1, 3, 4, 5, 7, 9, 12, 15, 21, 24]
    static let offsets: [Int32] = [0, 1, 3, 4, 5, 7, 9, 12, 15, 18, 21, 24]

    @Test func namesAndSubstitution() throws {
        let one = try #require(open("LMBCS-1")), two = try #require(open("LMBCS-2"))
        #expect(one.name == "LMBCS-1" && two.name == "LMBCS-2")
        #expect(one.substituteChars == [0x3F])
        var changed = two
        changed = changed.with(substitute: [0x7F])
        #expect(changed.substituteChars == [0x7F])
    }

    @Test func toUnicodeWithOffsets() throws {
        // "lmbcs" is the generic name of LMBCS-1.
        let converter = try #require(open("lmbcs"))
        var conversion = converter.toUnicode(), out = UnicodeOutput()
        #expect(conversion.convert(LMBCSTests.lmbcs, flush: true, into: &out).error == nil)
        #expect(out.units == LMBCSTests.unicode)
        #expect(out.offsets == Array(LMBCSTests.offsets.dropLast()))
    }

    @Test func nextUChar() throws {
        // getNextUChar with a source limit at the end of each character.
        let converter = try #require(open("LMBCS-1"))
        var conversion = converter.toUnicode()
        for (index, expected) in LMBCSTests.unicode32.enumerated() {
            let start = LMBCSTests.offsets32[index], end = LMBCSTests.offsets32[index + 1]
            var position = 0
            let (c, error) = conversion.nextCodePoint(Array(LMBCSTests.lmbcs[start..<end]), &position)
            #expect(error == nil && c == expected && position == end - start, "\(index)")
        }
    }

    @Test func localesAndGroups() throws {
        let he = try #require(open("LMBCS-16,locale=he")), jp = try #require(open("LMBCS-16,locale=ja_JP")), us = try #require(open("LMBCS-1,locale=us_EN"))
        // U+0192 latin small letter f with hook.
        #expect(Array(try he.encodeUnits([0x0192]).prefix(2)) == [0x03, 0x83])
        #expect(try us.encodeUnits([0x0192]).first == 0x9F)
        // 0xAE: halfwidth katakana small yo, in LMBCS-16 and in LMBCS-1.
        #expect(try jp.decodeUnits([0xAE]) == [0xFF6E])
        #expect(try us.encodeUnits([0xFF6E]) == [0x10, 0x10, 0xAE])
        #expect(try us.decodeUnits([0x10, 0x10, 0xAE]) == [0xFF6E])
        #expect(try jp.encodeUnits([0xFF6E]) == [0xAE])
    }

    @Test func oneByteAtATime() throws {
        // toUnicode with one byte in each call: each code point comes out when its last byte is in.
        let converter = try #require(open("LMBCS-1"))
        var conversion = converter.toUnicode(), out = UnicodeOutput(), count = 0
        for (index, byte) in LMBCSTests.lmbcs.enumerated() {
            #expect(conversion.convert([byte], flush: false, into: &out).error == nil)
            if Int32(index + 1) == LMBCSTests.offsets[count + 1] {
                #expect(out.units.first == LMBCSTests.unicode[count], "\(count)")
                out = UnicodeOutput()
                count += 1
            }
        }
        #expect(count == LMBCSTests.unicode.count)
    }

    @Test func emptyInputAndSurrogates() throws {
        var converter = try #require(open("LMBCS-1"))
        var conversion = converter.toUnicode(), out = UnicodeOutput()
        #expect(conversion.convert([], flush: false, into: &out).error == nil && out.units.isEmpty)
        var position = 0
        let (c, error) = conversion.nextCodePoint([], &position)
        #expect(c == nil && error == nil)  // U_INDEX_OUTOFBOUNDS_ERROR
        converter = converter.with(toUnicode: .stop)
        func run(_ bytes: [UInt8]) -> ([UInt16], ConversionError?, Int) {
            var conversion = converter.toUnicode(), out = UnicodeOutput()
            let (error, consumed) = conversion.convert(bytes, flush: true, into: &out)
            return (out.units, error, consumed)
        }
        // A lead surrogate in the Unicode group, then: a cut-off one, nothing, a whole other one, a cut-off other one,
        // a control, a cut-off control.
        var (units, err, consumed) = run([0x14, 0xD8, 0x01, 0x14, 0xDC])
        #expect(units == [0xD801] && err == .truncatedCharacter && consumed == 5)
        (units, err, consumed) = run([0x14, 0xD8, 0x01])
        #expect(units == [0xD801] && err == nil && consumed == 3)
        (units, err, consumed) = run([0x14, 0xD8, 0x01, 0x14, 0xC9, 0xD0])
        #expect(units == [0xD801, 0xC9D0] && err == nil && consumed == 6)
        (units, err, consumed) = run([0x14, 0xD8, 0x01, 0x14, 0xC9])
        #expect(units == [0xD801] && err == .truncatedCharacter && consumed == 5)
        (units, err, consumed) = run([0x14, 0xD8, 0x01, 0x0F, 0x3B])
        #expect(units == [0xD801, 0x1B] && err == nil && consumed == 5)
        (units, err, consumed) = run([0x14, 0xD8, 0x01, 0x0F])
        #expect(units == [0xD801] && err == .truncatedCharacter && consumed == 4)
    }
}

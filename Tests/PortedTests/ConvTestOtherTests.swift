// ICU4C's intltest/convtest.cpp, the tests that do not read conversion.txt: TestGetUnicodeSet2,
// TestDefaultIgnorableCallback, TestUTF8ToUTF8Overflow and TestUTF8ToUTF8Streaming.

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConvTestOtherTests {
    func open(_ name: String) -> Converter? {
        Converter(named: name, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables)
    }

    /// ucnv_getUnicodeSet against what converts: all of the BMP (as in ICU4C's quick mode; the sets of all converters
    /// are compared with ICU4C's in Scripts/verify-icu4c.sh) through each converter, with a callback that takes each
    /// code point it sees out of the expected set. Here that callback is the stop callback that also sees the default
    /// ignorables, run again after each stop.
    @Test func TestGetUnicodeSet2() throws {
        // Low BMP, trail surrogates, lead surrogates (so that no pair forms), high BMP.
        let text: [UInt16] = Array(0...0xD7FF) + Array(0xDC00...0xDFFF) + Array(0xD800...0xDBFF) + Array(0xE000...0xFFFF)
        for name in ["UTF-8", "UTF-7", "UTF-16", "US-ASCII", "ISO-8859-1", "windows-1252", "Shift-JIS", "ibm-1390", "ibm-16684", "HZ",
                     "ISO-2022-JP", "JIS7", "ISO-2022-CN", "ISO-2022-CN-EXT", "LMBCS"] {
            var converter = try #require(open(name), "\(name)")
            converter = converter.with(fromUnicode: .stop)
            for kind in [UnicodeSetKind.roundtrip, .roundtripAndFallback] {
                if kind == .roundtripAndFallback { converter = converter.with(useFallback: true) }
                var expected = [Bool](repeating: true, count: 0x10000)
                var conversion = converter.fromUnicode(), out = BytesOutput()
                conversion.callbackSeesDefaultIgnorables = true
                // In pieces, so that going on after a stop copies little.
                var start = 0
                while start < text.count {
                    // A piece does not end with a lead surrogate: ICU4C's test gives all of the input in one call, and
                    // HZ reports a lead surrogate from an earlier call as U+0000 (decision 60).
                    var end = min(text.count, start + 1024)
                    while end < text.count && text[end - 1] & 0xFC00 == 0xD800 { end += 1 }
                    var piece = Array(text[start..<end])
                    while true {
                        let (error, consumed) = conversion.convert(piece, flush: end == text.count, into: &out)
                        guard error != nil else { break }
                        let invalid = conversion.invalidUnits
                        let c = invalid.count == 2 ? 0x10000 + ((Int(invalid[0]) - 0xD800) << 10) + Int(invalid[1]) - 0xDC00 : Int(invalid[0])
                        if c < 0x10000 { expected[c] = false }
                        piece.removeFirst(consumed)
                        if piece.isEmpty && end < text.count { break }
                    }
                    start = end
                    out = BytesOutput()
                }
                var have = [Bool](repeating: false, count: 0x10000)
                for range in converter.unicodeSet(kind).ranges where range.lowerBound < 0x10000 {
                    for c in range.lowerBound...min(range.upperBound, 0xFFFF) { have[Int(c)] = true }
                }
                if kind == .roundtrip {
                    // A private use code point converts even as a fallback; the round-trip set has only round trips.
                    for c in 0xE000...0xF8FF { (expected[c], have[c]) = (false, false) }
                }
                let missing = (0..<0x10000).filter { expected[$0] && !have[$0] }, extra = (0..<0x10000).filter { !expected[$0] && have[$0] }
                #expect(missing.isEmpty, "\(name) \(kind): converts but not in the set: \(missing.prefix(8).map { String($0, radix: 16) })")
                #expect(extra.isEmpty, "\(name) \(kind): in the set but does not convert: \(extra.prefix(8).map { String($0, radix: 16) })")
            }
        }
    }

    /// euc-jp-2007 with the substitute callback: a default ignorable code point gives no bytes, any other gives some.
    /// The sets are from ICU4C's DerivedCoreProperties.txt and UnicodeData.txt (private use, General_Category Co).
    @Test func TestDefaultIgnorableCallback() throws {
        let ignorable: [ClosedRange<UInt32>] = [
            0xAD...0xAD, 0x34F...0x34F, 0x61C...0x61C, 0x115F...0x1160, 0x17B4...0x17B5, 0x180B...0x180F, 0x200B...0x200F,
            0x202A...0x202E, 0x2060...0x206F, 0x3164...0x3164, 0xFE00...0xFE0F, 0xFEFF...0xFEFF, 0xFFA0...0xFFA0, 0xFFF0...0xFFF8,
            0x1BCA0...0x1BCA3, 0x1D173...0x1D17A, 0xE0000...0xE0FFF,
        ]
        let privateUse: [ClosedRange<UInt32>] = [0xE000...0xF8FF, 0xF0000...0xFFFFD, 0x100000...0x10FFFD]
        var converter = try #require(open("euc-jp-2007"))
        converter = converter.with(fromUnicode: .substitute())
        // All of them in one conversion, with offsets: the bytes of each code point have its index.
        var codePoints: [UInt32] = [], units: [UInt16] = [], unitIndex: [Int] = []
        for c in UInt32(1)...0x10FFFF {
            let isIgnorable = ignorable.contains { $0.contains(c) }
            if !isIgnorable && ((0x40000...0xDFFFF).contains(c) || privateUse.contains { $0.contains(c) }) { continue }
            codePoints.append(c)
            unitIndex.append(units.count)
            // UnicodeString::fromUTF32 makes a surrogate code point U+FFFD.
            let scalar = Unicode.Scalar(c) ?? "\u{FFFD}"
            units += Array(String(Character(scalar)).utf16)
        }
        var conversion = converter.fromUnicode(), out = BytesOutput()
        #expect(conversion.convert(units, flush: true, into: &out).error == nil)
        var bytesAt = [Int](repeating: 0, count: units.count)
        for offset in out.offsets { bytesAt[Int(offset)] += 1 }
        var wrong: [String] = []
        for (i, c) in codePoints.enumerated() {
            let isIgnorable = ignorable.contains { $0.contains(c) }
            if isIgnorable != (bytesAt[unitIndex[i]] == 0) { wrong.append(String(c, radix: 16)) }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(10))")
    }

    /// The parts of TestUTF8ToUTF8Overflow that are not about the size of the target: UTF-8 to UTF-8 through a pivot
    /// gives the input back; ill-formed input with the stop callback.
    @Test func TestUTF8ToUTF8Overflow() throws {
        for text in ["aä", "a🚲"] { #expect(try Converter.utf8.convert(Array(text.utf8), from: .utf8) == Array(text.utf8)) }
        var reader = Converter.utf8
        reader = reader.with(toUnicode: .stop)
        let illFormed: [UInt8] = [0xf1, 0x91, 0x93, 0x96, 0x91, 0x94]  // U+514D6 and two more trail bytes
        var toU = reader.toUnicode(), pivot = UnicodeOutput()
        // Two bytes, flushed: a truncated character, with the 2 bytes as its input.
        let first = toU.convert(Array(illFormed[..<2]), flush: true, into: &pivot)
        #expect(first.error == .truncatedCharacter && pivot.units.isEmpty && toU.invalidBytes == [0xf1, 0x91])
        // Going on with a trail byte: an illegal character, with 0x93 as its input.
        let second = toU.convert(Array(illFormed[2...]), flush: true, into: &pivot)
        #expect(second.error == .illegalCharacter && pivot.units.isEmpty && toU.invalidBytes == [0x93])
    }

    /// UTF-8 in two pieces that cut characters: the bytes of the whole characters of each piece come out.
    @Test func TestUTF8ToUTF8Streaming() {
        let text: [UInt8] = [
            0xd0, 0xb5, 0xd1, 0x82, 0x20, 0xd1, 0x81, 0xd1, 0x86, 0xd0, 0xb0, 0xd0, 0xb5, 0xd0, 0xb2, 0xd0,
            0xbe, 0xd0, 0xbb, 0xd0, 0xb0, 0x20, 0xd1, 0x81, 0xd0, 0xb0, 0xd0, 0xb4, 0xd0, 0xb8, 0xd0, 0xbf,
            0xd1, 0x81, 0xd1, 0x86, 0xd0, 0xb8, 0xd0, 0xbd, 0xd0, 0xb3, 0x20, 0xd0, 0xb0, 0xd1, 0x86, 0xd1,
            0x86, 0xd0, 0xbe, 0xd0, 0xbc, 0xd0, 0xbc, 0xd0, 0xbe, 0xd0, 0xb4, 0xd0, 0xb0, 0xd1, 0x80, 0xd0,
            0xb5, 0x20, 0xd1, 0x85, 0xd0, 0xb0, 0xd1, 0x81,
        ]
        var toU = Converter.utf8.toUnicode(), fromU = Converter.utf8.fromUnicode(), out = BytesOutput()
        for (piece, flush) in [(Array(text[..<25]), false), (Array(text[25...]), true)] {
            var pivot = UnicodeOutput()
            #expect(toU.convert(piece, flush: flush, into: &pivot).error == nil)
            #expect(fromU.convert(pivot.units, flush: flush, into: &out).error == nil)
            // The first piece ends with a lead byte: one byte fewer; the second gives it.
            #expect(out.bytes.count == (flush ? text.count : 24))
        }
        #expect(out.bytes == text)
    }
}

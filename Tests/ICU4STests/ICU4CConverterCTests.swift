// ICU4C's C tests of converters (test/cintltst), in Swift: the cases of their helpers testConvertFromU and
// testConvertToU, taken out of the C files by Verification/c_test_cases.py (Tests/Golden/c-test-cases.tsv).
// As the helpers do, a case converts all at once and checks the output and the offsets, and converts in input pieces
// of 1 to 9 code units or bytes and checks the output; there must be no error. (The helpers also vary the size of the
// output buffer, which this library does not have.)

import Testing
@testable import ICU4SConverters
import ICU4STestSupport

@Suite struct ICU4CConverterCTests {
    static let cases: [[String]] = golden("c-test-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    /// A converter by the codepage name of a C test ("@test4": one of ICU4C's test data).
    static func converter(_ name: String) -> ICUConverter? {
        if name.hasPrefix("@") { return TestConverters.converter(named: String(name.dropFirst())) }
        return ICUConverter(named: name, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables)
    }

    static func hex(_ text: String, width: Int) -> [UInt32] {
        stride(from: 0, to: text.utf8.count, by: width).map { UInt32(text.dropFirst($0).prefix(width), radix: 16)! }
    }

    @Test func testConvertHelpers() {
        var wrong: [String] = []
        for fields in ICU4CConverterCTests.cases {
            let (place, kind, codepage) = (fields[0], fields[1], fields[2])
            guard var converter = ICU4CConverterCTests.converter(codepage) else {
                wrong.append("\(place) \(codepage): no converter")
                continue
            }
            converter.useFallback = fields[6] == "1"
            let offsets = fields[5].isEmpty ? nil : fields[5].split(separator: ",").map { Int32($0)! }
            for step in 0...9 {
                var problems: [String] = []
                if kind == "fromUnicode" {
                    let source = ICU4CConverterCTests.hex(fields[3], width: 4).map(UInt16.init)
                    let expected = ICU4CConverterCTests.hex(fields[4], width: 2).map(UInt8.init)
                    var conversion = converter.fromUnicode(), out = BytesOutput()
                    var start = 0, error: ICUConversionError?
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + step)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    if out.bytes != expected { problems.append("bytes \(out.bytes.map { String($0, radix: 16) })") }
                    if step == 0, let offsets, out.offsets != offsets { problems.append("offsets \(out.offsets)") }
                    if let error { problems.append("error \(error)") }
                } else {
                    let source = ICU4CConverterCTests.hex(fields[3], width: 2).map(UInt8.init)
                    let expected = ICU4CConverterCTests.hex(fields[4], width: 4).map(UInt16.init)
                    var conversion = converter.toUnicode(), out = UnicodeOutput()
                    var start = 0, error: ICUConversionError?
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + step)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    if out.units != expected { problems.append("units \(out.units.map { String($0, radix: 16) })") }
                    if step == 0, let offsets, out.offsets != offsets { problems.append("offsets \(out.offsets)") }
                    if let error { problems.append("error \(error)") }
                }
                if !problems.isEmpty { wrong.append("\(place) \(kind) \(codepage) step \(step): \(problems.joined(separator: ", "))") }
            }
        }
        #expect(wrong == [])
        #expect(ICU4CConverterCTests.cases.count == 43)
    }

    static let nextCases: [[String]] = golden("c-next-uchar-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    /// The cases of TestNextUChar and TestNextUCharError (ucnv_getNextUChar), taken out of nucnvtst.c by
    /// Verification/c_next_uchar_cases.py: the code points one at a time with the number of bytes of each, or the
    /// error of one call (U_INDEX_OUTOFBOUNDS_ERROR: no input; U_ZERO_ERROR: a substitution).
    @Test func testNextUChar() {
        var wrong: [String] = []
        let errorNames: [ICUConversionError: String] = [.illegalCharacter: "U_ILLEGAL_CHAR_FOUND", .invalidCharacter: "U_INVALID_CHAR_FOUND",
                                                         .truncatedCharacter: "U_TRUNCATED_CHAR_FOUND", .illegalEscapeSequence: "U_ILLEGAL_ESCAPE_SEQUENCE",
                                                         .unsupportedEscapeSequence: "U_UNSUPPORTED_ESCAPE_SEQUENCE"]
        for fields in ICU4CConverterCTests.nextCases {
            let (function, kind, name) = (fields[0], fields[1], fields[2])
            guard var converter = ICU4CConverterCTests.converter(name) else {
                wrong.append("\(function) \(name): no converter")
                continue
            }
            converter.useFallback = fields[3].hasPrefix("1")
            switch fields[3].dropFirst() {
            case "0": converter.toUnicodeCallback = .skip()
            case ".": converter.toUnicodeCallback = .stop
            default: break
            }
            let bytes = ICU4CConverterCTests.hex(fields[4], width: 2).map(UInt8.init)
            var conversion = converter.toUnicode()
            var position = 0
            if kind == "error" {
                let (c, error) = conversion.nextCodePoint(bytes, &position)
                let got = error.map { errorNames[$0]! } ?? (c == nil ? "U_INDEX_OUTOFBOUNDS_ERROR" : "U_ZERO_ERROR")
                if got != fields[5] || (c != nil && c != 0xFFFD) { wrong.append("\(function) \(name) \(fields[4]): \(got) \(c.map { String($0, radix: 16) } ?? "-")") }
                continue
            }
            let expected = fields[5].split(separator: ",").map { pair in
                let parts = pair.split(separator: ":")
                return (Int(parts[0])!, UInt32(parts[1], radix: 16)!)
            }
            var index = 0
            while position < bytes.count {
                let before = position
                let (c, error) = conversion.nextCodePoint(bytes, &position)
                if c == nil && error == nil { break }
                guard index < expected.count, let c, error == nil,
                      (expected[index].0 < 0 || position - before == expected[index].0), c == expected[index].1 else {
                    wrong.append("\(function) \(name) at \(before): \(c.map { String($0, radix: 16) } ?? "-") from \(position - before) bytes, \(String(describing: error))")
                    break
                }
                index += 1
            }
        }
        #expect(wrong == [])
        #expect(ICU4CConverterCTests.nextCases.count == 56)
    }

    static let roundtripCases: [[String]] = golden("c-roundtrip-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    /// The cases of TestConv and TestToAndFromUChars, taken out of nucnvtst.c by Verification/c_roundtrip_cases.py:
    /// the text to bytes and back (all at once, and in input pieces of 1 to 9 as TestSmallSourceBuffer), ucnv_getNextUChar
    /// over the bytes (TestGetNextUChar2022), and the bytes of the test to the text.
    @Test func testRoundtrips() throws {
        var wrong: [String] = []
        for fields in ICU4CConverterCTests.roundtripCases {
            let (function, kind, name) = (fields[0], fields[1], fields[2])
            guard let converter = ICU4CConverterCTests.converter(name) else {
                wrong.append("\(function) \(name): no converter")
                continue
            }
            let text = ICU4CConverterCTests.hex(fields[3], width: 4).map(UInt16.init)
            guard let bytes = try? converter.encodeUnits(text), let back = try? converter.decodeUnits(bytes), Array(back.prefix(text.count)) == text else {
                wrong.append("\(function) \(name): not the same text after the round trip")
                continue
            }
            // The functions with TestToAndFromUChars (TestHZ, TestISO_2022_JP_2, ...) run TestGetNextUChar2022 and the
            // small buffers on the same text too, so these cases get all the checks.
            _ = kind
            for step in 1...9 {
                var conversion = converter.fromUnicode(), out = BytesOutput()
                var start = 0
                while start < text.count {
                    let end = min(text.count, start + step)
                    _ = conversion.convert(Array(text[start..<end]), flush: end == text.count, into: &out)
                    start = end
                }
                // As TestSmallSourceBuffer: the round trip, not the bytes (SCSU's bytes depend on the pieces).
                if (try? converter.decodeUnits(out.bytes)).map({ Array($0.prefix(text.count)) }) != text {
                    wrong.append("\(function) \(name): not the same text after the round trip in pieces of \(step)")
                }
            }
            // getNextUChar over the bytes gives the code points of the text.
            let codePoints = String(decoding: text, as: UTF16.self).unicodeScalars.map(\.value)
            func nextAll(_ input: [UInt8]) -> [UInt32] {
                var conversion = converter.toUnicode(), position = 0, result: [UInt32] = []
                while position < input.count {
                    let (c, error) = conversion.nextCodePoint(input, &position)
                    guard let c, error == nil else { break }
                    result.append(c)
                }
                return result
            }
            // As TestGetNextUChar2022: the code points that come out while there is input are those of the text.
            func isPrefix(_ got: [UInt32]) -> Bool { got.count <= codePoints.count && Array(codePoints.prefix(got.count)) == got && got.count >= codePoints.count - 1 }
            if !isPrefix(nextAll(bytes)) { wrong.append("\(function) \(name): getNextUChar") }
            if !fields[4].isEmpty {
                let given = ICU4CConverterCTests.hex(fields[4], width: 2).map(UInt8.init)
                if (try? converter.decodeUnits(given)).map({ Array($0.prefix(text.count)) }) != text { wrong.append("\(function) \(name): the bytes of the test") }
                if !isPrefix(nextAll(given)) { wrong.append("\(function) \(name): getNextUChar over the bytes of the test") }
            }
        }
        #expect(wrong == [])
        #expect(ICU4CConverterCTests.roundtripCases.count == 17)
    }

    static let fallbackCases: [[String]] = golden("c-fallback-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    /// ncnvfbts.c (TestConverterFallBack): the cases of its helpers, with fallbacks on or off, taken out by
    /// Verification/c_test_cases.py; all at once with offsets, and in input pieces of 1 to 6. Its toUnicode helper
    /// compares the expected number of units with a buffer filled with U+FFFE first.
    @Test func testFallbackHelpers() {
        var wrong: [String] = []
        for fields in ICU4CConverterCTests.fallbackCases {
            let (place, kind, codepage) = (fields[0], fields[1], fields[2])
            guard var converter = ICU4CConverterCTests.converter(codepage) else {
                wrong.append("\(place) \(codepage): no converter")
                continue
            }
            converter.useFallback = fields[6] == "1"
            let offsets = fields[5].isEmpty ? nil : fields[5].split(separator: ",").map { Int32($0)! }
            for step in 0...6 {
                var problems: [String] = []
                var error: ICUConversionError?
                if kind == "fromUnicode" {
                    let source = ICU4CConverterCTests.hex(fields[3], width: 4).map(UInt16.init)
                    var conversion = converter.fromUnicode(), out = BytesOutput(), start = 0
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + step)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    if out.bytes != ICU4CConverterCTests.hex(fields[4], width: 2).map(UInt8.init) { problems.append("bytes \(out.bytes.map { String($0, radix: 16) })") }
                    if step == 0, let offsets, out.offsets != offsets { problems.append("offsets \(out.offsets)") }
                } else {
                    let source = ICU4CConverterCTests.hex(fields[3], width: 2).map(UInt8.init)
                    var conversion = converter.toUnicode(), out = UnicodeOutput(), start = 0
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + step)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    let expected = ICU4CConverterCTests.hex(fields[4], width: 4).map(UInt16.init)
                    let padded = out.units + [UInt16](repeating: 0xFFFE, count: max(0, expected.count - out.units.count))
                    if padded != expected { problems.append("units \(out.units.map { String($0, radix: 16) })") }
                    if step == 0, let offsets, out.offsets != Array(offsets.prefix(out.offsets.count)) { problems.append("offsets \(out.offsets)") }
                }
                if let error { problems.append("error \(error)") }
                if !problems.isEmpty { wrong.append("\(place) \(kind) \(codepage) step \(step): \(problems.joined(separator: ", "))") }
            }
        }
        #expect(wrong == [])
        #expect(ICU4CConverterCTests.fallbackCases.count == 49)
    }
}


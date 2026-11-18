// ICU4C's data-driven conversion test (intltest/convtest.cpp with testdata/conversion.txt), in Swift.
// The cases are taken out of conversion.txt by Verification/conversion_txt_cases.py (Tests/Golden/conversion-txt.tsv).
// A case runs when its converter is there; the tests count the cases that wait for a converter.
// Not here: reading one character at a time (ucnv_getNextUChar), conversion from UTF-8 with a pivot buffer
// (ucnv_convertEx), and the sizes of target buffers; this library has none of the 3.

import Foundation
import Testing
@testable import ICU4SConverters
import ICU4STestSupport

@Suite struct ICU4CConversionTests {
    struct Case {
        let fields: [String]
        var section: String { fields[0] }
        var charset: String { fields[1] }
        var converter: String { fields[2] }
        var offsets: [Int32] { fields[5].isEmpty ? [] : fields[5].split(separator: ",").map { Int32($0)! } }
        var finalFlush: Bool { fields[6] != "0" }
        var error: ICUConversionError? { conversionErrorNames.first { $0.value == fields[8] }?.key }
        var callback: [UInt16] { ICU4CConversionTests.units(fields[9]) }
    }

    static func units(_ hex: String) -> [UInt16] {
        stride(from: 0, to: hex.utf8.count, by: 4).map { UInt16(hex.dropFirst($0).prefix(4), radix: 16)! }
    }

    static func bytes(_ hex: String) -> [UInt8] {
        stride(from: 0, to: hex.utf8.count, by: 2).map { UInt8(hex.dropFirst($0).prefix(2), radix: 16)! }
    }

    static let cases: [Case] = golden("conversion-txt.tsv").map { Case(fields: $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)) }

    /// The cases of TestToUnicode, with the input all at once and in pieces of 1, 3 and 7 bytes.
    @Test func TestToUnicode() {
        var ran = 0, waiting = 0, wrong: [String] = []
        for one in ICU4CConversionTests.cases where one.section == "toUnicode" {
            guard var converter = ICUConversionTestsConverter(one.charset) else {
                waiting += 1
                continue
            }
            ran += 1
            let callback = String(decoding: one.callback, as: UTF16.self)
            if let first = callback.first, "?0.&".contains(first) { converter.toUnicodeCallback = conversionCallback(callback) }
            let source = ICU4CConversionTests.bytes(one.fields[3]), expected = ICU4CConversionTests.units(one.fields[4])
            var conversion = converter.toUnicode()
            for step in [0, 1, 3, 7] {
                var out = UnicodeOutput(), error: ICUConversionError?
                var start = 0
                repeat {
                    let end = step == 0 ? source.count : min(source.count, start + step)
                    error = conversion.convert(Array(source[start..<end]), flush: one.finalFlush && end == source.count, into: &out).error
                    start = error == nil ? end : source.count
                } while start < source.count
                var problems: [String] = []
                if out.units != expected { problems.append("text \(out.units.map { String($0, radix: 16) })") }
                if step == 0 && !one.offsets.isEmpty && out.offsets != one.offsets { problems.append("offsets \(out.offsets)") }
                if error != one.error { problems.append("error \(String(describing: error))") }
                if error != nil && conversion.invalidBytes != ICU4CConversionTests.bytes(one.fields[10]) { problems.append("invalid \(conversion.invalidBytes)") }
                if !problems.isEmpty { wrong.append("\(one.charset) \(one.fields[3]) step \(step): \(problems.joined(separator: ", "))") }
                if error != nil || !one.finalFlush { conversion.reset() }
            }
        }
        #expect(wrong == [])
        #expect(ran == 133 && waiting == 19)
    }

    /// The cases of TestFromUnicode, with the input all at once and in pieces of 1, 3 and 7 units.
    @Test func TestFromUnicode() {
        var ran = 0, waiting = 0, wrong: [String] = []
        for one in ICU4CConversionTests.cases where one.section == "fromUnicode" {
            guard var converter = ICUConversionTestsConverter(one.charset) else {
                waiting += 1
                continue
            }
            ran += 1
            converter.useFallback = one.fields[7] == "1"
            // The callback, and after it: NUL and substitution bytes, or "=" and a substitution text.
            var callback = one.callback
            if let zero = callback.firstIndex(of: 0) {
                converter.substitute = callback[(zero + 1)...].map { UInt8($0) }
                callback = Array(callback[..<zero])
            } else if let equals = callback.firstIndex(of: 0x3D) {
                converter.substituteText = String(decoding: callback[(equals + 1)...], as: UTF16.self)
                callback = Array(callback[..<equals])
            }
            let text = String(decoding: callback, as: UTF16.self)
            if let first = text.first, "?0.&".contains(first) { converter.fromUnicodeCallback = conversionCallback(text) }
            let source = ICU4CConversionTests.units(one.fields[3]), expected = ICU4CConversionTests.bytes(one.fields[4])
            var conversion = converter.fromUnicode()
            for step in [0, 1, 3, 7] {
                var out = BytesOutput(), error: ICUConversionError?
                var start = 0
                repeat {
                    let end = step == 0 ? source.count : min(source.count, start + step)
                    error = conversion.convert(Array(source[start..<end]), flush: one.finalFlush && end == source.count, into: &out).error
                    start = error == nil ? end : source.count
                } while start < source.count
                var problems: [String] = []
                if out.bytes != expected { problems.append("bytes \(out.bytes.map { String($0, radix: 16) })") }
                if step == 0 && !one.offsets.isEmpty && out.offsets != one.offsets { problems.append("offsets \(out.offsets)") }
                if error != one.error { problems.append("error \(String(describing: error))") }
                if error != nil && conversion.invalidUnits != ICU4CConversionTests.units(one.fields[10]) { problems.append("invalid \(conversion.invalidUnits)") }
                if !problems.isEmpty { wrong.append("\(one.charset) \(one.fields[3]) step \(step): \(problems.joined(separator: ", "))") }
                if error != nil || !one.finalFlush { conversion.reset() }
            }
        }
        #expect(wrong == [])
        #expect(ran == 100 && waiting == 18)
    }

    /// A set of ICU4C's UnicodeSet patterns as these cases write them: "[a-bc]". nil: a pattern with a string in it.
    static func ranges(_ pattern: [UInt16]) -> [ClosedRange<UInt32>]? {
        var points: [UInt32] = []
        var index = 0
        while index < pattern.count {
            var c = UInt32(pattern[index])
            index += 1
            if c & 0xFC00 == 0xD800, index < pattern.count, pattern[index] & 0xFC00 == 0xDC00 {
                c = (c << 10) + UInt32(pattern[index]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                index += 1
            }
            points.append(c)
        }
        guard points.first == 0x5B, points.last == 0x5D, !points.contains(0x7B) else { return nil }
        let inside = Array(points.dropFirst().dropLast())
        var result: [ClosedRange<UInt32>] = []
        var at = 0
        while at < inside.count {
            if at + 2 < inside.count && inside[at + 1] == 0x2D {
                result.append(inside[at]...inside[at + 2])
                at += 3
            } else {
                result.append(inside[at]...inside[at])
                at += 1
            }
        }
        return result
    }

    /// The cases of TestGetUnicodeSet: code points that the set of a converter must have, and must not have.
    @Test func TestGetUnicodeSet() {
        var ran = 0, waiting = 0, wrong: [String] = []
        for one in ICU4CConversionTests.cases where one.section == "getUnicodeSet" {
            guard let converter = ICUConverter.algorithmic(named: one.converter),
                  let included = ICU4CConversionTests.ranges(ICU4CConversionTests.units(one.fields[3])),
                  let excluded = ICU4CConversionTests.ranges(ICU4CConversionTests.units(one.fields[4])) else {
                waiting += 1
                continue
            }
            ran += 1
            let set = converter.unicodeRanges
            if !included.allSatisfy({ range in set.contains { $0.lowerBound <= range.lowerBound && range.upperBound <= $0.upperBound } }) {
                wrong.append("\(one.charset): not all of the set")
            }
            if excluded.contains(where: { range in set.contains { $0.overlaps(range) } }) { wrong.append("\(one.charset): more than the set") }
        }
        #expect(wrong == [])
        #expect(ran == 13 && waiting == 16)
    }
}

/// A converter by the name in conversion.txt ("+" before it: the case also runs with fallbacks), found as ucnv_open
/// finds it, with the names and the tables of the full data.
func ICUConversionTestsConverter(_ name: String) -> ICUConverter? {
    let name = name.hasPrefix("+") ? String(name.dropFirst()) : name
    return ICUConverter(named: name, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables)
}

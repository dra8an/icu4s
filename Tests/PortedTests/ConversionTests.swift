// ICU4C's data-driven conversion test (intltest/convtest.cpp with testdata/conversion.txt), in Swift.
// The cases are taken out of conversion.txt by Verification/conversion_txt_cases.py (Tests/Golden/conversion-txt.tsv).
// A case runs when its converter is there; the tests count the cases that wait for a converter.
// Also: one code point at a time (ucnv_getNextUChar, "getNext"), and from UTF-8 through a pivot ("utf8" with
// ucnv_convertEx). Not here: the sizes of target buffers (and so the steps that mix getNextUChar with toUnicode
// into one unit of output), which this library has not.

import Foundation
import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConversionTests {
    struct Case {
        let fields: [String]
        var section: String { fields[0] }
        var charset: String { fields[1] }
        var converter: String { fields[2] }
        var offsets: [Int32] { fields[5].isEmpty ? [] : fields[5].split(separator: ",").map { Int32($0)! } }
        var finalFlush: Bool { fields[6] != "0" }
        var error: ConversionError? { conversionErrorNames.first { $0.value == fields[8] }?.key }
        var callback: [UInt16] { ConversionTests.units(fields[9]) }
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
        var ran = 0, waiting = 0, getNext = 0, wrong: [String] = []
        for one in ConversionTests.cases where one.section == "toUnicode" {
            guard var converter = ConversionTestsConverter(one.charset) else {
                waiting += 1
                continue
            }
            ran += 1
            let callback = String(decoding: one.callback, as: UTF16.self)
            if let first = callback.first, "?0.&".contains(first) { converter = converter.with(toUnicode: conversionCallback(callback)) }
            let source = ConversionTests.bytes(one.fields[3]), expected = ConversionTests.units(one.fields[4])
            var conversion = converter.toUnicode()
            for step in [0, 1, 3, 7] {
                var out = UnicodeOutput(), error: ConversionError?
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
                if error != nil && conversion.invalidBytes != ConversionTests.bytes(one.fields[10]) { problems.append("invalid \(conversion.invalidBytes)") }
                if !problems.isEmpty { wrong.append("\(one.charset) \(one.fields[3]) step \(step): \(problems.joined(separator: ", "))") }
                if error != nil || !one.finalFlush { conversion.reset() }
            }
            // getNext: ucnv_getNextUChar to the end of the input, which always flushes.
            guard one.finalFlush else { continue }
            var next = converter.toUnicode(), position = 0, units: [UInt16] = [], error: ConversionError?
            while true {
                let (c, problem) = next.nextCodePoint(source, &position)
                if let problem { error = problem; break }
                guard let c else { break }
                units += c > 0xFFFF ? [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))] : [UInt16(c)]
            }
            if units != expected || error != one.error {
                wrong.append("\(one.charset) \(one.fields[3]) getNext: text \(units.map { String($0, radix: 16) }), error \(String(describing: error))")
            }
            getNext += 1
        }
        #expect(wrong == [])
        #expect(ran == 152 && waiting == 0)
        #expect(getNext == 145)
    }

    /// The cases of TestFromUnicode, with the input all at once and in pieces of 1, 3 and 7 units.
    @Test func TestFromUnicode() {
        var ran = 0, waiting = 0, fromUTF8 = 0, wrong: [String] = []
        for one in ConversionTests.cases where one.section == "fromUnicode" {
            guard var converter = ConversionTestsConverter(one.charset) else {
                waiting += 1
                continue
            }
            ran += 1
            converter = converter.with(useFallback: one.fields[7] == "1")
            // The callback, and after it: NUL and substitution bytes, or "=" and a substitution text.
            var callback = one.callback
            if let zero = callback.firstIndex(of: 0) {
                converter = converter.with(substitute: callback[(zero + 1)...].map { UInt8($0) })
                callback = Array(callback[..<zero])
            } else if let equals = callback.firstIndex(of: 0x3D) {
                converter = converter.with(substituteText: String(decoding: callback[(equals + 1)...], as: UTF16.self))
                callback = Array(callback[..<equals])
            }
            let text = String(decoding: callback, as: UTF16.self)
            if let first = text.first, "?0.&".contains(first) { converter = converter.with(fromUnicode: conversionCallback(text)) }
            let source = ConversionTests.units(one.fields[3]), expected = ConversionTests.bytes(one.fields[4])
            var conversion = converter.fromUnicode()
            for step in [0, 1, 3, 7] {
                var out = BytesOutput(), error: ConversionError?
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
                if error != nil && conversion.invalidUnits != ConversionTests.units(one.fields[10]) { problems.append("invalid \(conversion.invalidUnits)") }
                if !problems.isEmpty { wrong.append("\(one.charset) \(one.fields[3]) step \(step): \(problems.joined(separator: ", "))") }
                if error != nil || !one.finalFlush { conversion.reset() }

                // utf8: the text as UTF-8 (when it has no surrogate alone), through the UTF-8 converter with the stop
                // callback and a pivot, in pieces of `step` bytes.
                guard let utf8 = String(validating: source.map { $0 }, as: UTF16.self).map({ Array($0.utf8) }) else { continue }
                fromUTF8 += step == 0 ? 1 : 0
                var reader = Converter.utf8
                reader = reader.with(toUnicode: .stop)
                var toU = reader.toUnicode(), fromU = converter.fromUnicode(), bytes = BytesOutput()
                error = nil
                start = 0
                repeat {
                    let end = step == 0 ? utf8.count : min(utf8.count, start + step), flush = one.finalFlush && end == utf8.count
                    var pivot = UnicodeOutput()
                    let toError = toU.convert(Array(utf8[start..<end]), flush: flush, into: &pivot).error
                    error = toError ?? fromU.convert(pivot.units, flush: flush, into: &bytes).error
                    start = error == nil ? end : utf8.count
                } while start < utf8.count
                if bytes.bytes != expected || error != one.error || (error != nil && fromU.invalidUnits != ConversionTests.units(one.fields[10])) {
                    wrong.append("\(one.charset) \(one.fields[3]) utf8 step \(step): bytes \(bytes.bytes.map { String($0, radix: 16) }), error \(String(describing: error))")
                }
            }
        }
        #expect(wrong == [])
        #expect(ran == 118 && waiting == 0)
        #expect(fromUTF8 == 93)
    }

    /// A set of ICU4C's UnicodeSet patterns as these cases write them: "[a-bc{ab}]", as ranges and strings.
    static func pattern(_ units: [UInt16]) -> (ranges: [ClosedRange<UInt32>], strings: [[UInt16]])? {
        var points: [UInt32] = []
        var index = 0
        while index < units.count {
            var c = UInt32(units[index])
            index += 1
            if c & 0xFC00 == 0xD800, index < units.count, units[index] & 0xFC00 == 0xDC00 {
                c = (c << 10) + UInt32(units[index]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                index += 1
            }
            points.append(c)
        }
        guard points.first == 0x5B, points.last == 0x5D else { return nil }
        let inside = Array(points.dropFirst().dropLast())
        var ranges: [ClosedRange<UInt32>] = [], strings: [[UInt16]] = []
        var at = 0
        while at < inside.count {
            if inside[at] == 0x7B, let close = inside[at...].firstIndex(of: 0x7D) {
                var s: [UInt16] = []
                for c in inside[(at + 1)..<close] { s += c > 0xFFFF ? [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))] : [UInt16(c)] }
                strings.append(s)
                at = close + 1
            } else if at + 2 < inside.count && inside[at + 1] == 0x2D {
                ranges.append(inside[at]...inside[at + 2])
                at += 3
            } else {
                ranges.append(inside[at]...inside[at])
                at += 1
            }
        }
        return (ranges, strings)
    }

    /// The cases of TestGetUnicodeSet: what the set of a converter must have, and must not have (0: roundtrip, 1: with
    /// fallbacks).
    @Test func TestGetUnicodeSet() {
        var ran = 0, waiting = 0, wrong: [String] = []
        for one in ConversionTests.cases where one.section == "getUnicodeSet" {
            guard let converter = ConversionTestsConverter(one.charset),
                  let included = ConversionTests.pattern(ConversionTests.units(one.fields[3])),
                  let excluded = ConversionTests.pattern(ConversionTests.units(one.fields[4])) else {
                waiting += 1
                continue
            }
            ran += 1
            let set = converter.unicodeSet(one.fields[5] == "1" ? .roundtripAndFallback : .roundtrip)
            if !included.ranges.allSatisfy({ range in set.ranges.contains { $0.lowerBound <= range.lowerBound && range.upperBound <= $0.upperBound } })
                || !included.strings.allSatisfy(set.strings.contains) {
                wrong.append("\(one.charset): not all of the set")
            }
            if excluded.ranges.contains(where: { range in set.ranges.contains { $0.overlaps(range) } }) || excluded.strings.contains(where: set.strings.contains) {
                wrong.append("\(one.charset): more than the set")
            }
        }
        #expect(wrong == [])
        #expect(ran == 29 && waiting == 0)
    }
}

/// A converter by the name in conversion.txt ("+" before it: the case also runs with fallbacks), found as ucnv_open
/// finds it, with the names and the tables of the full data.
func ConversionTestsConverter(_ name: String) -> Converter? {
    let name = name.hasPrefix("+") ? String(name.dropFirst()) : name
    // "*test1": a converter of ICU4C's test data.
    if name.hasPrefix("*") { return TestConverters.converter(named: String(name.dropFirst())) }
    return Converter(named: name, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables)
}

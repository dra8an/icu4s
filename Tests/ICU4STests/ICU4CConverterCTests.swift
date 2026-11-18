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
}

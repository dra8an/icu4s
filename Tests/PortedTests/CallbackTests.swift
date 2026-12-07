// ICU4C's tests of the callbacks (test/cintltst/nccbtst.c), in Swift: the cases of its helpers testConvertFromUnicode,
// testConvertToUnicode and their forms WithContext, taken out by Verification/c_callback_cases.py
// (Tests/Golden/c-callback-cases.tsv). As the helpers do, a case converts all at once and checks the output, the
// offsets and the error, and converts in input pieces of one and checks the output. (They also vary the size of the
// output buffer, which this library does not have.)

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct CallbackTests {
    static let cases: [[String]] = golden("c-callback-cases.tsv").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }

    @Test func callbackHelpers() {
        var wrong: [String] = []
        for fields in CallbackTests.cases {
            let (function, kind, codepage) = (fields[0], fields[1], fields[2])
            guard var converter = Converter(named: codepage, names: LoadedData.full.converterNames, tables: LoadedData.full.converterTables) else {
                wrong.append("\(function) \(codepage): no converter")
                continue
            }
            let callback = conversionCallback(fields[3])
            if kind == "fromUnicode" { converter = converter.with(fromUnicode: callback) } else { converter = converter.with(toUnicode: callback) }
            if !fields[4].isEmpty { converter = converter.with(substitute: ConverterCTests.hex(fields[4], width: 2).map(UInt8.init)) }
            let offsets = fields[7].isEmpty ? nil : fields[7].split(separator: ",").map { Int32($0)! }
            let expectedError = conversionErrorNames.first { $0.value == fields[8] }?.key
            for step in [0, 1] {
                var problems: [String] = []
                var error: ConversionError?
                if kind == "fromUnicode" {
                    let source = ConverterCTests.hex(fields[5], width: 4).map(UInt16.init)
                    var conversion = converter.fromUnicode(), out = BytesOutput(), start = 0
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + 1)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    if out.bytes != ConverterCTests.hex(fields[6], width: 2).map(UInt8.init) { problems.append("bytes \(out.bytes.map { String($0, radix: 16) })") }
                    if step == 0, let offsets, out.offsets != offsets { problems.append("offsets \(out.offsets)") }
                } else {
                    let source = ConverterCTests.hex(fields[5], width: 2).map(UInt8.init)
                    var conversion = converter.toUnicode(), out = UnicodeOutput(), start = 0
                    repeat {
                        let end = step == 0 ? source.count : min(source.count, start + 1)
                        error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
                        start = end
                    } while start < source.count && error == nil
                    // The helper compares the expected number of units with its buffer, which it fills with U+FFFE
                    // first: expected U+FFFE after the output is no output.
                    let expected = ConverterCTests.hex(fields[6], width: 4).map(UInt16.init)
                    let padded = out.units + [UInt16](repeating: 0xFFFE, count: max(0, expected.count - out.units.count))
                    if padded != expected { problems.append("units \(out.units.map { String($0, radix: 16) })") }
                    // As many offsets as units came out.
                    if step == 0, let offsets, out.offsets != Array(offsets.prefix(out.offsets.count)) { problems.append("offsets \(out.offsets)") }
                }
                // The helpers allow the errors of the stop callback.
                let allowed: [ConversionError] = kind == "fromUnicode" ? [.invalidCharacter, .illegalCharacter] : [.invalidCharacter, .illegalCharacter, .truncatedCharacter]
                if let error, error != expectedError, !(fields[3] == "." && allowed.contains(error)) { problems.append("error \(error)") }
                if !problems.isEmpty { wrong.append("\(function) \(kind) \(codepage) \(fields[3]) step \(step): \(problems.joined(separator: ", "))") }
            }
        }
        #expect(wrong == [])
        #expect(CallbackTests.cases.count == 142)
    }
}

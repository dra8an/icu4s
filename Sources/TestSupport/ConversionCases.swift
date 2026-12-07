// One case of the comparison of the converters with ICU4C, as "icu4s-verify convert" and the tests run it.

import Core
import AllConverters

private func hex2(_ value: UInt8) -> String { (value < 16 ? "0" : "") + String(value, radix: 16, uppercase: false) }
private func hex4(_ value: UInt16) -> String { String(repeating: "0", count: 4 - String(value, radix: 16).count) + String(value, radix: 16) }

private func fromHex(_ text: Substring, _ width: Int) -> [UInt32] {
    var values: [UInt32] = [], index = text.startIndex
    while index < text.endIndex {
        let next = text.index(index, offsetBy: width)
        values.append(UInt32(text[index..<next], radix: 16)!)
        index = next
    }
    return values
}

/// A callback as ICU4C's conversion.txt writes it: "?" substitute, "0" skip, "." stop, "&" escape, and a letter for its option.
public func conversionCallback(_ text: String) -> ConversionCallback {
    let option = text.dropFirst().first
    switch text.first {
    case ".": return .stop
    case "0": return .skip(onlyUnassigned: option == "i")
    case "&":
        let styles: [Character: ConversionEscape] = ["C": .c, "D": .xmlDecimal, "X": .xmlHex, "J": .java, "U": .unicode, "S": .css2]
        return .escape(option.flatMap { styles[$0] } ?? .icu)
    default: return .substitute(onlyUnassigned: option == "i")
    }
}

/// The names of the errors in ICU4C's conversion.txt.
public let conversionErrorNames: [ConversionError: String] = [.illegalCharacter: "illegal", .invalidCharacter: "invalid", .truncatedCharacter: "truncated",
                                                                 .illegalEscapeSequence: "illesc", .unsupportedEscapeSequence: "unsuppesc"]

/// Runs one case. The case, with tabs between its parts: the converter, "to" or "from" (Unicode), the callback, the
/// size of the pieces (0: all at once), the input in hex (bytes, or UTF-16 code units of 4 digits).
/// The result: the case, the output in hex, the offsets (only for a conversion all at once), the error ("" for none),
/// the input of the error in hex.
public func conversionCase(_ line: String, tables: ConverterTables? = nil) -> String {
    let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
    let name = String(fields[0]), swap = name.hasSuffix(",swaplfnl")
    // The algorithmic converters with states (UTF-7, SCSU, ...) are in the product StatefulConverters (overnight T11).
    guard var converter = Converter.algorithmic(named: name) ?? Converter.stateful(named: name, tables: tables) ?? tables?.converter(named: swap ? String(name.dropLast(9)) : name, swapLFNL: swap) else {
        return line + "\tno converter"
    }
    let step = Int(fields[3])!
    var result = "", offsets: [Int32] = [], error: ConversionError?, invalid = ""
    if fields[1] == "to" {
        converter = converter.with(toUnicode: conversionCallback(String(fields[2])))
        let source = fromHex(fields[4], 2).map { UInt8($0) }
        var conversion = converter.toUnicode(), out = UnicodeOutput()
        var start = 0
        repeat {
            let end = step == 0 ? source.count : min(source.count, start + step)
            error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
            start = error == nil ? end : source.count
        } while start < source.count
        result = out.units.map { hex4($0) }.joined()
        offsets = out.offsets
        if error != nil { invalid = conversion.invalidBytes.map { hex2($0) }.joined() }
    } else {
        converter = converter.with(fromUnicode: conversionCallback(String(fields[2])))
        let source = fromHex(fields[4], 4).map { UInt16($0) }
        var conversion = converter.fromUnicode(), out = BytesOutput()
        var start = 0
        repeat {
            let end = step == 0 ? source.count : min(source.count, start + step)
            error = conversion.convert(Array(source[start..<end]), flush: end == source.count, into: &out).error
            start = error == nil ? end : source.count
        } while start < source.count
        result = out.bytes.map { hex2($0) }.joined()
        offsets = out.offsets
        if error != nil { invalid = conversion.invalidUnits.map { hex4($0) }.joined() }
    }
    return "\(line)\t\(result)\t\(step == 0 ? offsets.map(String.init).joined(separator: ",") : "")\t\(error.map { conversionErrorNames[$0]! } ?? "")\t\(invalid)"
}

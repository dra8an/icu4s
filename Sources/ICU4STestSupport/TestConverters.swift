// ICU4C's test converters (test1 ... test5, test4x, test1bmp, ibm9027), for the ported tests. Their bytes are made
// by the data build's port of makeconv (Verification/test_converters.py, Tests/Golden/icu4c-test-converters.tsv).

import Foundation
import ICU4SConverters

public enum TestConverters {
    /// The bytes of each test converter, in memory that stays for the run.
    nonisolated(unsafe) static let tables: [String: UnsafeMutableRawPointer] = {
        var tables: [String: UnsafeMutableRawPointer] = [:]
        let text = try! String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/icu4c-test-converters.tsv", encoding: .utf8)
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            let hex = Array(parts[1].utf8)
            let memory = UnsafeMutableRawPointer.allocate(byteCount: hex.count / 2, alignment: 16)
            func digit(_ c: UInt8) -> UInt8 { c <= 0x39 ? c - 0x30 : c - 0x61 + 10 }
            for i in 0..<(hex.count / 2) { memory.storeBytes(of: digit(hex[2 * i]) << 4 | digit(hex[2 * i + 1]), toByteOffset: i, as: UInt8.self) }
            tables[String(parts[0])] = memory
        }
        return tables
    }()

    /// A test converter by its name ("test1"); nil if there is none.
    public static func converter(named name: String) -> ICUConverter? {
        guard let data = tables[name] else { return nil }
        return ICUConverter.fromTable(UnsafeRawPointer(data), name: name, base: { tables[$0].map { UnsafeRawPointer($0) } })
    }
}

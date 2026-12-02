// ICU4C's ucnvseltst.c, in Swift: the converter selector for lists of converters and sets of excluded code points,
// on ICU4C's ConverterSelectorTestUTF8.txt, against the Unicode sets of the converters themselves. (The comparison
// with ICU4C's own selector, for all converters, is in Scripts/verify-icu4c.sh.) TestUPropsVector tests an
// internal structure of ICU4C that is not here.

import Foundation
import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct ConverterSelectorTests {
    @Test func TestSelector() throws {
        let names = LoadedData.full.converterNames, tables = LoadedData.full.converterTables
        let available = Converter.available(names: names, tables: tables), count = available.count
        var text = [UInt8](try Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/ConverterSelectorTestUTF8.txt")))
        if text.starts(with: [0xEF, 0xBB, 0xBF]) { text.removeFirst(3) }
        let strings = text.split(separator: 0x23, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        #expect(strings.count == 15)

        // getEncodings(start, step, count): the names at start, start + step, ... that are there.
        func encodings(_ start: Int, _ step: Int, _ n: Int) -> [String] {
            var out: [String] = [], at = start
            for _ in 0..<n where 0 <= at && at < count {
                out.append(available[at])
                at += step == 0 ? 1 : step
            }
            return out
        }
        // As ICU4C's quick mode: the lists of at most 25 converters (here all strings, not 4). Every converter, with
        // ICU4C's own selector, is in the comparison of Scripts/verify-icu4c.sh.
        let lists = [encodings(1, 0, 1), encodings(0, 2, 25), encodings(count - 12, 1, 22), encodings(count - 1, -1, 25),
                     encodings(5, (count + 19) / 20, 20), encodings(2, 3, (count + 2) / 3), encodings(0, 1, count)].filter { $0.count <= 25 }
        #expect(lists.count == 5)
        let excludedSets: [[ClosedRange<UInt32>]] = [[], [30...530], [60...1060]]
        var sets: [UnicodeSetKind: [String: [ClosedRange<UInt32>]]] = [:]
        for kind in [UnicodeSetKind.roundtrip, .roundtripAndFallback] {
            for name in Set(lists.joined()) { sets[kind, default: [:]][name] = Converter(named: name, names: names, tables: tables)!.unicodeSet(kind).ranges }
        }
        let codePoints = strings.map { Array(Set($0.unicodeScalars.map(\.value))) }
        for (index, list) in lists.enumerated() {
            let excluded = excludedSets[index % 3]
            for kind in [UnicodeSetKind.roundtrip, .roundtripAndFallback] {
                // The public initializer for the first list; the sets made above for the others.
                let selector = index == 0 ? try #require(ConverterSelector(names: list, excluding: excluded, kind: kind, converterNames: names, tables: tables))
                    : ConverterSelector(names: list, sets: list.map { sets[kind]![$0]! }, excluding: excluded)
                for (number, string) in strings.enumerated() {
                    // By hand: each converter whose set, with the excluded code points, has every code point.
                    let manual = list.filter { name in
                        let ranges = sets[kind]![name]!
                        return codePoints[number].allSatisfy { c in excluded.contains { $0.contains(c) } || ranges.contains { $0.contains(c) } }
                    }
                    #expect(selector.select(utf8: Array(string.utf8)) == manual, "list \(index) \(kind) string \(number) UTF-8")
                    #expect(selector.select(units: Array(string.utf16)) == manual, "list \(index) \(kind) string \(number) UTF-16")
                }
            }
        }
    }
}

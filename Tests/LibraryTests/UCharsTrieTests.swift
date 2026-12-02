// ICU4X's (ICU4C's ucharstrietest.c) UCharsTrie test data (components/collections/tests/data/char16trie), read by the
// UCharsTrie of the product SegmentationDictionariesCJ: every string and value of each trie as ICU4C's
// UCharsTrie::Iterator lists them (Tests/Golden/icu4x-char16tries.txt, made by Verification/oracle/icu_ucharstrie_entries.cpp).

@testable import SegmentationDictionariesCJ
import Testing
import TestSupport

@Suite struct UCharsTrieTests {
    @Test func icu4xTestData() {
        var units: [String: [UInt16]] = [:], checked = 0, wrong: [String] = []
        for line in golden("icu4x-char16tries.txt") {
            let fields = line.split(separator: " ")
            if fields[0] == "D" {
                units[String(fields[1])] = fields.dropFirst(2).map { UInt16($0, radix: 16)! }
                continue
            }
            // An entry: the trie, the string's UTF-16 units, the value. The empty string is not read by steps.
            guard fields.count == 4 else { continue }
            let string = fields[2].split(separator: ".").map { Int($0, radix: 16)! }, expected = Int(fields[3])!
            units[String(fields[1])]!.withUnsafeBytes { bytes in
                var trie = UCharsTrie(bytes.baseAddress!)
                var result = trie.first(string[0])
                for unit in string.dropFirst() { result = trie.next(unit) }
                let value = result == .finalValue || result == .intermediateValue ? trie.value() : nil
                checked += 1
                if value != expected { wrong.append("\(fields[1]) \(fields[2]): \(value.map(String.init) ?? "none"), ICU4C \(expected)") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(checked == 91)
    }
}

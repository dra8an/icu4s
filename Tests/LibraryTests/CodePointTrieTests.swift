// ICU4X's test data of code point tries (components/collections/tests/data/cpt, made by ICU4C's ucptrietest.c), read by
// the UCPTrie reader of the module Segmentation (the tries of ICU4C's break rules): Tests/Golden/icu4x-code-point-tries.txt,
// made by Verification/icu4x_cpt_cases.py (each trie serialized as ICU4C's ucptrie_toBinary, and its check ranges).

@testable import Segmentation
import Testing
import TestSupport

@Suite struct CodePointTrieTests {
    @Test func icu4xTestData() {
        let lines = golden("icu4x-code-point-tries.txt")
        var tries = 0, checked = 0, wrong: [String] = []
        for k in stride(from: 0, to: lines.count, by: 2) {
            let head = lines[k].split(separator: " "), ranges = lines[k + 1].split(separator: " ").dropFirst()
            var bytes: [UInt8] = []
            var hex = head[2].utf8.makeIterator()
            while let a = hex.next(), let b = hex.next() { bytes.append(UInt8(String(decoding: [a, b], as: UTF8.self), radix: 16)!) }
            bytes.withUnsafeBytes { buffer in
                let trie = CodePointTrie(buffer.baseAddress!, length: buffer.count)
                var start: UInt32 = 0
                for range in ranges {
                    let pair = range.split(separator: ":")
                    let limit = UInt32(pair[0], radix: 16)!, value = UInt32(pair[1], radix: 16)!
                    // A limit of 0: ICU4C's initial and error values, not a range.
                    guard limit > 0 else { continue }
                    for c in Set([start, limit - 1] + Array(stride(from: start, to: limit, by: 7))) {
                        checked += 1
                        let got = trie.value(c)
                        if got != value && wrong.count < 10 { wrong.append("\(head[1]) U+\(String(c, radix: 16)): \(got), ICU4C \(value)") }
                    }
                    start = limit
                }
            }
            tries += 1
        }
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(tries == 34 && checked > 100_000, "\(tries) tries, \(checked) code points")
    }
}

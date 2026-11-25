// The timing and the hash of the benchmarks (Tests/Benchmark/method.md): the best of 7 rounds, each at least 10 ms, after
// a round of warm-up; FNV-1a over the UTF-8 bytes of every output, with 0xFF after each (no UTF-8 text has that byte),
// the same as ICU4C/bench.cpp.

import Foundation

/// The hash of the outputs of one row.
struct OutputHash {
    var value: UInt64 = 0xcbf2_9ce4_8422_2325
    mutating func add(_ text: String) {
        if printOutputs { print(text) }
        // The bytes in place, as the C++ side reads its buffer (S2, 2026-11-24: the iterator of the UTF-8 view was up
        // to a sixth of a short row's time).
        let done: Void? = text.utf8.withContiguousStorageIfAvailable { bytes in
            var value = self.value
            for byte in bytes { value = (value ^ UInt64(byte)) &* 0x100_0000_01b3 }
            self.value = value
        }
        if done == nil { for byte in text.utf8 { value = (value ^ UInt64(byte)) &* 0x100_0000_01b3 } }
        value = (value ^ 0xFF) &* 0x100_0000_01b3
    }
    mutating func add(_ bytes: [UInt8]) {
        for byte in bytes { value = (value ^ UInt64(byte)) &* 0x100_0000_01b3 }
        value = (value ^ 0xFF) &* 0x100_0000_01b3
    }
    mutating func add(_ number: Int) { add(String(number)) }
}

/// With BENCH_PRINT in the environment, every output is printed (to compare the outputs of a row whose hashes differ).
let printOutputs = ProcessInfo.processInfo.environment["BENCH_PRINT"] != nil

/// The rows to run: all, or those whose names start with one of the arguments after the corpora folder.
nonisolated(unsafe) var filters: [String] = []

/// Times `body`, which does `items` operations and returns the hash of their outputs, and prints the row:
/// its name, the nanoseconds of one operation, and the hash.
func measure(_ name: String, items: Int, _ body: () -> UInt64) {
    guard filters.isEmpty || filters.contains(where: { name.hasPrefix($0) }) else { return }
    let clock = ContinuousClock()
    var hash: UInt64 = 0
    // With BENCH_LOOP=<seconds>, the row runs that long first, for a profiler (`sample <pid>`) to watch.
    if let loop = ProcessInfo.processInfo.environment["BENCH_LOOP"].flatMap(Double.init) {
        let end = clock.now.advanced(by: .milliseconds(Int(loop * 1000)))
        while clock.now < end { hash = body() }
    }
    let first = clock.measure { hash = body() }
    let seconds = Double(first.components.seconds) + Double(first.components.attoseconds) * 1e-18
    let repeats = max(1, Int((0.010 / max(seconds, 1e-9)).rounded(.up)))
    var best = Double.infinity
    for _ in 0..<7 {
        let time = clock.measure { for _ in 0..<repeats { hash = body() } }
        let total = Double(time.components.seconds) * 1e9 + Double(time.components.attoseconds) * 1e-9
        best = min(best, total / Double(repeats * max(items, 1)))
    }
    print("\(name)\t\(String(format: "%.1f", best))\t\(String(hash, radix: 16))")
}

/// The lines of a corpus (Tests/Benchmark/Corpora/<locale>.txt).
func corpus(_ folder: String, _ locale: String) -> [String] {
    let text = try! String(contentsOfFile: folder + "/" + locale + ".txt", encoding: .utf8)
    return text.split(separator: "\n").map(String.init)
}

/// The locales of the corpora, and the texts of one locale joined into one text (for segmentation and bidi).
let corpusLocales = ["en", "de", "vi", "el", "ru", "ar", "he", "hi", "th", "ja", "zh", "ko"]

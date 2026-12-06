// ICU4C's data-driven tests of likely subtags and canonical forms (intltest/loctest.cpp: TestDataDrivenLikelySubtags,
// TestLocaleCanonicalizationFromFile), on CLDR's test files as ICU4C 80 has them (test/testdata/cldr/localeIdentifiers),
// run with `Locale.maximized()`, `minimized(favoringScript:)` and `canonicalized()` (question 25, decision 215).
// CLDR's files write identifiers with "_" (as ICU4C reads them); the test reads them as BCP 47 (decision 214).

import Foundation
import Testing
import Locales
@testable import LocaleTransforms
import TestSupport

@Suite struct LocaleTransformTests {
    static let folder = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/test/testdata/cldr/localeIdentifiers/"
    static let data = LoadedData.full.localeTransformData

    /// The data lines of a file: its columns between ";", without spaces and tabs at their ends.
    static func lines(_ file: String) throws -> [[String]] {
        try String(contentsOfFile: folder + file, encoding: .utf8).split(separator: "\n").compactMap { line in
            let text = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return text.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        }
    }

    @Test func TestDataDrivenLikelySubtags() throws {
        var failures: [String] = []
        let lines = try Self.lines("likelySubtags.txt")
        for columns in lines {
            let source = try Locale(columns[0].replacingOccurrences(of: "_", with: "-"))
            let maximum = source.maximized(data: Self.data)
            let addLikely = columns[1]
            // "FAIL": Add Likely Subtags finds nothing; the locale stays as it is (and so does its minimized form).
            if addLikely == "FAIL" {
                if maximum != source { failures.append("max \(source) → \(maximum), expected no change") }
                continue
            }
            if maximum.identifier != addLikely { failures.append("max \(source) → \(maximum), expected \(addLikely)") }
            // An empty column is the same as the one before it.
            let favorScript = columns[2].isEmpty ? addLikely : columns[2]
            let favorRegion = columns.count > 3 && !columns[3].isEmpty ? columns[3] : favorScript
            let minimumScript = source.minimized(favoringScript: true, data: Self.data)
            if minimumScript.identifier != favorScript { failures.append("min script \(source) → \(minimumScript), expected \(favorScript)") }
            let minimumRegion = source.minimized(favoringScript: false, data: Self.data)
            if minimumRegion.identifier != favorRegion { failures.append("min region \(source) → \(minimumRegion), expected \(favorRegion)") }
        }
        #expect(lines.count == 1856)
        #expect(failures.isEmpty, "\(failures.count) of \(lines.count):\n\(failures.prefix(40).joined(separator: "\n"))")
    }

    @Test func TestLocaleCanonicalizationFromFile() throws {
        var failures: [String] = []
        let lines = try Self.lines("localeCanonicalization.txt")
        for columns in lines {
            let source = try Locale(columns[0].replacingOccurrences(of: "_", with: "-"))
            let expected = try Locale(columns[1].replacingOccurrences(of: "_", with: "-"))
            let result = source.canonicalized(data: Self.data)
            if result != expected { failures.append("\(source) → \(result), expected \(expected)") }
        }
        #expect(lines.count == 1777)
        #expect(failures.isEmpty, "\(failures.count) of \(lines.count):\n\(failures.prefix(40).joined(separator: "\n"))")
    }
}

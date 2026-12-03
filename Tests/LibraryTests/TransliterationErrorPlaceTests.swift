// The place of an error in transliteration rules when a variable's text fails inside a set (the code review of
// 2026-11-29). ICU4C 80 (createFromRules, checked with its API) gives the start of the failing rule: 10 for
// "$v = '['; abc [$v] > q;", 12 for "$v = '[' a; abc [$v] > q;". The library gives the place of the variable in that rule;
// it gave an offset counted in the variable's own text (1, 2), which pointed into the rule that defines it.

import Testing
import Transliteration
import UnicodeProperties
import TestSupport
import DataKit
import UnicodePropertySource

@Suite struct TransliterationErrorPlaceTests {
    func place(_ rules: String) -> Int? {
        do {
            _ = try Transliterator(rules: rules, data: full.transliterationData, properties: full.propertySource)
            return nil
        } catch let error as TransliterationError {
            return error.index.map { rules.utf8.distance(from: rules.utf8.startIndex, to: $0) }
        } catch {
            return nil
        }
    }

    @Test func variableInsideASet() {
        #expect(place("$v = '['; abc [$v] > q;") == 15)
        #expect(place("$v = '[' a; abc [$v] > q;") == 17)
        // A set that fails in its definition is placed there, as before (ICU4C: the definition too).
        #expect(place("$v = [z-a]; xyz [$v] > q;").map { $0 < 11 } == true)
    }

    /// The set of "." with no properties and no names of them: an error of the transliterator, which an app catches as
    /// TransliterationError, never the package's PatternFailure (the code review of 2026-11-29).
    @Test func dotWithoutProperties() throws {
        // Data whose rules never needed the set of ".": a cut to Latin-ASCII (the full data has it resolved).
        var request = CutRequest()
        request.transliterators = ["Latin-ASCII"]
        var requests = Dictionary(uniqueKeysWithValues: ["normalization", "normalization/compat", "casemap", "casemap/title", "segmentation/word"].map { ($0, CutRequest()) })
        requests["transliteration"] = request
        let cut = try LoadedData(full.data.cut(requests).data)
        var caught = "none"
        do {
            _ = try Transliterator(rules: "a . > x;", data: cut.transliterationData, properties: PropertySource([]))
        } catch let error as TransliterationError {
            caught = "TransliterationError: " + error.message
        } catch {
            caught = "other: \(error)"
        }
        #expect(caught.hasPrefix("TransliterationError: a malformed set"), "\(caught)")
    }
}

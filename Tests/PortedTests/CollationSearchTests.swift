// ICU4C 80's tests of string search on the module CollationSearch (decision 169): test/cintltst/usrchtst.c, with the
// tables of usrchdat.inc that its assertEqual runs (Tests/Golden/usearch-tests.json, taken out by
// Verification/usearch_tests.py, which lists what is left out). As assertEqual: every match from the start
// (usearch_next: `ranges(of:in:)`), and the last one (usearch_last: `lastRange(of:in:)`), in UTF-16 offsets and lengths.
// The comparison with ICU4C's usearch over the cases of Verification/search-cases.txt in every locale:
// Scripts/verify-icu4c.sh collation.

import Foundation
import Testing
import Collation
import CollationSearch
import TestSupport

struct CollationSearchTests {
    struct Case: CustomStringConvertible, Sendable {
        let table: String, number: Int, text: String, pattern: String, locale: String, strength: Collator.Options.Strength
        let shifted: Bool, matches: [[Int]]
        var description: String { "\(table) \(number)" }
    }

    static let cases: [Case] = {
        let data = try! Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/usearch-tests.json"))
        let list = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        return list.map { item in
            let strength: Collator.Options.Strength = switch item["strength"] as! String {
            case "primary": .primary
            case "secondary": .secondary
            case "quaternary": .quaternary
            case "identical": .identical
            default: .tertiary
            }
            return Case(table: item["table"] as! String, number: item["number"] as! Int, text: item["text"] as! String,
                        pattern: item["pattern"] as! String, locale: item["locale"] as! String, strength: strength,
                        shifted: item["shifted"] as! Bool, matches: item["matches"] as! [[Int]])
        }
    }()

    @Test(arguments: cases) func usearch(_ one: Case) {
        let collator = full.collationTables.collator(Collator.Options(strength: one.strength, ignoresPunctuation: one.shifted),
                                                     inLocaleIdentifier: one.locale)
        let text = one.text
        func utf16(_ range: Range<String.Index>) -> [Int] {
            [text.utf16.distance(from: text.startIndex, to: range.lowerBound), text.utf16.distance(from: range.lowerBound, to: range.upperBound)]
        }
        #expect(collator.ranges(of: one.pattern, in: text).map(utf16) == one.matches)
        #expect(collator.firstRange(of: one.pattern, in: text).map(utf16) == one.matches.first)
        #expect(collator.lastRange(of: one.pattern, in: text).map(utf16) == one.matches.last)
        #expect(collator.contains(one.pattern, in: text) == !one.matches.isEmpty)
    }
}

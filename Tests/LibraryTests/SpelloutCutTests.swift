// The cut of the spelled-out numbers by style (overnight T25): an app whose data keeps only the rule sets of its styles
// writes every number as with all of the rules, in every locale with rules of its own, for every style, gender and case
// that CLDR's rule sets name; and gets no formatter where the full data gives none.

import Testing
import DataKit
@testable import SpelledOutNumbers
import TestSupport

@Suite struct SpelloutCutTests {
    typealias Style = SpelledOutNumberFormatter.Style
    typealias Gender = SpelledOutNumberFormatter.Gender
    typealias Case = SpelledOutNumberFormatter.GrammaticalCase

    static let pack = try! Tool.readPack(LoadedData.fullPackPath)
    static let numbers: [Double] = [0, 1, 2, 3, 4, 5, 7, 10, 11, 12, 15, 20, 21, 22, 30, 42, 99, 100, 101, 111, 200, 1000, 1001, 1234, 2000,
                                    2024, 10_000, 100_000, 1_000_000, 1_234_567, 1_000_000_000, -1, -21, 0.5, 2.25, 3.14159, 1e15]

    /// The styles to cut by: each style alone, each with every gender and case that a set name of the full data has, a
    /// gender and case that no set has (the fallback), and each style with "*".
    static func specs() -> [(text: String, style: Style, gender: Gender?, grammaticalCase: Case?)] {
        let table = pack.tables["numbers/spellout"]!
        var names: Set<String> = []
        for own in table.entries.values {
            for text in own.values {
                for name in SpelloutStyles.setNames(text) { names.insert(name) }
            }
        }
        var out: [(String, Style, Gender?, Case?)] = []
        for (word, style) in [("cardinal", Style.cardinal), ("ordinal", .ordinal), ("year", .year), ("numbering", .numbering), ("digitsOrdinal", .digitsOrdinal)] {
            out.append((word, style, nil, nil))
            out.append((word + "/common/ergative", style, .common, .ergative))
            let base = style.setNames(gender: nil, grammaticalCase: nil)[0]
            for gender in Gender.allCases {
                for grammaticalCase in [nil] + Case.allCases.map(Optional.some) {
                    let name = base + "-" + gender.rawValue + (grammaticalCase.map { "-" + $0.rawValue } ?? "")
                    if names.contains(name) { out.append((word + "/" + gender.rawValue + (grammaticalCase.map { "/" + $0.rawValue } ?? ""), style, gender, grammaticalCase)) }
                }
            }
            for grammaticalCase in Case.allCases where names.contains(base + "-" + grammaticalCase.rawValue) {
                out.append((word + "/-/" + grammaticalCase.rawValue, style, nil, grammaticalCase))
            }
        }
        return out
    }

    static func cut(_ styles: [String]) throws -> LoadedData {
        let requests: [String: CutRequest] = ["numbers/spellout": { var r = CutRequest(); r.spelloutStyles = styles; return r }(),
                                              "plurals": CutRequest(), "numbers": CutRequest()]
        return try LoadedData(pack.cut(requests).data)
    }

    static var locales: [String] { pack.tables["numbers/spellout"]!.entries.keys.sorted() + ["de-CH", "en-GB", "es-MX", "pt-PT", "sr-Latn", "zh-Hant"] }

    func check(_ data: LoadedData, _ style: Style, _ gender: Gender?, _ grammaticalCase: Case?, _ text: String) {
        for locale in Self.locales {
            let whole = LoadedData.full.spelledOutNumberData.formatter(style, gender: gender, grammaticalCase: grammaticalCase, capitalization: .none, inLocaleIdentifier: locale)
            let small = data.spelledOutNumberData.formatter(style, gender: gender, grammaticalCase: grammaticalCase, capitalization: .none, inLocaleIdentifier: locale)
            #expect((whole == nil) == (small == nil), "\(text) \(locale): a formatter in one data only")
            guard let whole, let small else { continue }
            for number in Self.numbers {
                let expected = whole.format(number), got = small.format(number)
                if expected != got { Issue.record("\(text) \(locale) \(number): \(got), not \(expected)"); return }
            }
            for number in [0, 1, 2, 3, 11, 21, 101, 1999, -7, Int.max] where whole.format(number) != small.format(number) {
                Issue.record("\(text) \(locale) \(number): \(small.format(number)), not \(whole.format(number))"); return
            }
        }
    }

    @Test func eachStyleAlone() throws {
        let specs = Self.specs()
        #expect(specs.count > 40, "\(specs.count) styles")
        for spec in specs { check(try Self.cut([spec.text]), spec.style, spec.gender, spec.grammaticalCase, spec.text) }
    }

    @Test func wildcardsAndSeveralStyles() throws {
        let any = try Self.cut(["cardinal/*/*", "ordinal/*"])
        for spec in Self.specs() where spec.style == .cardinal || spec.style == .ordinal { check(any, spec.style, spec.gender, spec.grammaticalCase, spec.text + " in */*") }
        let two = try Self.cut(["cardinal", "ordinal/feminine", "digitsOrdinal"])
        check(two, .cardinal, nil, nil, "cardinal of 3")
        check(two, .ordinal, .feminine, nil, "ordinal/feminine of 3")
        check(two, .digitsOrdinal, nil, nil, "digitsOrdinal of 3")
    }

    @Test func sizes() throws {
        func bytes(_ table: Table?, _ locale: String) -> Int { table?.entries[locale]?.values.reduce(0) { $0 + $1.count } ?? 0 }
        let full = Self.pack.tables["numbers/spellout"]!
        let cardinal = full.cutSpellout(["cardinal"])
        #expect(bytes(cardinal, "ru") * 10 < bytes(full, "ru"), "ru \(bytes(cardinal, "ru")) of \(bytes(full, "ru"))")
        #expect(bytes(cardinal, "de") * 3 < bytes(full, "de"), "de \(bytes(cardinal, "de")) of \(bytes(full, "de"))")
        #expect(full.cutSpellout(["*"]) == full)
        // No style reads key 1: it goes; a locale whose text keeps no set keeps the key, empty.
        #expect(cardinal.entries.values.allSatisfy { $0[1] == nil })
        let digits = full.cutSpellout(["digitsOrdinal"])
        #expect(digits.entries.values.allSatisfy { $0[0] == nil })
    }
}

// ICU4C's tests of collation on the module Collation, as the user's collation branch of swift-foundation ported them
// (Tests/FoundationInternationalizationTests/Collation: ConformanceTests, DataDrivenTests, ThaiDictionaryTests), with
// ICU4C 80's test files (copied into Tests/Golden) and the collators of the data. ICU4C: test/intltest/ucaconf.cpp
// (UCAConformanceTest), collationtest.cpp (CollationTest::TestDataDriven with test/testdata/collationtest.txt),
// thcoll.cpp (TestDictionary with riwords.txt). Left out: the sections of collationtest.txt with rules ("@ rules": icu4s
// has no rule builder) or a reordering ("% reorder", "-u-kr-": the engine has no reordering by options); lines with a
// lone surrogate (a Swift String cannot hold one). The comparison of sort keys with ICU4C's in every locale:
// Scripts/verify-icu4c.sh collation. Decision 129.

import Testing
import Core
import Collation
import Normalization
import TestSupport

private let root = full.collationTables.collator(inLocaleIdentifier: "und")

private extension StringProtocol {
    var trimmed: String { String(drop { $0 == " " || $0 == "\t" }.reversed().drop { $0 == " " || $0 == "\t" }.reversed()) }
}

/// The strings of a UCA conformance file: one string on each line, as hexadecimal code points.
private func conformanceStrings(_ file: String) -> (strings: [String], skipped: Int) {
    var strings: [String] = [], skipped = 0
    for line in golden(file) where !line.hasPrefix("#") {
        var text = String.UnicodeScalarView(), representable = true
        for hex in line.split(separator: " ") {
            guard let value = UInt32(hex, radix: 16), let scalar = Unicode.Scalar(value) else { representable = false; break }
            text.append(scalar)
        }
        if representable { strings.append(String(text)) } else { skipped += 1 }
    }
    return (strings, skipped)
}

private func keyOrder(_ a: [UInt8], _ b: [UInt8]) -> Collator.Order {
    a == b ? .same : a.lexicographicallyPrecedes(b) ? .ascending : .descending
}

@Suite struct UCAConformanceTest {
    /// TestTableNonIgnorable, TestTableShifted: the strings of the file are in the root order; strength identical,
    /// alternate per file. Each pair of neighbors: compare is not descending, and the sort keys say the same.
    @Test(arguments: [("CollationTest_NON_IGNORABLE_SHORT.txt", false), ("CollationTest_SHIFTED_SHORT.txt", true)])
    func TestTable(_ file: String, _ shifted: Bool) {
        let collator = full.collationTables.collator(Collator.Options(strength: .identical, ignoresPunctuation: shifted), inLocaleIdentifier: "und")
        let (strings, skipped) = conformanceStrings(file)
        #expect(strings.count > 100_000 && skipped < 200, "\(strings.count) strings, \(skipped) skipped")
        var failures = 0
        var previousKey = collator.sortKey(strings[0])
        for i in 1..<strings.count {
            let key = collator.sortKey(strings[i])
            let order = collator.compare(strings[i - 1], strings[i])
            if order == .descending || order != keyOrder(previousKey, key) {
                failures += 1
                if failures <= 5 { Issue.record("\(file) \(i): \(strings[i - 1].unicodeScalars.map { String($0.value, radix: 16) }) \(strings[i].unicodeScalars.map { String($0.value, radix: 16) }): \(order)") }
            }
            previousKey = key
        }
        #expect(failures == 0, "\(failures) of \(strings.count - 1) pairs")
    }
}

@Suite struct CollationTest {
    enum Relation { case equal, less(level: Int?) }  // 1 primary, 2 secondary, 3 case, 4 tertiary, 5 quaternary, 6 identical

    /// The engine's options from ICU4C's attribute keywords of a locale identifier ("-u-kn-true", "@colStrength=quaternary");
    /// false for a keyword that the test cannot apply (a reordering).
    static func applyKeywords(_ identifier: String, _ options: inout Collator.Options) -> Bool {
        let keywords = LocaleKeywords(identifier).values
        let names = ["colstrength": "ks", "colalternate": "ka", "colbackwards": "kb", "colcasefirst": "kf", "colcaselevel": "kc", "colnumeric": "kn", "colreorder": "kr"]
        var values: [String: String] = [:]
        for (key, value) in keywords { values[names[key] ?? key] = value.lowercased() }
        func on(_ value: String) -> Bool { value == "true" || value == "yes" || value == "on" }
        for (key, value) in values {
            switch key {
            case "ks":
                switch value {
                case "level1", "primary": options.strength = .primary
                case "level2", "secondary": options.strength = .secondary
                case "level3", "tertiary": options.strength = .tertiary
                case "level4", "quaternary": options.strength = .quaternary
                case "identic", "identical": options.strength = .identical
                default: return false
                }
            case "ka": options.ignoresPunctuation = value == "shifted"
            case "kb": options.backwardSecondary = on(value)
            case "kf": options.caseFirst = value == "upper" ? .upperFirst : value == "lower" ? .lowerFirst : .off
            case "kc": options.caseLevel = on(value)
            case "kn": options.numeric = on(value)
            case "kk": if on(value) { return false }  // normalization on: the engine always normalizes; off is the default
            case "kv":
                switch value {
                case "space": options.maxVariable = .space
                case "punct": options.maxVariable = .punctuation
                case "symbol": options.maxVariable = .symbol
                case "currency": options.maxVariable = .currency
                default: return false
                }
            case "kr": return false
            case "co": break
            default: return false
            }
        }
        return true
    }

    /// A "% attribute=value" line on the engine's options; false for one that the test cannot apply (a reordering).
    static func apply(_ attribute: String, _ options: inout CollationOptions) -> Bool {
        if attribute.hasPrefix("reorder") { return false }
        let parts = attribute.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return false }
        switch (parts[0], parts[1]) {
        case ("strength", "primary"): options.strength = .primary
        case ("strength", "secondary"): options.strength = .secondary
        case ("strength", "tertiary"): options.strength = .tertiary
        case ("strength", "quaternary"): options.strength = .quaternary
        case ("strength", "identical"): options.strength = .identical
        case ("alternate", "non-ignorable"): options.alternate = .nonIgnorable
        case ("alternate", "shifted"): options.alternate = .shifted
        case ("maxVariable", "space"): options.maxVariable = .space
        case ("maxVariable", "punct"): options.maxVariable = .punctuation
        case ("maxVariable", "symbol"): options.maxVariable = .symbol
        case ("maxVariable", "currency"): options.maxVariable = .currency
        case ("caseFirst", "off"): options.caseFirst = .off
        case ("caseFirst", "lower"): options.caseFirst = .lowerFirst
        case ("caseFirst", "upper"): options.caseFirst = .upperFirst
        case ("caseLevel", let value): options.caseLevel = value == "on"
        case ("backwards", let value): options.backwardSecondary = value == "on"
        case ("numeric", let value): options.numeric = value == "on"
        default: return false
        }
        return true
    }

    /// TestDataDriven: test/testdata/collationtest.txt.
    @Test func TestDataDriven() {
        var collator: Collator?, options = CollationOptions()
        var skipping = false, previous: String? = "", name = ""
        var checked = 0, skippedSections = 0, skippedLines = 0, failures = 0
        for (number, raw) in golden("collationtest.txt").enumerated() {
            var line = raw
            if let hash = line.firstIndex(of: "#") { line = line[..<hash] }
            while let last = line.last, last == " " || last == "\t" || last == "\r" { line = line.dropLast() }
            if line.isEmpty { continue }
            if line.hasPrefix("** test:") { name = String(line.dropFirst(8)); continue }
            if line.hasPrefix("@ rules") { collator = nil; skipping = true; skippedSections += 1; continue }
            if line.hasPrefix("@ root") { collator = root; options = root.options; skipping = false; continue }
            if line.hasPrefix("@ locale ") {
                skipping = false
                let tag = String(line.dropFirst(9)).trimmed
                var keywords = Collator.Options()
                if CollationTest.applyKeywords(tag, &keywords) {
                    collator = full.collationTypeTables.collator(keywords, inLocaleIdentifier: tag)
                    options = collator!.options
                } else {
                    collator = nil
                    skippedSections += 1
                }
                continue
            }
            if line.hasPrefix("%") {
                if !CollationTest.apply(String(line.dropFirst()).trimmed, &options) { collator = nil; skippedSections += 1 }
                continue
            }
            if line.hasPrefix("*") { previous = ""; continue }
            if skipping { continue }
            guard line.hasPrefix("<") || line.hasPrefix("=") else { continue }
            guard let (relation, token) = CollationTest.parseRelation(line) else { continue }
            guard let current = CollationTest.unescape(token) else { skippedLines += 1; previous = nil; continue }
            guard let collator else { continue }
            guard let before = previous else { previous = current; continue }
            previous = current
            checked += 1
            if let wrong = CollationTest.check(collator.engine, options, before, current, relation) {
                failures += 1
                if failures <= 5 { Issue.record("[\(name)] \(raw): \(wrong)") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        // Pinned, so that a parsing mistake that checks fewer lines shows. Sections left out: 109 with rules, 5 with
        // "% reorder", 1 locale with "-u-kr-".
        #expect(checked == 456 && skippedSections == 115 && skippedLines == 6, "checked \(checked), sections skipped \(skippedSections), lines with a lone surrogate \(skippedLines)")
    }

    /// CollationTest::checkCompareTwo: compare both ways, the order of the sort keys and the level of their first
    /// difference, and the same for the NFD of both strings.
    /// Nil when right, else what is wrong.
    static func check(_ engine: RootCollator, _ options: CollationOptions, _ previous: String, _ current: String, _ relation: Relation) -> String? {
        let expected: RootCollator.Order, level: Int?
        switch relation {
        case .equal: (expected, level) = (.same, nil)
        case .less(let l): (expected, level) = (.ascending, l)
        }
        let forward = try! engine.compare(previous, current, options: options), backward = try! engine.compare(current, previous, options: options)
        guard forward == expected, backward == (expected == .same ? .same : .descending) else { return "compare \(forward) \(backward)" }
        let k1 = try! engine.sortKey(for: previous, options: options), k2 = try! engine.sortKey(for: current, options: options)
        let order: RootCollator.Order = k1 == k2 ? .same : k1.lexicographicallyPrecedes(k2) ? .ascending : .descending
        guard order == expected else { return "sort keys \(order)" }
        if let level, differenceLevel(k1, k2, caseLevel: options.caseLevel) != level { return "level \(differenceLevel(k1, k2, caseLevel: options.caseLevel)) of \(k1) \(k2)" }
        let nfd = full.canonicalNormalization.decomposingNormalizer()
        let p = nfd.normalize(previous), c = nfd.normalize(current)
        if !p.unicodeScalars.elementsEqual(previous.unicodeScalars) || !c.unicodeScalars.elementsEqual(current.unicodeScalars) {
            guard (try? engine.compare(p, c, options: options)) == expected,
                  try! engine.sortKey(for: p, options: options) == k1, try! engine.sortKey(for: c, options: options) == k2 else { return "NFD" }
        }
        return nil
    }

    /// The level of the first difference of 2 sort keys: 1 + the number of level separators (01) before it; without a
    /// case level, level 3 is skipped (getDifferenceLevel).
    static func differenceLevel(_ k1: [UInt8], _ k2: [UInt8], caseLevel: Bool) -> Int {
        var level = 1
        for i in 0..<min(k1.count, k2.count) {
            if k1[i] != k2[i] { break }
            if k1[i] == 1 {
                level += 1
                if level == 3 && !caseLevel { level += 1 }
            }
        }
        return level
    }

    static func parseRelation(_ line: Substring) -> (Relation, Substring)? {
        var rest: Substring, relation: Relation
        if line.hasPrefix("=") {
            (relation, rest) = (.equal, line.dropFirst())
        } else {
            let levels: [Character: Int] = ["1": 1, "2": 2, "c": 3, "3": 4, "4": 5, "i": 6]
            if let second = line.dropFirst().first, let level = levels[second] { (relation, rest) = (.less(level: level), line.dropFirst(2)) }
            else { (relation, rest) = (.less(level: nil), line.dropFirst()) }
        }
        while rest.first == " " || rest.first == "\t" { rest = rest.dropFirst() }
        let token = rest.prefix { $0 != " " && $0 != "\t" }
        return token.isEmpty ? nil : (relation, token)
    }

    /// UnicodeString::unescape: \uXXXX, \UXXXXXXXX, \xHH, \\, \t, \r, \n; surrogate pairs of \u escapes are combined.
    /// Nil for a lone surrogate.
    static func unescape(_ token: Substring) -> String? {
        var units: [UInt32] = []
        var i = token.startIndex
        while i < token.endIndex {
            let c = token[i]
            i = token.index(after: i)
            if c != "\\" { units += String(c).unicodeScalars.map(\.value); continue }
            guard i < token.endIndex else { return nil }
            let kind = token[i]
            i = token.index(after: i)
            func hex(_ n: Int) -> UInt32? {
                guard let end = token.index(i, offsetBy: n, limitedBy: token.endIndex), let v = UInt32(token[i..<end], radix: 16) else { return nil }
                i = end
                return v
            }
            switch kind {
            case "u": guard let v = hex(4) else { return nil }; units.append(v)
            case "U": guard let v = hex(8) else { return nil }; units.append(v)
            case "x": guard let v = hex(2) else { return nil }; units.append(v)
            case "\\": units.append(0x5C)
            case "t": units.append(0x9)
            case "r": units.append(0xD)
            case "n": units.append(0xA)
            default: return nil
            }
        }
        var text = String.UnicodeScalarView(), j = 0
        while j < units.count {
            var u = units[j]
            if (0xD800...0xDBFF).contains(u), j + 1 < units.count, (0xDC00...0xDFFF).contains(units[j + 1]) {
                u = 0x10000 + ((u - 0xD800) << 10) + (units[j + 1] - 0xDC00)
                j += 1
            }
            guard let scalar = Unicode.Scalar(u) else { return nil }
            text.append(scalar)
            j += 1
        }
        return String(text)
    }
}

@Suite struct CollationThaiTest {
    /// TestDictionary: the Thai words of riwords.txt are in the order of the Thai collator.
    @Test func TestDictionary() {
        let collator = full.collationTables.collator(inLocaleIdentifier: "th")
        let words = golden("riwords.txt").map { line in (line.firstIndex(of: "#").map { line[..<$0] } ?? line).trimmed }.filter { !$0.isEmpty }
        #expect(words.count > 30_000)
        var failures = 0
        var previousKey = collator.sortKey(words[0])
        for i in 1..<words.count {
            let key = collator.sortKey(words[i])
            if collator.compare(words[i - 1], words[i]) == .descending || keyOrder(previousKey, key) == .descending {
                failures += 1
                if failures <= 5 { Issue.record("\(i): \(words[i - 1]) \(words[i])") }
            }
            previousKey = key
        }
        #expect(failures == 0, "\(failures) of \(words.count - 1)")
    }
}

@Suite struct CollationGoldenTests {
    /// The sort keys of ICU4C for Verification/collation-strings.txt with 8 sets of options in 10 locales, and
    /// ucol_strcoll of each string with the one before it (cyclic) and with the one 7 places on
    /// (Tests/Golden/collation-icu4c.txt, written by Scripts/verify-icu4c.sh collation).
    @Test func sortKeysOfICU4C() throws {
        let strings = try String(contentsOfFile: LoadedData.checkout + "/Verification/collation-strings.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        let sets: [String: Collator.Options] = ["default": Collator.Options(), "primary": Collator.Options(strength: .primary),
            "secondary": Collator.Options(strength: .secondary), "shifted": Collator.Options(ignoresPunctuation: true),
            "numeric": Collator.Options(numeric: true), "upperFirst": Collator.Options(caseFirst: .upperFirst),
            "caseLevel": Collator.Options(caseLevel: true), "identical": Collator.Options(strength: .identical)]
        var same = 0, wrong: [String] = []
        for line in golden("collation-icu4c.txt") {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let collator = full.collationTables.collator(sets[parts[1]]!, inLocaleIdentifier: parts[0])
            let n = Int(parts[2])! - 1
            func order(_ a: String, _ b: String) -> String {
                switch collator.compare(a, b) { case .ascending: return "-1"; case .same: return "0"; case .descending: return "1" }
            }
            let hex = collator.sortKey(strings[n]).map { ($0 < 16 ? "0" : "") + String($0, radix: 16, uppercase: true) }.joined()
            let ours = "\(hex) \(order(strings[(n + strings.count - 1) % strings.count], strings[n])) \(order(strings[n], strings[(n + 7) % strings.count]))"
            if ours == parts[3] { same += 1 } else { wrong.append(String(line)) }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        // Every line: 10 locales, 8 sets of options, every string (64 since decision 174).
        #expect(same == 10 * 8 * strings.count)
    }
}

/// The option keywords of an identifier (decision 164; ICU4C's setAttributesFromKeywords). Every keyword against ICU4C is
/// in Scripts/verify-icu4c.sh collation (Verification/collation-keyword-locales.txt).
@Suite struct CollationKeywordTest {
    let tables = full.collationTables

    @Test func keywords() {
        // -u-kn-true: digits as numbers; "-u-kn" alone is true (BCP 47).
        for identifier in ["de-u-kn-true", "de-u-kn", "de@colNumeric=yes"] {
            #expect(tables.collator(inLocaleIdentifier: identifier).compare("a2", "a10") == .ascending, "\(identifier)")
        }
        #expect(tables.collator(inLocaleIdentifier: "de").compare("a2", "a10") == .descending)
        // -u-ks-level1 and ICU4C's legacy form give the same keys.
        let level1 = tables.collator(inLocaleIdentifier: "en-u-ks-level1"), legacy = tables.collator(inLocaleIdentifier: "en@colStrength=primary")
        #expect(level1.compare("a", "Á") == .same && level1.sortKey("Résumé") == legacy.sortKey("Résumé"))
        // An argument wins over the identifier's keyword.
        let argument = tables.collator(Collator.Options(strength: .tertiary), inLocaleIdentifier: "en-u-ks-level1")
        #expect(argument.compare("a", "A") == .ascending)
        // A value that ICU4C refuses is ignored (ICU4C's ucol_open fails; known-differences.md).
        #expect(tables.collator(inLocaleIdentifier: "en-u-ks-bogus").sortKey("Ab") == tables.collator(inLocaleIdentifier: "en").sortKey("Ab"))
    }

    /// The keyword co is read only by the initializer of types (decision 165): the plain one gives the default order.
    @Test func coKeyword() {
        let plain = tables.collator(inLocaleIdentifier: "de-u-co-phonebk"), standard = tables.collator(inLocaleIdentifier: "de")
        let typed = full.collationTypeTables.collator(type: nil, inLocaleIdentifier: "de-u-co-phonebk")
        #expect(plain.sortKey("Müller") == standard.sortKey("Müller"))
        #expect(typed.sortKey("Müller") != standard.sortKey("Müller"))
    }
}

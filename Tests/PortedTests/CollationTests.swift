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
import UnicodeSets
import UnicodeProperties
import DataKit
import TestSupport
import Foundation
import UnicodePropertySource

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
                    collator = full.collationTypeTables.collator(keywords, inLocaleIdentifier: LocaleForm.bcp47(tag))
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
            #expect(tables.collator(inLocaleIdentifier: LocaleForm.bcp47(identifier)).compare("a2", "a10") == .ascending, "\(identifier)")
        }
        #expect(tables.collator(inLocaleIdentifier: "de").compare("a2", "a10") == .descending)
        // -u-ks-level1 and ICU4C's legacy form give the same keys.
        let level1 = tables.collator(inLocaleIdentifier: "en-u-ks-level1"), legacy = tables.collator(inLocaleIdentifier: LocaleForm.bcp47("en@colStrength=primary"))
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

/// Tests of ICU4C's apicoll.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values: the
/// results the Collator gives (ICU4C's CollationKey objects, display names, rules and setters are object API).
@Suite struct CollationAPITest {
    private func english(_ strength: Collator.Options.Strength? = nil) -> Collator {
        full.collationTables.collator(Collator.Options(strength: strength), inLocaleIdentifier: "en")
    }

    @Test func TestProperty() {
        let col = english()
        #expect(col.compare("ab", "abc") == .ascending)
        #expect(col.compare("ab", "AB") == .ascending)
        #expect(col.compare("blackbird", "black-bird") == .descending)
        #expect(col.compare("black bird", "black-bird") == .ascending)
        #expect(col.compare("Hello", "hello") == .descending)
        #expect(col.compare("", "") == .same)
        #expect(col.compare("ab\u{E4}", "ab\u{DF}") == .ascending)
        // ICU4C's compare with a length: the prefixes.
        #expect(col.compare("ab", "ab") == .same)
        #expect(col.compare("ab", "AB") == .ascending)
        #expect(col.compare("a", "A") == .ascending)
        #expect(col.compare("ab", "Aa") == .descending)
        #expect(col.compare("black", "black") == .same)
        #expect(col.compare("black bird", "black-bird") == .ascending)
        #expect(col.compare("Hello", "hello") == .descending)
    }

    @Test func TestCompare() {
        #expect(english().compare("Abcda", "abcda") == .descending)
        #expect(english(.secondary).compare("Abcda", "abcda") == .same)
        #expect(english(.primary).compare("Abcda", "abcda") == .same)
    }

    /// The keys: the empty string's is 01 01 00, a string of completely ignorable characters has the same key, and
    /// "Abcda" > "abcda" = "abcda".
    @Test func TestCollationKey() {
        let col = english(.tertiary)
        #expect(col.sortKey("") == [1, 1, 0])
        #expect(col.sortKey("\u{1}\u{34F}") == [1, 1, 0])
        let (k1, k2, k3) = (col.sortKey("Abcda"), col.sortKey("abcda"), col.sortKey("abcda"))
        #expect(k1 != k2 && k2 == k3)
        #expect(keyOrder(k1, k3) == .descending && keyOrder([1, 1, 0], k1) == .ascending)
    }

    /// At identical strength "Abcda" > "abcda"; at secondary they are equal, and the secondary key is the identical
    /// key's start.
    @Test func TestSortKey() {
        let identical = english(.identical), secondary = english(.secondary)
        let (i1, i2, i3) = (identical.sortKey("Abcda"), identical.sortKey("abcda"), identical.sortKey("abcda"))
        #expect(keyOrder(i1, i2) == .descending && keyOrder(i2, i1) == .ascending && i2 == i3)
        let (s1, s2, s3) = (secondary.sortKey("Abcda"), secondary.sortKey("abcda"), secondary.sortKey("abcda"))
        #expect(s1 == s2 && s2 == s3)
        #expect(Array(i2.prefix(s2.count - 1)) == Array(s2.dropLast()))
    }

    /// Root with maxVariable currency and shifted: "" = "$", "" = "€", "$" < "0". (ICU4C's error for the group "others"
    /// cannot happen: MaxVariable has only the 4 groups.)
    @Test func TestMaxVariable() {
        let col = full.collationTables.collator(Collator.Options(ignoresPunctuation: true, maxVariable: .currency), inLocaleIdentifier: "und")
        #expect(col.compare("", "$") == .same)
        #expect(col.compare("", "\u{20AC}") == .same)
        #expect(col.compare("$", "0") == .ascending)
    }
}

/// More tests of ICU4C's collationtest.cpp (the fallback of the run, 2026-11-25), with ICU4C's names. ICU4C reads the
/// engine's collation elements (internalGetCEs, the collation iterator); here the same facts are read from root sort
/// keys: a primary, then 01, the common secondary 05, 01, the common tertiary 05, 00.
@Suite struct CollationTestMore {
    private let properties = PropertySource(Registry.propertyKinds.map { row in
        let (table, locales) = full.table(row.kind)
        return (row.property, row.code, row.kind, row.type, table, locales)
    })

    /// U+FFFE has the merge separator primary (02), U+FFFF the largest primary (FF FF).
    @Test func TestMinMax() {
        #expect(root.sortKey("\u{FFFE}\u{FFFF}").starts(with: [0x02, 0xFF, 0xFF, 0x01]))
    }

    /// Core Han, other Han and unassigned code points each have one implicit weight with common secondary and tertiary
    /// weights, ascending in code point order for some Han characters and the unassigned ones. (Surrogates are left out.)
    @Test func TestImplicits() throws {
        let coreHan = try UnicodeSet(pattern: "[\\p{unified_ideograph}&[\\p{Block=CJK_Unified_Ideographs}\\p{Block=CJK_Compatibility_Ideographs}]]", properties: properties)
        let otherHan = try UnicodeSet(pattern: "[\\p{unified ideograph}-[\\p{Block=CJK_Unified_Ideographs}\\p{Block=CJK_Compatibility_Ideographs}]]", properties: properties)
        let unassigned = try UnicodeSet(pattern: "[[:Cn:][:Co:]]", properties: properties).subtracting(UnicodeSet(0xFFFE...0xFFFF))
        let inOrder = try UnicodeSet(pattern: "[\u{4E00}-\u{4E16}\u{4E18}-\u{4E2B}\u{4E2D}-\u{4E3C}\u{4E3E}-\u{4E48}\u{4E4A}-\u{4E60}\u{4E63}-\u{4E8F}\u{4E91}-\u{4F63}\u{4F65}-\u{503A}\u{503C}-\u{50F1}\u{50F3}-\u{50F6}]", properties: properties).union(unassigned)
        var prev: UInt32 = 0, prevPrimary: [UInt8] = [], checked = 0, failures = 0
        for (name, set) in [("core Han", coreHan), ("Han extensions", otherHan), ("unassigned", unassigned)] {
            #expect(set.count > 1000, "\(name)")
            for range in set.ranges {
                for c in range {
                    let key = root.sortKey(String(Unicode.Scalar(c)!))
                    let primary = Array(key.dropLast(5))
                    checked += 1
                    if Array(key.suffix(5)) != [1, 5, 1, 5, 0] || primary.isEmpty || primary.first! <= 2 || primary.contains(where: { $0 <= 1 }) {
                        failures += 1
                        if failures <= 5 { Issue.record("\(name): U+\(String(c, radix: 16)) key \(key)") }
                    } else if inOrder.contains(c) && inOrder.contains(prev) && !prevPrimary.lexicographicallyPrecedes(primary) {
                        failures += 1
                        if failures <= 5 { Issue.record("\(name): U+\(String(c, radix: 16)) not after U+\(String(prev, radix: 16))") }
                    }
                    (prev, prevPrimary) = (c, primary)
                }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
    }

    /// A collator for a very long malformed identifier with a collation keyword: no crash.
    @Test func TestLongLocale() {
        let id = "sie__1G_C_CEIE_CEZCX_CSUE_E_EIESZNI2_GB_LM_LMCSUE_LMCSX_LVARIANT_MMCSIE_STEU_SU1GCEIE_SU6G_SU6SU6G_U_UBGE_UC_UCEZCSI_UCIE_UZSIU_VARIANT_X@collation=bcs-ukvsz"
        #expect(full.collationTypeTables.collator(type: nil, inLocaleIdentifier: id).compare("a", "b") == .ascending)
    }

    /// Collators for en and for a long tag with -t- and -u-co-private-unihan: no hang.
    @Test func TestHang22414() {
        for id in ["en", "sr-Latn-TH-t-su-BM-u-co-private-unihan-x-lvariant-zxsuhc-vss-vjf-0-kn-uaktmtca-uce66u-vtcb1ik-ubsuuuk8-u3iucls-ue38925l-vau30i-u6uccttg-u1iuylik-u-ueein-zzzz"] {
            #expect(full.collationTypeTables.collator(type: nil, inLocaleIdentifier: id).compare("a", "b") == .ascending, "\(id)")
        }
    }

    /// With numeric collation, a comparison agrees with the sort keys also where digits of two scripts follow an equal
    /// prefix: "٦१x" (Arabic-Indic 6, Devanagari 1) after "٦S" in ar, da and ja, as their keys say. ICU4C's
    /// ucol_strcoll there says before (it does not back up into the number: an ICU4C bug, not copied,
    /// known-differences.md; found 2026-11-27 by the collation monkey with MONKEY_SEED=46).
    @Test func numericDigitsOfTwoScriptsAfterAnEqualPrefix() {
        let a = "\u{666}\u{967}x", b = "\u{666}S"
        for locale in ["ar", "da", "ja", "und"] {
            let collator = full.collationTables.collator(Collator.Options(numeric: true), inLocaleIdentifier: LocaleForm.bcp47(locale))
            #expect(collator.compare(a, b) == .descending, "\(locale)")
            #expect(!collator.sortKey(a).lexicographicallyPrecedes(collator.sortKey(b)), "\(locale)")
        }
    }

    /// In every locale at identical strength, canonically equivalent strings compare equal (the cases without a lone
    /// surrogate: 2 of 4).
    @Test func TestColItrInfiniteLoop22511() throws {
        let cases = [("\u{100}\u{32A}\u{1E0}\u{11100}\u{31C}", "A\u{304}\u{32A}\u{1E0}\u{11100}\u{31C}"),
                     ("\u{105D2}\u{F82}\u{1D16D}\u{344}", "\u{105D2}\u{F82}\u{1D16D}\u{308}\u{301}")]
        let locales = try String(contentsOfFile: LoadedData.checkout + "/work/verify/locales.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        #expect(locales.count > 500)
        for locale in locales {
            let collator = full.collationTables.collator(Collator.Options(strength: .identical), inLocaleIdentifier: LocaleForm.bcp47(locale))
            for (a, b) in cases { #expect(collator.compare(a, b) == .same, "\(locale)") }
        }
    }
}

// The tables of thcoll.cpp's TestCornerCases, TestReordering and TestInvalidThai.
private let thaiCornerCases: [(String, Collator.Order, String)] = [
    ("\u{E01}", .ascending, "\u{E01}\u{E01}"),
    ("\u{E01}\u{E32}", .ascending, "\u{E01}\u{E49}\u{E32}"),
    ("\u{E01}\u{E32}", .ascending, "\u{E01}\u{E32}\u{E4C}"),
    ("\u{E01}\u{E32}\u{E01}\u{E49}\u{E32}", .ascending, "\u{E01}\u{E48}\u{E32}\u{E01}\u{E49}\u{E32}"),
    ("\u{E01}\u{E32}", .same, "\u{E01}\u{E32}-"),
    ("\u{E01}\u{E32}-", .ascending, "\u{E01}\u{E32}\u{E01}\u{E32}"),
    ("\u{E01}\u{E32}", .same, "\u{E01}\u{E32}\u{E46}"),
    ("\u{E01}\u{E32}\u{E46}", .ascending, "\u{E01}\u{E32}\u{E01}\u{E32}"),
    ("\u{E24}\u{E29}\u{E35}", .ascending, "\u{E24}\u{E45}\u{E29}\u{E35}"),
    ("\u{E26}\u{E29}\u{E35}", .ascending, "\u{E26}\u{E45}\u{E29}\u{E35}"),
    ("\u{E40}\u{E01}\u{E2D}", .ascending, "\u{E40}\u{E01}\u{E34}"),
    ("\u{E01}\u{E32}\u{E01}\u{E48}\u{E32}", .ascending, "\u{E01}\u{E49}\u{E32}\u{E01}\u{E32}"),
    ("\u{E01}.\u{E01}.", .ascending, "\u{E01}\u{E32}")]

private let thaiReorderingCases: [(String, Collator.Order, String)] = [
    ("\u{E41}c\u{301}", .same, "\u{E41}\u{107}"),
    ("\u{E41}\u{1D7CE}", .ascending, "\u{E41}\u{1D7CF}"),
    ("\u{E41}\u{1D15F}", .same, "\u{E41}\u{1D158}\u{1D165}"),
    ("\u{E41}\u{2F802}", .same, "\u{E41}\u{4E41}"),
    ("\u{E41}\u{301}", .same, "\u{E41}\u{301}"),
    ("\u{E41}\u{301}\u{316}", .same, "\u{E41}\u{316}\u{301}"),
    ("\u{E24}\u{E41}", .same, "\u{E41}\u{E24}"),
    ("\u{E3F}\u{E3F}\u{E24}\u{E41}", .same, "\u{E3F}\u{E3F}\u{E41}\u{E24}"),
    ("abc\u{E41}c\u{301}", .same, "abc\u{E41}\u{107}"),
    ("abc\u{E41}\u{1D000}", .ascending, "abc\u{E41}\u{1D001}"),
    ("abc\u{E41}\u{1D15F}", .same, "abc\u{E41}\u{1D158}\u{1D165}"),
    ("abc\u{E41}\u{2F802}", .same, "abc\u{E41}\u{4E41}"),
    ("abc\u{E41}\u{301}", .same, "abc\u{E41}\u{301}"),
    ("abc\u{E41}\u{301}\u{316}", .same, "abc\u{E41}\u{316}\u{301}"),
    ("\u{E41}c\u{301}abc", .same, "\u{E41}\u{107}abc"),
    ("\u{E41}\u{1D000}abc", .ascending, "\u{E41}\u{1D001}abc"),
    ("\u{E41}\u{1D15F}abc", .same, "\u{E41}\u{1D158}\u{1D165}abc"),
    ("\u{E41}\u{2F802}abc", .same, "\u{E41}\u{4E41}abc"),
    ("\u{E41}\u{301}abc", .same, "\u{E41}\u{301}abc"),
    ("\u{E41}\u{301}\u{316}abc", .same, "\u{E41}\u{316}\u{301}abc"),
    ("abc\u{E41}c\u{301}abc", .same, "abc\u{E41}\u{107}abc"),
    ("abc\u{E41}\u{1D000}abc", .ascending, "abc\u{E41}\u{1D001}abc"),
    ("abc\u{E41}\u{1D15F}abc", .same, "abc\u{E41}\u{1D158}\u{1D165}abc"),
    ("abc\u{E41}\u{2F802}abc", .same, "abc\u{E41}\u{4E41}abc"),
    ("abc\u{E41}\u{301}abc", .same, "abc\u{E41}\u{301}abc"),
    ("abc\u{E41}\u{301}\u{316}abc", .same, "abc\u{E41}\u{316}\u{301}abc")]

private let invalidThai = ["\u{E44}\u{E01}\u{E44}\u{E01}", "\u{E44}\u{E01}\u{E01}\u{E44}", "\u{E01}\u{E44}\u{E01}\u{E44}", "\u{E01}\u{E01}\u{E44}\u{E44}", "\u{E44}\u{E44}\u{E01}\u{E01}", "\u{E01}\u{E44}\u{E44}\u{E01}"]

/// More tests of ICU4C's thcoll.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
/// ICU4C's compareArray checks compare and the sort keys, both ways.
@Suite struct CollationThaiTestMore {
    private func compareArray(_ collator: Collator, _ cases: [(String, Collator.Order, String)]) {
        let reversed: [Collator.Order: Collator.Order] = [.ascending: .descending, .descending: .ascending, .same: .same]
        for (a, order, b) in cases {
            #expect(collator.compare(a, b) == order, "\(a) \(order) \(b)")
            #expect(collator.compare(b, a) == reversed[order], "\(b) \(reversed[order]!) \(a)")
            #expect(keyOrder(collator.sortKey(a), collator.sortKey(b)) == order, "keys: \(a) \(order) \(b)")
        }
    }

    /// Shorter words first, tone marks and other marks after letters, hyphens and the repetition mark ignored, ฤๅ and ฦๅ,
    /// reordered vowels.
    @Test func TestCornerCases() {
        compareArray(full.collationTables.collator(inLocaleIdentifier: "th"), thaiCornerCases)
    }

    /// Misplaced prevowels: sorted by code units, the strings are in a consistent order of the Thai collator. (ICU4C also
    /// runs a CollationElementIterator back and forth: object API.)
    @Test func TestInvalidThai() {
        let collator = full.collationTables.collator(inLocaleIdentifier: LocaleForm.bcp47("th_TH"))
        let sorted = invalidThai.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
        for i in sorted.indices {
            for j in (i + 1)..<sorted.count { #expect(collator.compare(sorted[i], sorted[j]) != .descending, "\(i) \(j)") }
        }
        // The order of the sorted list, as one list: no cycle.
        #expect(Set(invalidThai.sorted(by: collator.areInIncreasingOrder)).count == invalidThai.count)
    }

    /// At secondary strength around the prevowel U+0E41: compositions, supplementary characters, canonical reordering,
    /// the contraction of ฤ. (The last part, a collator from the rules "& c < ab", needs a rule builder that icu4s does
    /// not have.)
    @Test func TestReordering() {
        compareArray(full.collationTables.collator(Collator.Options(strength: .secondary), inLocaleIdentifier: "th"), thaiReorderingCases)
    }
}

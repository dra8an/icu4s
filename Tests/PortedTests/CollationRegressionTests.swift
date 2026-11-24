// ICU4C 80's collation regression tests (test/intltest/regcoll.cpp) on the module Collation, with the collators of the
// data (overnight D9). As compareArray: each comparison also through the sort keys. Left out: the parts with
// normalization off (the engine always works on NFD, decision 129: Test4114077's first table, where ICU4C keeps
// "A U+0300 U+0316" < "A U+0316 U+0300") and the tests with rules (no rule builder).

import Testing
import Collation
import TestSupport

struct CollationRegressionTests {
    private func collator(_ locale: String, _ strength: Collator.Options.Strength? = nil, _ options: Collator.Options = Collator.Options()) -> Collator {
        var options = options
        if let strength { options.strength = strength }
        return full.collationTables.collator(options, inLocaleIdentifier: locale)
    }

    private func sortKeyOrder(_ c: Collator, _ a: String, _ b: String) -> Collator.Order {
        let x = c.sortKey(a), y = c.sortKey(b)
        return x.lexicographicallyPrecedes(y) ? .ascending : x == y ? .same : .descending
    }

    /// compareArray: "a < b", "a = b", "a > b", by compare and by the sort keys.
    private func check(_ c: Collator, _ cases: [(String, Character, String)], _ sourceLocation: SourceLocation = #_sourceLocation) {
        for (a, op, b) in cases {
            let want: Collator.Order = op == "<" ? .ascending : op == ">" ? .descending : .same
            #expect(c.compare(a, b) == want, "\(a.unicodeScalars.map { $0.value }) \(op) \(b.unicodeScalars.map { $0.value })", sourceLocation: sourceLocation)
            #expect(sortKeyOrder(c, a, b) == want, "sort keys: \(a) \(op) \(b)", sourceLocation: sourceLocation)
        }
    }

    @Test func test4053636() { #expect(collator("en-US").compare("black_bird", "black") != .same) }

    @Test func test4054734() {
        check(collator("en-US", .identical), [("\u{1}", "<", "\u{2}"), ("\u{1}", "=", "\u{1}"), ("A\u{1}", ">", "~\u{2}"), ("\u{C0}", "=", "A\u{300}")])
    }

    @Test func test4054736() { check(collator("en-US", .secondary), [("\u{FB4F}", "=", "\u{5D0}\u{5DC}")]) }

    @Test func test4062418() { check(collator("fr-CA", .secondary), [("p\u{EA}che", "<", "p\u{E9}ch\u{E9}")]) }

    @Test func test4065540() { #expect(collator("en-US").compare("abcd e", "abcd f") != .same) }

    @Test func test4066696() { check(collator("fr-CA", .secondary), [("\u{E0}", ">", "\u{1FA}")]) }

    @Test func test4076676() { #expect(collator("en-US", .tertiary).compare("A\u{301}\u{302}\u{300}", "A\u{302}\u{300}\u{301}") != .same) }

    @Test func test4081866() { #expect(collator("en-US", .tertiary).compare("A\u{300}\u{316}\u{327}\u{315}", "A\u{327}\u{316}\u{315}\u{300}") == .same) }

    @Test func test4087241() {
        check(collator("da-DK", .secondary), [("z", "<", "\u{E6}"), ("a\u{308}", "<", "a\u{30A}"), ("Y", "<", "u\u{308}")])
    }

    @Test func test4087243() { check(collator("en-US", .tertiary), [("123", "=", "123\u{1}")]) }

    @Test func test4092260() { check(collator("el", .secondary), [("\u{B5}", "=", "\u{3BC}")]) }

    @Test func test4095316() { check(collator("el-GR", .secondary), [("\u{3D4}", "=", "\u{3AB}")]) }

    @Test func test4103436() { check(collator("en-US", .tertiary), [("file", "<", "file access"), ("file", "<", "fileaccess")]) }

    @Test func test4114076() { check(collator("en-US", .tertiary), [("\u{D4DB}", "=", "\u{1111}\u{1171}\u{11B6}")]) }

    /// Only the rows that hold with normalization on, which the engine always has; and the second table.
    @Test func test4114077() {
        check(collator("en-US", .tertiary), [("\u{C0}", "=", "A\u{300}"), ("p\u{EA}che", ">", "p\u{E9}ch\u{E9}"), ("\u{204}", "=", "E\u{30F}"),
                                             ("\u{1FA}", "=", "A\u{30A}\u{301}"), ("A\u{300}\u{316}", "=", "A\u{316}\u{300}")])
    }

    @Test func test4124632() { #expect(!collator("ja").sortKey("A\u{308}bc").isEmpty) }

    @Test func test4132736() {
        check(collator("fr-CA", .tertiary), [("e\u{300}e\u{301}", "<", "e\u{301}e\u{300}"), ("e\u{300}\u{301}", "<", "e\u{301}\u{300}")])
    }

    @Test func test4133509() {
        check(collator("en-US"), [("Exception", "<", "ExceptionInInitializerError"), ("Graphics", "<", "GraphicsEnvironment"), ("String", "<", "StringBuffer")])
    }

    @Test func test4139572() { #expect(!collator("es-ES", .secondary).sortKey("Nombre De Objeto").isEmpty) }

    /// A collator for every locale of the data (ICU4C: every available locale).
    @Test func test4141640() {
        for locale in full.data.locales.locales { #expect(!collator(locale).sortKey("a").isEmpty, "\(locale)") }
    }

    @Test func caseFirstCompression() {
        for caseFirst in [nil, Collator.Options.CaseFirst.upperFirst, .lowerFirst] {
            let c = collator("en-US", nil, Collator.Options(caseFirst: caseFirst))
            for length in 1...50 {
                let a = String(repeating: "a", count: length - 1) + "A", b = String(repeating: "a", count: length)
                #expect(c.compare(a, b) == sortKeyOrder(c, a, b), "\(String(describing: caseFirst)) \(length)")
            }
        }
    }

    @Test func icu21992() {
        let c = collator("bn", .tertiary, Collator.Options(ignoresPunctuation: true, maxVariable: .space))
        let a = "\u{2}\u{2000}湢", b = "ô\u{B00}\u{B03}"
        #expect(c.compare(a, b) == sortKeyOrder(c, a, b), "\(c.compare(a, b)) \(c.sortKey(a).map { String($0, radix: 16) }) \(c.sortKey(b).map { String($0, radix: 16) })")
    }
}

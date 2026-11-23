// ICU4C's tests of transliteration (test/intltest/transtst.cpp) on the module Transliteration, non-incremental only
// (ICU4C's expect also runs each case as keyboard input; incremental transliteration is not built, decision 142).
// Every transliterator of ICU4C, both directions, on 30 texts, is compared with ICU4C by Scripts/verify-icu4c.sh translit.

import Testing
import Core
import Transliteration
import TestSupport

private func rules(_ text: String) throws -> Transliterator {
    try Transliterator(rules: text, data: full.transliterationData, properties: full.propertySource)
}

private func id(_ text: String, _ direction: TransliterationDirection = .forward) throws -> Transliterator {
    try Transliterator(text, direction: direction, data: full.transliterationData, properties: full.propertySource)
}

private func expect(_ t: Transliterator, _ source: String, _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) {
    let result = t.transliterate(source)
    #expect(Array(result.unicodeScalars) == Array(expected.unicodeScalars), "\(source) → \(result), expected \(expected)", sourceLocation: sourceLocation)
}

private func expect(_ ruleText: String, _ source: String, _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) {
    do { expect(try rules(ruleText), source, expected, sourceLocation: sourceLocation) } catch {
        Issue.record("the rules failed: \(error)", sourceLocation: sourceLocation)
    }
}

@Suite struct TransliteratorTest {
    @Test func TestSimpleRules() throws {
        expect("ab>x|y;yc>z", "eabcd", "exzd")
        expect("ab>x|yzacw;za>q;qc>r;cw>n", "ab", "xyqn")
        let t = try rules("$dummy=\u{E100};$vowel=[aeiouAEIOU];$lu=[:Lu:];$vowel } $lu > '!';$vowel > '&';'!' { $lu > '^';$lu > '*';a > ERROR")
        expect(t, "abcdefgABCDEFGU", "&bcd&fg!^**!^*&")
    }

    @Test func TestCursorOffset() {
        expect("pre {alpha} post > | @ ALPHA ;eALPHA > beta ;pre {beta} post > BETA @@ | ;post > xyz",
               "prealphapost prebetapost", "prbetaxyz preBETApost")
    }

    @Test func TestSegments() {
        expect("([a-z]) '.' ([0-9]) > $2 '-' $1", "abc.123.xyz.456", "ab1-c23.xy4-z56")
        expect("(([a-z])([0-9])) > $1 '.' $2 '.' $3;", "a1 b2", "a1.a.1 b2.b.2")
    }

    @Test func TestQuantifier() {
        expect("a+ {b} > | @@ c; A > a; (a+ c) > '(' $1 ')';", "AAAAAb", "aaa(aac)")
        expect("{b} a+ > c @@ |; (a+) > '(' $1 ')';", "baaaaa", "caa(aaa)")
        expect("{(b)} a+ > $1 @@ |; (a+) > '(' $1 ')';", "baaaaa", "baa(aaa)")
        expect("{b} a+ > c @@ |; x > y; a > A;", "baxx", "cayy")
        expect("(ab)? c > d;", "c abc ababc", "d d abd")
        expect("(ab)+ {x} > '(' $1 ')';", "x abx ababxy", "x ab(ab) abab(ab)y")
        expect("b+ > x;", "ac abc abbc abbbc", "ac axc axc axc")
        expect("[abc]+ > x;", "qac abrc abbcs abtbbc", "qx xrx xs xtx")
        expect("q{(ab)+} > x;", "qa qab qaba qababc qaba", "qa qx qxa qxc qxa")
        expect("q(ab)* > x;", "qa qab qaba qababc", "xa x xa xc")
        expect("q(ab)* > '(' $1 ')';", "qa qab qaba qababc", "()a (ab) (ab)a (ab)c")
        expect("'ab'+ > x;", "bb ab ababb", "bb x xb")
        expect("$var = ab; $var+ > x;", "bb ab ababb", "bb x xb")
    }

    @Test func TestAnchors() {
        expect("^a  > 0; a$ > 2 ; a > 1;", "aaa", "012")
        expect("$s=[z$]; $s{a>0; a}$s>2; a>1;", "aaa", "012")
        expect("^ab  > 01 ; ab  > |8 ;  b  > k ; 8x$ > 45 ; 8x  > 77 ;", "ababbabxabx", "018k7745")
        expect("$s = [z$] ;$s{ab    > 01 ;   ab    > |8 ;    b    > k ;   8x}$s > 45 ;   8x    > 77 ;", "abzababbabxzabxabx", "01z018k45z01x45")
    }

    @Test func TestFunction() throws {
        let t = try rules("([:Lu:]) > $1 '(' &Lower( $1 ) '=' &Hex( &Any-Lower( $1 ) ) ')';")
        expect(t, "The Quick Brown Fox", "T(t=\\u0074)he Q(q=\\u0071)uick B(b=\\u0062)rown F(f=\\u0066)ox")
    }

    @Test func TestCaseMap() throws {
        expect(try id("Any-Upper[^xyzXYZ]"), "The quick brown fox jumped over the lazy dogs.", "THE QUICK BROWN FOx JUMPED OVER THE LAzy DOGS.")
        expect(try id("Any-Lower[^xyzXYZ]"), "The quIck brown fOX jUMPED OVER THE LAzY dogs.", "the quick brown foX jumped over the lazY dogs.")
        expect(try id("Any-Title[^xyzXYZ]"), "the quick brown foX can't jump over the laZy dogs.", "The Quick Brown FoX Can't Jump Over The LaZy Dogs.")
    }

    @Test func TestCompoundFilter() throws {
        // ICU4C adopts the filter [^A] after making the transliterator; here it is the global filter of the identifier.
        expect(try id("[^A]; Greek-Latin; Latin-Greek; Lower"), "BA\u{039A}\u{0391}", "\u{03B2}A\u{03BA}\u{03B1}")
    }

    @Test func TestPatternWhiteSpace() {
        expect("a > \u{200E} b;", "a", "b")
    }

    @Test func TestVariableRange() {
        // ICU4C: the rules must fail, as "a", "b" and "q" are in the variable range 0x70..0x72 or need stand-ins there.
        #expect(throws: TransliterationError.self) { try rules("use variable range 0x70 0x72; a > A; b > B; q > Q;") }
    }

    @Test func TestInverse() throws {
        // The special inverses (TransliteratorIDParser): Lower for Upper, Null for a script, NFD for NFC.
        #expect(try id("Any-Upper").inverse().identifier == "Any-Lower")
        #expect(try id("NFC", .reverse).identifier == "NFD")
        expect(try id("Latin-Greek", .reverse), "\u{03B1}\u{03B2}\u{03B3}", "abg")
    }

    /// The error's index in the caller's rules (decision 159); nil for an identifier.
    @Test func errorIndex() throws {
        let text = "a > b;\n$undefined > c;"
        do {
            _ = try rules(text)
            Issue.record("no error")
        } catch let error as TransliterationError {
            // In the second rule, which names a variable that no rule defines.
            let index = try #require(error.index)
            let secondRule = text.firstIndex(of: "$")!
            #expect(index >= secondRule && index < text.endIndex, "\(error.message) at \(text.unicodeScalars.distance(from: text.startIndex, to: index))")
        }
        do {
            _ = try id("No-Such")
            Issue.record("no error")
        } catch let error as TransliterationError {
            #expect(error.index == nil)
        }
    }
}

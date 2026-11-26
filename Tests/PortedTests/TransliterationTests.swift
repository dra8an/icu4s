// ICU4C's tests of transliteration (test/intltest/transtst.cpp) on the module Transliteration, non-incremental only
// (ICU4C's expect also runs each case as keyboard input; incremental transliteration is not built, decision 142).
// Every transliterator of ICU4C, both directions, on 30 texts, is compared with ICU4C by Scripts/verify-icu4c.sh translit.

import Testing
import Core
import Transliteration
import Normalization
import CaseMapping
import UnicodeSets
import Foundation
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

/// Rules read in a direction.
private func rules(_ text: String, _ direction: TransliterationDirection) throws -> Transliterator {
    try Transliterator(rules: text, direction: direction, data: full.transliterationData, properties: full.propertySource)
}

/// More tests of ICU4C's transtst.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
/// Transliterators that ICU4C builds from objects (CompoundTransliterator, adoptFilter) are made from the identifiers
/// that name the same thing.
@Suite struct TransliteratorTestMore {
    @Test func TestRuleBasedInverse() throws {
        let text = "abc>zyx;ab>yz;bc>zx;ca>xy;a>x;b>y;c>z;abc<zyx;ab<yz;bc<zx;ca<xy;a<x;b<y;c<z;"
        let forward = try rules(text, .forward), reverse = try rules(text, .reverse)
        for (a, b) in [("a", "x"), ("abcacab", "zyxxxyy"), ("caccb", "xyzzy")] {
            expect(forward, a, b)
            expect(reverse, b, a)
        }
    }

    @Test func TestCompoundKana() throws {
        expect(try id("Latin-Hiragana;Hiragana-Latin"), "aaaaa", "aaaaa")
    }

    @Test func TestCompoundHex() throws {
        let a = try id("Any-Hex"), b = try id("Hex-Any")
        expect(a, "01", "\\u0030\\u0031")
        expect(b, "\\u0030\\u0031", "01")
        expect(try id("Any-Hex;Hex-Any"), "abcde", "abcde")
        let hex = a.transliterate("abcde")
        expect(try id("Hex-Any;Any-Hex"), hex, hex)
    }

    /// ICU4C adopts a filter that skips "c"; here the filter is in the identifier.
    @Test func TestFiltering() throws {
        expect(try id("[^c]Any-Hex"), "abcde", "\\u0061\\u0062c\\u0064\\u0065")
    }

    @Test func TestInlineSet() {
        expect("{ [:Ll:] } x > y; [:Ll:] > z;", "aAbxq", "zAyzz")
        expect("a[0-9]b > qrs", "1a7b9", "1qrs9")
        expect("$digit = [0-9];$alpha = [a-zA-Z];$alphanumeric = [$digit $alpha];$special = [^$alphanumeric];$alphanumeric > '-';$special > '*';",
               "thx-1138", "---*----")
    }

    @Test func TestPatternQuoting() {
        expect("\u{4E01}>'[male adult]'", "\u{4E01}", "[male adult]")
    }

    /// Greek-Latin without marks on sigma-upsilon-nu, and small rules in reverse. (ICU4C also checks the case of the
    /// Greek month names in Latin, with DateFormatSymbols: not ported.)
    @Test func TestJ277() throws {
        let gl = try id("Greek-Latin; NFD; [:M:]Remove; NFC")
        let syn = "\u{3C3}\u{3C5}\u{3BD}", sayn = "\u{3C3}\u{3B1}\u{3C5}\u{3BD}"
        expect(gl, syn, "syn")
        expect(gl, sayn, "saun")
        let mini = try rules("$alpha   = \u{3B1};$nu      = \u{3BD};$sigma   = \u{3C3};$ypsilon = \u{3C5};$vowel   = [aeiouAEIOU$alpha$ypsilon];s <>           $sigma;a <>           $alpha;u <>  $vowel { $ypsilon;y <>           $ypsilon;n <>           $nu;", .reverse)
        expect(mini, syn, "syn")
        expect(mini, sayn, "saun")
    }

    @Test func TestJ243() throws {
        expect(try id("Hex-Any"), "\\u0041+\\U00000042,U+0043uU+0044z", "A+B,CuDz")
    }

    @Test func TestJ329() {
        #expect((try? rules("a > b; c > d")) != nil)
        #expect((try? rules("a > b; no operator; c > d")) == nil)
    }

    @Test func TestArbitraryVariableValues() {
        expect("$abe = ab;$pat = x[yY]z;$ll  = [a-z];$llZ = [$ll];$llY = [$ll Y];$emp = ;$abe > ABE;$pat > END;$llZ > 1;$llY > 2;7$emp 8 > 9;",
               "ab xYzxyz stY78", "ABE ENDEND 1129")
    }

    @Test func TestHiraganaKatakana() throws {
        let hk = try id("Hiragana-Katakana"), kh = try id("Katakana-Hiragana")
        expect(hk, "\u{3042}\u{3090}\u{3099}\u{3092}\u{3050}", "\u{30A2}\u{30F8}\u{30F2}\u{30B0}")
        expect(kh, "\u{30A2}\u{30F8}\u{30F2}\u{30B0}", "\u{3042}\u{3090}\u{3099}\u{3092}\u{3050}")
        expect(kh, "\u{30DC}\u{30F6}\u{30C0}\u{30FC}\u{30F3}\u{30FC}", "\u{307C}\u{3051}\u{3060}\u{3042}\u{3093}\u{30FC}")
    }
}

/// The error of rules that cannot be read; nil when they can.
private func ruleError(_ text: String) -> TransliterationError? {
    do { _ = try Transliterator(rules: text, data: full.transliterationData, properties: full.propertySource); return nil } catch { return error as? TransliterationError }
}

@Suite struct TransliteratorTestMore2 {
    @Test func TestInterIndic() throws {
        let dg = try id("Devanagari-Gujarati")
        #expect(dg.identifier == "Devanagari-Gujarati")
        expect(dg, "\u{901}\u{90B}\u{925}", "\u{A81}\u{A8B}\u{AA5}")
    }

    @Test func TestFilterIDs() throws {
        let cases = [("[aeiou]Any-Hex", "[aeiou]Hex-Any", "quizzical", "q\\u0075\\u0069zz\\u0069c\\u0061l"),
                     ("[aeiou]Any-Hex;[^5]Hex-Any", "[^5]Any-Hex;[aeiou]Hex-Any", "quizzical", "q\\u0075izzical"),
                     ("[abc]Null", "[abc]Null", "xyz", "xyz")]
        for (identifier, inverse, source, expected) in cases {
            let t = try id(identifier)
            expect(t, source, expected)
            #expect(t.identifier == identifier)
            #expect(try t.inverse().identifier == inverse, "\(identifier)")
        }
    }

    @Test func TestLiberalizedID() throws {
        for (identifier, expected) in [("latin-greek", nil), ("  Null  ", "Null"), (" Latin[a-z]-Greek  ", "[a-z]Latin-Greek"), ("  null  ; latin-greek  ", nil)] as [(String, String?)] {
            let t = try id(identifier)
            if let expected { #expect(t.identifier == expected, "\(identifier)") }
        }
    }

    /// Latin-Hangul in reverse is Hangul-Latin (JB#912); a compound with an invalid source-target fails.
    @Test func TestCreateInstance() throws {
        #expect(try id("Latin-Hangul", .reverse).identifier == "Hangul-Latin")
        for identifier in ["InvalidSource-InvalidTarget", "Hex-Any;InvalidSource-InvalidTarget", "InvalidSource-InvalidTarget;Hex-Any"] {
            for direction in [TransliterationDirection.forward, .reverse] { #expect((try? id(identifier, direction)) == nil, "\(identifier)") }
        }
    }

    @Test func TestRemove() throws {
        let t = try id("Remove[abc]")
        expect(t, "Able bodied baker's cats", "Ale odied ker's ts")
        let copy = t
        expect(copy, "Able bodied baker's cats", "Ale odied ker's ts")
    }

    /// The case with a position that limits the range is ICU4C's incremental API (not built).
    @Test func TestContext() {
        expect("ab{c} > z;", "xadabdabcy", "xadabdabzy")
    }

    @Test func TestNullInverse() throws {
        #expect(try id("Null").inverse().identifier == "Null")
    }

    @Test func TestAliasInverseID() throws {
        #expect(try id("Latin-Hangul").inverse().identifier == "Hangul-Latin")
    }

    @Test func TestCompoundInverseID() throws {
        #expect(try id("Latin-Jamo;NFC(NFD)").inverse().identifier == "NFD(NFC);Jamo-Latin")
    }

    @Test func TestCompoundInverse() throws {
        #expect(try id("Greek-Latin; Title()", .reverse).identifier == "(Title);Latin-Greek")
    }

    @Test func TestUndefinedVariable() {
        #expect(ruleError("$initial } a <> \u{1161};") != nil)
    }

    @Test func TestEmptyContext() {
        expect(" { a } > b;", "xay a ", "xby b ")
    }

    @Test func TestNFDChainRBT() throws {
        expect(try rules("::NFD; aa > Q; a > q;"), "aa", "Q")
    }

    @Test func TestTitleAccents() throws {
        expect(try id("Title"), "a\u{300}b can't abe", "A\u{300}b Can't Abe")
    }

    /// A set on the output side is an error.
    @Test func TestOutputSet() {
        #expect(ruleError("$set = [a-cm-n]; b > $set;") != nil)
    }

    /// "a}b{c>d;" is an error, in the rule (ICU4C's parse error context holds it).
    @Test func TestInvalidPostContext() {
        let text = "a}b{c>d;"
        let error = ruleError(text)
        #expect(error != nil)
        if let index = error?.index { #expect(index <= text.endIndex) }
    }

    /// An anchored rule does not mask the plain one.
    @Test func TestAnchorMasking() {
        #expect(ruleError("^a > Q; a > q;") == nil)
    }
}

@Suite struct TransliteratorTestMore3 {
    /// A copy works after the original is gone.
    @Test func TestCopyJ476() throws {
        var copy: Transliterator? = nil
        do {
            let t1 = try rules("a>A;b>B;'foo'+>'bar'")
            copy = t1
            expect(t1, "abcfoofoo", "ABcbar")
        }
        expect(copy!, "abcfoofoo", "ABcbar")
    }

    /// Multiple or misplaced global filters are refused; compounds with a global and an inverse filter, as identifiers and
    /// as rules.
    @Test func TestCompoundFilterID() throws {
        #expect((try? id("[abc]; [abc]")) == nil)
        #expect((try? id("Latin-Greek; [abc];")) == nil)
        expect(try id("[b]; Latin-Greek; Upper; ([xyz])"), "abc", "a\u{392}c")
        expect(try id("[b]; (Lower); Latin-Greek; Upper(); ([\u{392}])", .reverse), "\u{391}\u{392}\u{393}", "\u{391}b\u{393}")
        expect(try rules("#\n::[b]; ::Latin-Greek; ::Upper; ::([xyz]);", .forward), "abc", "a\u{392}c")
        expect(try rules("#\n::[b]; ::(Lower); ::Latin-Greek; ::Upper(); ::([\u{392}]);", .reverse), "\u{391}\u{392}\u{393}", "\u{391}b\u{393}")
    }

    @Test func TestPropertySet() {
        expect("a>A; \\p{Lu}>x; \\p{ANY}>y;", "abcDEF", "Ayyxxx")
        expect("(.+)>'[' $1 ']';", " a stitch \n in time \r saves 9", "[ a stitch ]\n[ in time ]\r[ saves 9]")
    }

    /// ICU4C builds a compound of a_to_A, NFD and A_to_b under the filter [:Ll:] from objects; here it is the same as rules.
    @Test func TestNewEngine() throws {
        expect(try id("Latin-Hiragana"), "a\u{3042}\u{30A2}", "\u{3042}\u{3042}\u{30A2}")
        expect(try rules("::[:Ll:]; a > A; ::NFD; A > b;"), "aAaA", "bAbA")
        expect("$smooth = x; $macron = q; [:^L:] { ([aeiouyAEIOUY] $macron?) } [^aeiouyAEIOUY$smooth$macron] > | $1 $smooth ;", "a", "ax")
        expect("$ddot = \u{308} ;$lcgvowel = [\u{3B1}\u{3B5}\u{3B7}\u{3B9}\u{3BF}\u{3C5}\u{3C9}] ;$rough = \u{314} ;($lcgvowel+ $ddot?) $rough > h | $1 ;\u{3B1} <> a ;$rough <> h ;",
               "\u{3B1}\u{314}", "ha")
    }

    /// Quantified segments. (ICU4C's toRules of two of the rules is not built.)
    @Test func TestQuantifiedSegment() {
        expect("([abc]+) > x $1 x;", "cba", "xcbax")
        expect("([abc])+ > x $1 x;", "cba", "xax")
        expect("([abc])+ { q > x $1 x;", "cbaq", "cbaxax")
        expect("{q} ([a-d])+ > '(' $1 ')';", "ddqcba", "dd(a)cba")
    }
}

@Suite struct TransliteratorTestMore4 {
    @Test func TestLocaleInstantiation() throws {
        expect(try id("ru_RU-Latin"), "\u{430}", "a")
        expect(try id("en-el"), "a", "\u{3B1}")
    }

    @Test func TestLocaleResource() throws {
        for (identifier, source, expected) in [("Latin-el", "b", "\u{3BC}\u{3C0}"), ("Latin-Greek", "b", "\u{3B2}"), ("Greek-Latin/UNGEGN", "\u{3B2}", "v"),
                                               ("el-Latin", "\u{3B2}", "v"), ("Greek-Latin", "\u{3B2}", "b")] {
            expect(try id(identifier), source, expected)
        }
    }

    /// The error of "d << b" on the third line is in that rule; a rule masked by an earlier one ("a>x" before "ab>y") is
    /// an error (U_RULE_MASK_ERROR).
    @Test func TestParseError() {
        let text = "a > b;\n# more stuff\nd << b;"
        let error = ruleError(text)
        #expect(error != nil)
        if let index = error?.index { #expect(index >= text.range(of: "d << b")!.lowerBound, "\(text[index...])") }
        #expect(ruleError("a>x;\n# more stuff\nab>y;") != nil)
    }

    @Test func TestEscape() throws {
        expect(try id("Hex-Any"), "\\x{40}\\U00000031&#x32;&#81;", "@12Q")
        expect(try id("Any-Hex/C"), "A\u{10BEEF}\u{FEED}", "\\u0041\\U0010BEEF\\uFEED")
        expect(try id("Any-Hex/Java"), "A\u{10BEEF}\u{FEED}", "\\u0041\\uDBEF\\uDEEF\\uFEED")
        expect(try id("Any-Hex/Perl"), "A\u{10BEEF}\u{FEED}", "\\x{41}\\x{10BEEF}\\x{FEED}")
    }

    /// A back-reference without a segment is an error (and &hex/unicode and &name, which the second rules use).
    @Test func TestInvalidBackRef() {
        #expect(ruleError(". > $1;") != nil)
        #expect(ruleError("(.) <> &hex/unicode($1) &name($1); . > $1; [{}] >\u{20};") != nil)
    }

    @Test func TestMulticharStringSet() {
        expect("       [{aa}]       > x;         a          > y;       [b{bc}]      > z;[{gd}] { e          > q;         e } [{fg}] > r;",
               "a aa ab bc d gd de gde gdefg ddefg", "y x yz z d gd de gdq gdqfg ddrfg")
        expect("    [a {ab} {abc}]    > x;           b          > y;           c          > z; q [t {st} {rst}] { e > p;",
               "a ab abc qte qste qrste", "x x x qtp qstp qrstp")
    }

    @Test func TestAnyX() throws {
        expect(try id("Any-Latin"), "greek:\u{3B1}\u{3B2}\u{3BA}\u{391}\u{392}\u{39A} hiragana:\u{3042}\u{3076}\u{304F} cyrillic:\u{430}\u{431}\u{446}",
               "greek:abkABK hiragana:abuku cyrillic:abc")
    }
}

@Suite struct TransliteratorTestMore5 {
    /// Devanagari-Gurmukhi of U+0902 after each vowel (tippi U+0A02) and after each consonant (bindi U+0A70).
    @Test func TestGurmukhiDevanagari() throws {
        let t = try id("Devanagari-Gurmukhi")
        let vowels = Array(0x905...0x90A) + [0x90F, 0x910, 0x913, 0x914] + Array(0x93E...0x942) + [0x947, 0x948, 0x94B, 0x94C, 0x94D]
        for c in vowels {
            expect(t, String(Unicode.Scalar(UInt32(c))!) + "\u{902}", String(Unicode.Scalar(UInt32(c + 0x100))!) + "\u{A02}")
        }
        for c in Array(0x915...0x928) + Array(0x92A...0x930) {
            expect(t, String(Unicode.Scalar(UInt32(c))!) + "\u{902}", String(Unicode.Scalar(UInt32(c + 0x100))!) + "\u{A70}")
        }
    }

    @Test func TestHalfwidthFullwidth() throws {
        let h = "\u{FFE9}\u{FFEA}\u{FFEB}\u{FFEC}\u{61}\u{FF71}\u{AF}\u{20}", f = "\u{2190}\u{2191}\u{2192}\u{2193}\u{FF41}\u{30A2}\u{FFE3}\u{3000}"
        expect(try id("Halfwidth-Fullwidth"), h, f)
        expect(try id("Fullwidth-Halfwidth"), f, h)
    }

    /// The arrows U+2192, U+2190, U+2194 in rules. (The second case, U+2206 as "&" with &Name, needs the character
    /// names in rules: not built.)
    @Test func TestAlternateSyntax() {
        expect("a \u{2192} x; b \u{2190} y; c \u{2194} z", "abc", "xbz")
    }

    /// Rule sets with :: blocks (BEGIN_END_TEST_CASES), and the last one in reverse.
    @Test func TestBeginEnd() throws {
        let cases: [(String, String, String)] = [
        ("abc > xy;aba > z;", "abc ababc aba", "xy zbc z"),
        ("abc > xy;::Null;aba > z;", "abc ababc aba", "xy abxy z"),
        ("::Upper;ABC > xy;AB > x;C > z;::Upper;XYZ > p;XY > q;Z > r;::Upper;", "abccabaacababcbc", "PXAARXQBR"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ws $delim* > ' ';'-' $delim* > '-';", "e   e - e---e-  e", "e e e-e-e"),
        ("::Null;$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ws $delim* > ' ';'-' $delim* > '-';", "e   e - e---e-  e", "e e e-e-e"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ws $delim* > ' ';'-' $delim* > '-';::Null;", "e   e - e---e-  e", "e e e-e-e"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];::Null;$ws $delim* > ' ';'-' $delim* > '-';", "e   e - e---e-  e", "e e e-e-e"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ab = [ab];::Null;$ws $delim* > ' ';'-' $delim* > '-';::Null;$ab { ' ' } $ab > '-';c { ' ' > ;::Null;'a-a' > a\\%|a;", "e   e - e---e-  e", "e e e-e-e"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ab = [ab];::Null;$ws $delim* > ' ';'-' $delim* > '-';::Null;$ab { ' ' } $ab > '-';c { ' ' > ;::Null;'a-a' > a\\%|a;", "a    a    a    a", "a%a%a%a"),
        ("$ws = [[:Separator:][\\u0009-\\u000C]$];$delim = [\\-$ws];$ab = [ab];::Null;$ws $delim* > ' ';'-' $delim* > '-';::Null;$ab { ' ' } $ab > '-';c { ' ' > ;::Null;'a-a' > a\\%|a;", "a a-b c b a", "a%a-b cb-a"),
        ("::[abc];abc > xy;::Null;aba > yz;::Upper;", "abc xy ababc xyz aba", "XY xy ABXY xyz YZ"),
        ("::[abc];abc <> xy;::Null;aba <> yz;::Upper(Lower);::([XYZ]);", "abc xy ababc xyz aba", "XY xy ABXY xyz YZ")]
        for (ruleText, source, expected) in cases { expect(ruleText, source, expected) }
        expect(try rules(cases[11].0, .reverse), "xy XY XYZ yz YZ", "xy abc xaba yz aba")
    }
}

@Suite struct TransliteratorTestMore6 {
    private let dee = "\u{1043C}", DEE = "\u{10414}"  // Deseret small and capital letter DEE

    /// Normalization, case and Greek-Latin special cases. The cases whose expected value is empty compare with the
    /// normalizer or the case mapper (en-US), as ICU4C does. ICU4C registers transliterators of its own (Any-Dev1, Any-Dev2,
    /// Greek-Latin/FAKE: object API); here their rules run as rules.
    @Test func TestSpecialCases() throws {
        let mapper = full.caseMapData.caseMapper()
        let normalizers: [String: (String) -> String] = [
            "NFD": full.canonicalNormalization.decomposingNormalizer().normalize, "NFC": full.canonicalNormalization.composingNormalizer().normalize,
            "NFKD": full.compatibilityNormalization.decomposingNormalizer().normalize, "NFKC": full.compatibilityNormalization.composingNormalizer().normalize]
        let text = "a\u{300} \u{E0} \u{1100}\u{1161} \u{FF76}\u{FF9E}\u{3D3}"
        for name in ["NFD", "NFC", "NFKD", "NFKC"] { expect(try id(name), text, normalizers[name]!(text)) }
        expect(try id("Greek-Latin/UNGEGN"), "(\u{3BC}\u{3C0})", "(b)")
        expect("[^[:L:][:M:]] { \u{3BC}\u{3C0} > b ; \u{3BC}\u{3C0} } [^[:L:][:M:]] > b ; [^[:L:][:M:]] { [\u{39C}\u{3BC}][\u{3A0}\u{3C0}] > B ; [\u{39C}\u{3BC}][\u{3A0}\u{3C0}] } [^[:L:][:M:]] > B ;",
               "(\u{3BC}\u{3C0})", "(b)")
        expect("::NFD; x > X; y > Y; ::Null; XY > Z; ::NFC;", "xy", "Z")
        let cased = "ab'cD \u{FB00}i\u{131}I\u{130} \u{1C7}\u{1C8}\u{1C9} " + dee + DEE
        expect(try id("Title"), "ab'cD ffi\u{131}I\u{130} \u{1C7}\u{1C8}\u{1C9} " + dee + DEE, "Ab'cd Ffi\u{131}ii\u{307} \u{1C8}\u{1C9}\u{1C9} " + DEE + dee)
        expect(try id("Upper"), cased, "AB'CD FFIII\u{130} \u{1C7}\u{1C7}\u{1C7} " + DEE + DEE)
        expect(try id("Lower"), cased, "ab'cd \u{FB00}i\u{131}ii\u{307} \u{1C9}\u{1C9}\u{1C9} " + dee + dee)
        expect(try id("Upper"), cased, mapper.uppercase(cased, locale: "en-US"))
        expect(try id("Lower"), cased, mapper.lowercase(cased, locale: "en-US"))
        for name in ["Greek-Latin/UNGEGN", "Greek-Latin"] { expect(try id(name), "\u{3C3} \u{3C3}\u{3C2} \u{3C2}\u{3C3}", "s ss s\u{331}s\u{331}") }
        for name in ["Latin-Greek/UNGEGN", "Latin-Greek"] { expect(try id(name), "s ss s\u{331}s\u{331}", "\u{3C3} \u{3C3}\u{3C2} \u{3C2}\u{3C3}") }
        expect(try id("Upper"), "tat\u{2B9}\u{E2}na", "TAT\u{2B9}\u{C2}NA")
        expect(try id("Lower"), "TAT\u{2B9}\u{C2}NA", "tat\u{2B9}\u{E2}na")
        expect(try id("Title"), "tat\u{2B9}\u{E2}na", "Tat\u{2B9}\u{E2}na")
    }

    /// The case mapping of Deseret (supplementary) letters: title, upper, lower.
    @Test func TestSurrogateCasing() {
        let mapper = full.caseMapData.caseMapper(), titles = full.titleCaseMapData.titlecaseMapper()
        #expect(Array(titles.titlecaseSegment(dee).unicodeScalars) == Array(DEE.unicodeScalars))
        #expect(Array(mapper.uppercase(dee + DEE).unicodeScalars) == Array((DEE + DEE).unicodeScalars))
        #expect(Array(mapper.lowercase(dee + DEE).unicodeScalars) == Array((dee + dee).unicodeScalars))
    }

    /// Identifier forms: their identifiers and their inverses' identifiers; the invalid forms fail.
    @Test func TestIDForms() throws {
        let valid: [(String, String?, String)] = [("NFC", nil, "NFD"), ("nfd", nil, "NFC"), ("Any-NFKD", nil, "Any-NFKC"), ("Null", nil, "Null"),
            ("-nfkc", "nfkc", "NFKD"), ("-nfkc/", "nfkc", "NFKD"), ("Latin-Greek/UNGEGN", nil, "Greek-Latin/UNGEGN"),
            ("Greek/UNGEGN-Latin", "Greek-Latin/UNGEGN", "Latin-Greek/UNGEGN"), ("Bengali-Devanagari/", "Bengali-Devanagari", "Devanagari-Bengali")]
        for (identifier, expected, inverse) in valid {
            let t = try id(identifier)
            #expect(t.identifier == (expected ?? identifier), "\(identifier)")
            #expect(try t.inverse().identifier == inverse, "\(identifier)")
        }
        for identifier in ["Source-", "Source/Variant-", "Source-/Variant", "/Variant", "/Variant-", "-/Variant", "-/", "-", "/"] {
            #expect((try? id(identifier)) == nil, "\(identifier)")
        }
    }
}

/// The script values of ppucd.txt: short name, long name.
private func scriptNames() throws -> [(String, String)] {
    let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/ppucd.txt"
    return try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n").filter { $0.hasPrefix("value;sc;") }.map {
        let fields = $0.split(separator: ";")
        return (String(fields[2]), String(fields[3]))
    }
}

@Suite struct TransliteratorTestMore7 {
    /// Rules with :: blocks and a filtered Upper; the inverse identifier of "Upper(Lower);(NFKC)". (ICU4C's toRules is
    /// not built.)
    @Test func TestCompoundRBT() throws {
        expect(try rules("::Hex-Any;\n::Any-Lower;\na > '.A.';\nb > '.B.';\n::[^t]Any-Upper;"), "\\u0043at in the hat, bat on the mat",
               "C.A.t IN tHE H.A.t, .B..A.t ON tHE M.A.t")
        let t = try id("Upper(Lower);(NFKC)")
        #expect(t.identifier == "Upper(Lower);(NFKC)")
        #expect(try t.inverse().identifier == "NFKC();Lower(Upper)")
    }

    /// Supplementary characters in variables, sets and segments, and the Hex forms. (Any-Name needs the character names
    /// in transliterators: not built.)
    @Test func TestSupplemental() throws {
        expect("$a=\u{10300}; $s=[\u{10300}-\u{10323}];a > $a; $s > i;", "ab\u{1030F}x", "\u{10300}bix")
        expect("$a=[a-z\u{10300}-\u{10323}];$b=[A-Z\u{10400}-\u{1044D}];($a)($b) > $2 $1;",
               "aB\u{10300}\u{10400}c\u{10401}\u{10301}D", "Ba\u{10400}\u{10300}\u{10401}cD\u{10301}")
        expect("$a=[a\u{10300}-\u{10323}];$a {x} > | @ \u{10400};{$a} [^\\u0000-\\uFFFF] > y;", "kax\u{10300}xm", "ky\u{10400}y\u{10400}m")
        let text = "\u{10330}\u{10FF00}\u{E0061}\u{A0}"
        for (identifier, expected) in [("Any-Hex/Unicode", "U+10330U+10FF00U+E0061U+00A0"), ("Any-Hex/C", "\\U00010330\\U0010FF00\\U000E0061\\u00A0"),
                                       ("Any-Hex/Perl", "\\x{10330}\\x{10FF00}\\x{E0061}\\x{A0}"), ("Any-Hex/Java", "\\uD800\\uDF30\\uDBFF\\uDF00\\uDB40\\uDC61\\u00A0"),
                                       ("Any-Hex/XML", "&#x10330;&#x10FF00;&#xE0061;&#xA0;"), ("Any-Hex/XML10", "&#66352;&#1113856;&#917601;&#160;"),
                                       ("[\\U000E0000-\\U000E0FFF] Remove", "\u{10330}\u{10FF00}\u{A0}")] {
            let t = try id(identifier)
            expect(t, text, expected)
            // Not in ICU4C's test: the inverse (Hex-Any) gives the text back.
            if identifier.hasPrefix("Any-Hex") { expect(try t.inverse(), expected, text) }
        }
    }

    /// "[:Script:];NFD" with the long and the short name of every script that has code points.
    @Test func TestAllCodepoints() throws {
        var made = 0
        for (short, long) in try scriptNames() {
            guard let set = try? UnicodeSet(pattern: "[:sc=\(short):]", properties: full.propertySource), !set.isEmpty else { continue }
            for name in Set([short, long]) {
                #expect((try? id("[:\(name):];NFD")) != nil, "\(name)")
                made += 1
            }
        }
        #expect(made > 250, "\(made)")
    }

    /// Any-Latin on 5 alphabetic letters of every script (ICU4C only runs it, without a check of the result).
    @Test func TestAny() throws {
        var text = ""
        for (short, _) in try scriptNames() {
            guard let set = try? UnicodeSet(pattern: "[[:sc=\(short):]&[:alphabetic:]]", properties: full.propertySource) else { continue }
            for c in set.ranges.lazy.flatMap({ $0 }).prefix(5) { text.unicodeScalars.append(Unicode.Scalar(c)!) }
        }
        #expect(text.unicodeScalars.count > 500)
        #expect(!(try id("Any-Latin")).transliterate(text).isEmpty)
    }

    @Test func TestBasicTransliteratorEvenWithoutData() throws {
        let text = "\u{124}e\u{301} \u{FB01}nd x"
        let cases = [("NFD", "H\u{302}e\u{301} \u{FB01}nd x"), ("NFC", "\u{124}\u{E9} \u{FB01}nd x"), ("NFKD", "H\u{302}e\u{301} find x"),
                     ("NFKC", "\u{124}\u{E9} find x"), ("Hex-Any", "\u{124}e\u{301} \u{FB01}nd x"), ("Lower", "\u{125}e\u{301} \u{FB01}nd x"),
                     ("[:^L:]Remove", "\u{124}e\u{FB01}ndx"), ("NFD; [x]Remove", "H\u{302}e\u{301} \u{FB01}nd "), ("Lower; NFKD;", "h\u{302}e\u{301} find x"),
                     ("Lower; NFKD; [:^L:]Remove; NFC;", "hefindx"), ("[:Nonspacing Mark:] Remove;", "\u{124}e \u{FB01}nd x"),
                     ("NFD; [:Nonspacing Mark:] Remove; NFC;", "He \u{FB01}nd x")]
        for (identifier, expected) in cases { expect(try id(identifier), text, expected) }
        for ruleText in ["::Lower; ::NFKD;", "::Lower; ::NFKD; ::[:^L:]Remove; ::NFC;", "::[:Nonspacing Mark:] Remove;", "::NFD; ::[:Nonspacing Mark:] Remove; ::NFC;"] {
            #expect((try? rules(ruleText)) != nil, "\(ruleText)")
        }
    }
}

@Suite struct TransliteratorTestMore8 {
    /// NFD, NFC, NFKD and NFKC: input, decomposed, composed.
    @Test func TestNormalizationTransliterator() throws {
        let canon: [(String, String, String)] = [
        ("cat", "cat", "cat"),
        ("\u{E0}ardvark", "a\u{300}ardvark", "\u{E0}ardvark"),
        ("\u{1E0A}", "D\u{307}", "\u{1E0A}"),
        ("D\u{307}", "D\u{307}", "\u{1E0A}"),
        ("\u{1E0C}\u{307}", "D\u{323}\u{307}", "\u{1E0C}\u{307}"),
        ("\u{1E0A}\u{323}", "D\u{323}\u{307}", "\u{1E0C}\u{307}"),
        ("D\u{307}\u{323}", "D\u{323}\u{307}", "\u{1E0C}\u{307}"),
        ("\u{1E10}\u{307}\u{323}", "D\u{327}\u{323}\u{307}", "\u{1E10}\u{323}\u{307}"),
        ("D\u{307}\u{328}\u{323}", "D\u{328}\u{323}\u{307}", "\u{1E0C}\u{328}\u{307}"),
        ("\u{1E14}", "E\u{304}\u{300}", "\u{1E14}"),
        ("\u{112}\u{300}", "E\u{304}\u{300}", "\u{1E14}"),
        ("\u{C8}\u{304}", "E\u{300}\u{304}", "\u{C8}\u{304}"),
        ("\u{212B}", "A\u{30A}", "\u{C5}"),
        ("\u{C5}", "A\u{30A}", "\u{C5}"),
        ("\u{FD}ffin", "y\u{301}ffin", "\u{FD}ffin"),
        ("\u{FD}\u{FB03}n", "y\u{301}\u{FB03}n", "\u{FD}\u{FB03}n"),
        ("Henry IV", "Henry IV", "Henry IV"),
        ("Henry \u{2163}", "Henry \u{2163}", "Henry \u{2163}"),
        ("\u{30AC}", "\u{30AB}\u{3099}", "\u{30AC}"),
        ("\u{30AB}\u{3099}", "\u{30AB}\u{3099}", "\u{30AC}"),
        ("\u{FF76}\u{FF9E}", "\u{FF76}\u{FF9E}", "\u{FF76}\u{FF9E}"),
        ("\u{30AB}\u{FF9E}", "\u{30AB}\u{FF9E}", "\u{30AB}\u{FF9E}"),
        ("\u{FF76}\u{3099}", "\u{FF76}\u{3099}", "\u{FF76}\u{3099}"),
        ("A\u{300}\u{316}", "A\u{316}\u{300}", "\u{C0}\u{316}")]
        let compat: [(String, String, String)] = [
        ("\u{FB4F}", "\u{5D0}\u{5DC}", "\u{5D0}\u{5DC}"),
        ("\u{FD}ffin", "y\u{301}ffin", "\u{FD}ffin"),
        ("\u{FD}\u{FB03}n", "y\u{301}ffin", "\u{FD}ffin"),
        ("Henry IV", "Henry IV", "Henry IV"),
        ("Henry \u{2163}", "Henry IV", "Henry IV"),
        ("\u{30AC}", "\u{30AB}\u{3099}", "\u{30AC}"),
        ("\u{30AB}\u{3099}", "\u{30AB}\u{3099}", "\u{30AC}"),
        ("\u{FF76}\u{3099}", "\u{30AB}\u{3099}", "\u{30AC}")]
        let (nfd, nfc, nfkd, nfkc) = (try id("NFD"), try id("NFC"), try id("NFKD"), try id("NFKC"))
        for (source, decomposed, composed) in canon { expect(nfd, source, decomposed); expect(nfc, source, composed) }
        for (source, decomposed, composed) in compat { expect(nfkd, source, decomposed); expect(nfkc, source, composed) }
        expect(try id("NFD; [x]Remove"), "\u{10D}x", "c\u{30C}")
    }

    /// Every identifier of ICU4C's getAvailableIDs (work/verify/translit-ids.txt, written by Scripts/verify-icu4c.sh
    /// translit) can be made. (ICU4C also checks its enumeration and display names: object API.)
    @Test func TestInstantiation() throws {
        let ids = try String(contentsOfFile: LoadedData.checkout + "/work/verify/translit-ids.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        #expect(ids.count > 700)
        for identifier in ids { #expect((try? id(identifier)) != nil, "\(identifier)") }
    }

    /// Rules with :: filters and inverse identifiers, forward (a-acute to alpha-acute) and in reverse. (toRules is not
    /// built.)
    @Test func TestToRulesMark() throws {
        let text = "::[[:Latin:][:Mark:]];::NFKD (NFC);::Lower (Lower);a <> \u{3B1};::NFKC (NFD);::Upper (Lower);::Lower ();::([[:Greek:][:Mark:]]);"
        expect(try rules(text, .forward), "\u{E1}", "\u{3AC}")
        expect(try rules(text, .reverse), "\u{3AC}", "\u{E1}")
    }

    @Test func TestDevanagariLatinRT() throws {
        let (latinToDev, devToLatin) = (try id("Latin-Devanagari"), try id("Devanagari-Latin"))
        for (latin, devanagari) in [
        ("bh\u{101}rata", "\u{92D}\u{93E}\u{930}\u{924}"),
        ("kra", "\u{915}\u{94D}\u{930}"),
        ("k\u{1E63}a", "\u{915}\u{94D}\u{937}"),
        ("khra", "\u{916}\u{94D}\u{930}"),
        ("gra", "\u{917}\u{94D}\u{930}"),
        ("\u{1E45}ra", "\u{919}\u{94D}\u{930}"),
        ("cra", "\u{91A}\u{94D}\u{930}"),
        ("chra", "\u{91B}\u{94D}\u{930}"),
        ("j\u{F1}a", "\u{91C}\u{94D}\u{91E}"),
        ("jhra", "\u{91D}\u{94D}\u{930}"),
        ("\u{F1}ra", "\u{91E}\u{94D}\u{930}"),
        ("\u{1E6D}ya", "\u{91F}\u{94D}\u{92F}"),
        ("\u{1E6D}hra", "\u{920}\u{94D}\u{930}"),
        ("\u{1E0D}ya", "\u{921}\u{94D}\u{92F}"),
        ("\u{1E0D}hya", "\u{922}\u{94D}\u{92F}"),
        ("\u{1E5B}hra", "\u{922}\u{93C}\u{94D}\u{930}"),
        ("\u{1E47}ra", "\u{923}\u{94D}\u{930}"),
        ("tta", "\u{924}\u{94D}\u{924}"),
        ("thra", "\u{925}\u{94D}\u{930}"),
        ("dda", "\u{926}\u{94D}\u{926}"),
        ("dhra", "\u{927}\u{94D}\u{930}"),
        ("nna", "\u{928}\u{94D}\u{928}"),
        ("pra", "\u{92A}\u{94D}\u{930}"),
        ("phra", "\u{92B}\u{94D}\u{930}"),
        ("bra", "\u{92C}\u{94D}\u{930}"),
        ("bhra", "\u{92D}\u{94D}\u{930}"),
        ("mra", "\u{92E}\u{94D}\u{930}"),
        ("\u{1E49}ra", "\u{929}\u{94D}\u{930}"),
        ("yra", "\u{92F}\u{94D}\u{930}"),
        ("\u{1E8F}ra", "\u{92F}\u{93C}\u{94D}\u{930}"),
        ("vra", "\u{935}\u{94D}\u{930}"),
        ("\u{15B}ra", "\u{936}\u{94D}\u{930}"),
        ("\u{1E63}ra", "\u{937}\u{94D}\u{930}"),
        ("sra", "\u{938}\u{94D}\u{930}"),
        ("hma", "\u{939}\u{94D}\u{92E}"),
        ("\u{1E6D}\u{1E6D}a", "\u{91F}\u{94D}\u{91F}"),
        ("\u{1E6D}\u{1E6D}ha", "\u{91F}\u{94D}\u{920}"),
        ("\u{1E6D}h\u{1E6D}ha", "\u{920}\u{94D}\u{920}"),
        ("\u{1E0D}\u{1E0D}a", "\u{921}\u{94D}\u{921}"),
        ("\u{1E0D}\u{1E0D}ha", "\u{921}\u{94D}\u{922}"),
        ("\u{1E6D}ya", "\u{91F}\u{94D}\u{92F}"),
        ("\u{1E6D}hya", "\u{920}\u{94D}\u{92F}"),
        ("\u{1E0D}ya", "\u{921}\u{94D}\u{92F}"),
        ("\u{1E0D}hya", "\u{922}\u{94D}\u{92F}"),
        ("hya", "\u{939}\u{94D}\u{92F}"),
        ("\u{15B}r\u{325}", "\u{936}\u{943}"),
        ("\u{15B}ca", "\u{936}\u{94D}\u{91A}"),
        ("\u{115}", "\u{90D}"),
        ("san\u{304}j\u{12B}b s\u{113}nagupta", "\u{938}\u{902}\u{91C}\u{940}\u{92C}\u{94D} \u{938}\u{947}\u{928}\u{917}\u{941}\u{92A}\u{94D}\u{924}"),
        ("\u{101}nand vaddir\u{101}ju", "\u{906}\u{928}\u{902}\u{926}\u{94D} \u{935}\u{926}\u{94D}\u{926}\u{93F}\u{930}\u{93E}\u{91C}\u{941}"),
        ("\u{101}", "\u{906}"),
        ("a", "\u{905}")] { expect(latinToDev, latin, devanagari); expect(devToLatin, devanagari, latin) }
    }

    @Test func TestTeluguLatinRT() throws {
        let (latinToTelugu, teluguToLatin) = (try id("Latin-Telugu"), try id("Telugu-Latin"))
        for (latin, telugu) in [
        ("raghur\u{101}m vi\u{15B}van\u{101}dha", "\u{C30}\u{C18}\u{C41}\u{C30}\u{C3E}\u{C2E}\u{C4D} \u{C35}\u{C3F}\u{C36}\u{C4D}\u{C35}\u{C28}\u{C3E}\u{C27}"),
        ("\u{101}nand vaddir\u{101}ju", "\u{C06}\u{C28}\u{C02}\u{C26}\u{C4D} \u{C35}\u{C26}\u{C4D}\u{C26}\u{C3F}\u{C30}\u{C3E}\u{C1C}\u{C41}"),
        ("r\u{101}j\u{12B}v ka\u{15B}arab\u{101}da", "\u{C30}\u{C3E}\u{C1C}\u{C40}\u{C35}\u{C4D} \u{C15}\u{C36}\u{C30}\u{C2C}\u{C3E}\u{C26}"),
        ("san\u{304}j\u{12B}v ka\u{15B}arab\u{101}da", "\u{C38}\u{C02}\u{C1C}\u{C40}\u{C35}\u{C4D} \u{C15}\u{C36}\u{C30}\u{C2C}\u{C3E}\u{C26}"),
        ("san\u{304}j\u{12B}b sen'gupta", "\u{C38}\u{C02}\u{C1C}\u{C40}\u{C2C}\u{C4D} \u{C38}\u{C46}\u{C28}\u{C4D}\u{C17}\u{C41}\u{C2A}\u{C4D}\u{C24}"),
        ("amar\u{113}ndra hanum\u{101}nula", "\u{C05}\u{C2E}\u{C30}\u{C47}\u{C02}\u{C26}\u{C4D}\u{C30} \u{C39}\u{C28}\u{C41}\u{C2E}\u{C3E}\u{C28}\u{C41}\u{C32}"),
        ("ravi kum\u{101}r vi\u{15B}van\u{101}dha", "\u{C30}\u{C35}\u{C3F} \u{C15}\u{C41}\u{C2E}\u{C3E}\u{C30}\u{C4D} \u{C35}\u{C3F}\u{C36}\u{C4D}\u{C35}\u{C28}\u{C3E}\u{C27}"),
        ("\u{101}ditya kandr\u{113}gula", "\u{C06}\u{C26}\u{C3F}\u{C24}\u{C4D}\u{C2F} \u{C15}\u{C02}\u{C26}\u{C4D}\u{C30}\u{C47}\u{C17}\u{C41}\u{C32}"),
        ("\u{15B}r\u{12B}dhar ka\u{1E47}\u{1E6D}ama\u{15B}e\u{1E6D}\u{1E6D}i", "\u{C36}\u{C4D}\u{C30}\u{C40}\u{C27}\u{C30}\u{C4D} \u{C15}\u{C02}\u{C1F}\u{C2E}\u{C36}\u{C46}\u{C1F}\u{C4D}\u{C1F}\u{C3F}"),
        ("m\u{101}dhav de\u{15B}e\u{1E6D}\u{1E6D}i", "\u{C2E}\u{C3E}\u{C27}\u{C35}\u{C4D} \u{C26}\u{C46}\u{C36}\u{C46}\u{C1F}\u{C4D}\u{C1F}\u{C3F}")] { expect(latinToTelugu, latin, telugu); expect(teluguToLatin, telugu, latin) }
    }

    @Test func TestSanskritLatinRT() throws {
        let (latinToDev, devToLatin) = (try id("Latin-Devanagari"), try id("Devanagari-Latin"))
        for (latin, devanagari) in [
        ("rmk\u{1E63}\u{113}t", "\u{930}\u{94D}\u{92E}\u{94D}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}"),
        ("\u{15B}r\u{12B}mad", "\u{936}\u{94D}\u{930}\u{940}\u{92E}\u{926}\u{94D}"),
        ("bhagavadg\u{12B}t\u{101}", "\u{92D}\u{917}\u{935}\u{926}\u{94D}\u{917}\u{940}\u{924}\u{93E}"),
        ("adhy\u{101}ya", "\u{905}\u{927}\u{94D}\u{92F}\u{93E}\u{92F}"),
        ("arjuna", "\u{905}\u{930}\u{94D}\u{91C}\u{941}\u{928}"),
        ("vi\u{1E63}\u{101}da", "\u{935}\u{93F}\u{937}\u{93E}\u{926}"),
        ("y\u{14D}ga", "\u{92F}\u{94B}\u{917}"),
        ("dhr\u{325}tar\u{101}\u{1E63}\u{1E6D}ra", "\u{927}\u{943}\u{924}\u{930}\u{93E}\u{937}\u{94D}\u{91F}\u{94D}\u{930}"),
        ("uv\u{101}cr\u{325}", "\u{909}\u{935}\u{93E}\u{91A}\u{943}"),
        ("dharmak\u{1E63}\u{113}tr\u{113}", "\u{927}\u{930}\u{94D}\u{92E}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}"),
        ("kuruk\u{1E63}\u{113}tr\u{113}", "\u{915}\u{941}\u{930}\u{941}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}"),
        ("samav\u{113}t\u{101}", "\u{938}\u{92E}\u{935}\u{947}\u{924}\u{93E}"),
        ("yuyutsava\u{1E25}", "\u{92F}\u{941}\u{92F}\u{941}\u{924}\u{94D}\u{938}\u{935}\u{903}"),
        ("m\u{101}mak\u{101}\u{1E25}", "\u{92E}\u{93E}\u{92E}\u{915}\u{93E}\u{903}"),
        ("kimakurvata", "\u{915}\u{93F}\u{92E}\u{915}\u{941}\u{930}\u{94D}\u{935}\u{924}"),
        ("san\u{304}java", "\u{938}\u{902}\u{91C}\u{935}")] { expect(latinToDev, latin, devanagari); expect(devToLatin, devanagari, latin) }
    }

    @Test func TestCompoundLatinRT() throws {
        let devToLatinToDev = try id("Devanagari-Latin;Latin-Devanagari"), latinToDevToLatin = try id("Latin-Devanagari;Devanagari-Latin")
        let latinToTelToLatin = try id("Latin-Telugu;Telugu-Latin")
        _ = try id("Devanagari-Telugu;Telugu-Devanagari")
        for (latin, devanagari) in [
        ("rmk\u{1E63}\u{113}t", "\u{930}\u{94D}\u{92E}\u{94D}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}"),
        ("\u{15B}r\u{12B}mad", "\u{936}\u{94D}\u{930}\u{940}\u{92E}\u{926}\u{94D}"),
        ("bhagavadg\u{12B}t\u{101}", "\u{92D}\u{917}\u{935}\u{926}\u{94D}\u{917}\u{940}\u{924}\u{93E}"),
        ("adhy\u{101}ya", "\u{905}\u{927}\u{94D}\u{92F}\u{93E}\u{92F}"),
        ("arjuna", "\u{905}\u{930}\u{94D}\u{91C}\u{941}\u{928}"),
        ("vi\u{1E63}\u{101}da", "\u{935}\u{93F}\u{937}\u{93E}\u{926}"),
        ("y\u{14D}ga", "\u{92F}\u{94B}\u{917}"),
        ("dhr\u{325}tar\u{101}\u{1E63}\u{1E6D}ra", "\u{927}\u{943}\u{924}\u{930}\u{93E}\u{937}\u{94D}\u{91F}\u{94D}\u{930}"),
        ("uv\u{101}cr\u{325}", "\u{909}\u{935}\u{93E}\u{91A}\u{943}"),
        ("dharmak\u{1E63}\u{113}tr\u{113}", "\u{927}\u{930}\u{94D}\u{92E}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}"),
        ("kuruk\u{1E63}\u{113}tr\u{113}", "\u{915}\u{941}\u{930}\u{941}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}"),
        ("samav\u{113}t\u{101}", "\u{938}\u{92E}\u{935}\u{947}\u{924}\u{93E}"),
        ("yuyutsava\u{1E25}", "\u{92F}\u{941}\u{92F}\u{941}\u{924}\u{94D}\u{938}\u{935}\u{903}"),
        ("m\u{101}mak\u{101}\u{1E25}", "\u{92E}\u{93E}\u{92E}\u{915}\u{93E}\u{903}"),
        ("kimakurvata", "\u{915}\u{93F}\u{92E}\u{915}\u{941}\u{930}\u{94D}\u{935}\u{924}"),
        ("san\u{304}java", "\u{938}\u{902}\u{91C}\u{935}")] {
            expect(devToLatinToDev, devanagari, devanagari)
            expect(latinToDevToLatin, latin, latin)
            expect(latinToTelToLatin, latin, latin)
        }
    }
}

/// Found by the rule monkey (2026-11-25: random rule sets against ICU4C's Transliterator::createFromRules). ICU4C 80's
/// results.
@Suite struct TransliterationRuleMonkeyFindings {
    /// "\p" without "{" starts a set in ICU4C, which the set's parser refuses: an error, not a "p".
    @Test func propertyWithoutBrace() {
        #expect(throws: (any Error).self) { _ = try rules("\\pL > x;") }
        #expect(throws: (any Error).self) { _ = try rules("\\pp{Greek} > x;") }
        #expect((try? rules("\\p{L} > x;")) != nil)
    }

    /// A quantifier that collapses more of the pattern than the context marks saw: an error, as ICU4C's
    /// TransliterationRule (it was a trap).
    @Test func contextPastTheEndOfThePattern() {
        #expect(throws: (any Error).self) { _ = try rules("$x1 = ŉız (bßİ); { $x1+ c \\  } (aŉ)+ > ß;") }
    }

    /// The guard against rules that never end counts UTF-16 code units, as ICU4C: 16 passes for each, so 33 "x" for
    /// an emoji (2 units) and 33 for "ab".
    @Test func loopLimitInCodeUnits() throws {
        let t = try rules("b* > x;")
        #expect(t.transliterate("😀") == String(repeating: "x", count: 33) + "😀")
        #expect(t.transliterate("ab") == String(repeating: "x", count: 33) + "ab")
    }

    /// Hex-Any reads every escape after a surrogate pair written as two escapes, so Any-Hex; Hex-Any gives back the
    /// text. ICU4C skips the escape after the pair ("😀\\u0061b"; not copied, known-differences.md).
    @Test func hexAnyAfterASurrogatePair() throws {
        let t = try id("Hex-Any")
        #expect(t.transliterate("\\uD83D\\uDE00\\u0061\\u0062").unicodeScalars.elementsEqual("😀ab".unicodeScalars))
        #expect(t.transliterate("\\uD83D\\uDE00\\uD83D\\uDE00\\u0061").unicodeScalars.elementsEqual("😀😀a".unicodeScalars))
        let roundTrip = try rules(":: Any-Hex ; :: Hex-Any ;")
        #expect(roundTrip.transliterate("😀abc").unicodeScalars.elementsEqual("😀abc".unicodeScalars))
    }

    /// A quantifier takes the last quote or variable when the buffer ends where it ended, counted in UTF-16 units as
    /// ICU4C (which never clears that end, so a later piece can bring the buffer back to it): from the start of that
    /// quote or variable to the end of the buffer. Found by the rule monkey with MONKEY_SEED=17 (counted in code points,
    /// the first rule set was refused and the second matched "a" alone). ICU4C 80's texts.
    @Test func quantifierAfterAVariableInUTF16Units() throws {
        let refused = try rules("$x1 = ßa bı \\u0301; $x1* \\u0020 \\p{Greek} } \\x{1F600} [abc]+ > x;")
        #expect(refused.transliterate("ßabı\u{301} α😀ab").unicodeScalars.elementsEqual("x😀ab".unicodeScalars))
        let stale = try rules("$x1 = \\x{1F600}; [a-c] $x1* \\p{Greek}+ > x;")
        #expect(stale.transliterate("abc") == "abc")
        #expect(stale.transliterate("a😀😀αβ") == "x")
        #expect(stale.transliterate("aα") == "x")
    }

    /// A segment in a variable's definition keeps its match apart: "$1" of a rule that uses the variable is the rule's
    /// own first segment, as ICU4C (found by the rule monkey with MONKEY_SEED=18). ICU4C 80's texts.
    @Test func segmentOfAVariableIsNotTheRulesSegment() throws {
        let t = try rules("$w = ('a b'); ('x')* $w > '[' $1 ']';")
        #expect(t.transliterate("aaa bbb ccc") == "aa[]bb ccc")
        #expect(t.transliterate("xa b") == "[x]")
    }

    /// A quantifier with nothing before it quantifies the empty text, as ICU4C, which accepts such a rule (found by the
    /// rule monkey with MONKEY_SEED=19; the library refused it). ICU4C 80's texts.
    @Test func quantifierWithNothingBeforeIt() throws {
        #expect(try rules("* 'a b' > y;").transliterate("xa b") == "xy")
        #expect(try rules("x { * a > y;").transliterate("xa b") == "xy b")
    }

    /// An operator that is the last character of the rules is a missing operator, as ICU4C's (found by the rule monkey,
    /// seeds 30, 33, 46); with anything after it, also a ";" alone, the rule is good.
    @Test func operatorAtTheEndOfTheRules() throws {
        for text in ["a >", "<", ":: Null ; >", "a > b; :: ([abc]) >"] {
            #expect(throws: (any Error).self) { _ = try rules(text) }
        }
        #expect(try rules("a > ;").transliterate("abc") == "bc")
        #expect(try rules("a > b").transliterate("abc") == "bbc")
    }

    /// An ante context with a character above U+FFFF right before the key, or before a set, matches. ICU4C's never does:
    /// after the key's start or a set it stands on the leading surrogate of that character and compares the pattern's
    /// trailing one (an ICU4C bug, not copied, known-differences.md).
    @Test func anteContextEndingAboveTheBMP() throws {
        #expect(try rules("😀 { a > x;").transliterate("😀a") == "😀x")
        #expect(try rules("😀 b { a > x;").transliterate("😀ba") == "😀bx")
        #expect(try rules("😀 [abc] { b > x;").transliterate("😀ab") == "😀ax")
    }
}

/// CLDR's transliteration test cases that ICU4X carries (components/experimental/tests/transliterate/data/fixtures,
/// ICU4X at d39c574), with the ICU identifier of each -t- locale: Tests/Golden/icu4x-translit-fixtures.tsv
/// (Verification/icu4x_translit_cases.py). ICU4C 80 gives the same texts.
@Suite struct ICU4XTransliterationFixtures {
    @Test func cldrCases() throws {
        var transliterators: [String: Transliterator] = [:]
        var wrong: [String] = [], count = 0
        for line in golden("icu4x-translit-fixtures.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if transliterators[f[0]] == nil { transliterators[f[0]] = try id(f[0]) }
            let made = transliterators[f[0]]!.transliterate(f[1])
            if !made.unicodeScalars.elementsEqual(f[2].unicodeScalars) { wrong.append("\(f[0]) \(f[1]): \(made) | \(f[2])") }
            count += 1
        }
        #expect(count == 1919)
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }
}

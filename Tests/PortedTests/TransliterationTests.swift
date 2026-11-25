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

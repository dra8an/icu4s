// ICU4C's round-trip tests of transliterators (test/intltest/transrt.cpp: TransliteratorRoundTripTest and its RTTest), with
// ICU4C's names, sets and exclusions (the fallback of the run, 2026-11-25), on the module Transliteration. RTTest is ported
// in ICU4C's quick mode, the mode in which ICU4C's own test run passes them (checked with ICU4C 80's intltest): every
// character of the source and target sets, and pairs of an abbreviated set (about `density` code points per set). Left
// out: the comparison with the transliterators made again from toRules (not built; ICU4C runs it only in exhaustive mode).

import Foundation
import Testing
import Core
import Transliteration
import Normalization
import CaseMapping
import UnicodeSets
import TestSupport

private let nfd = full.canonicalNormalization.decomposingNormalizer()
private let caseMapper = full.caseMapData.caseMapper()

private func set(_ pattern: String) -> UnicodeSet {
    do { return try UnicodeSet(pattern: pattern, properties: full.propertySource) } catch {
        Issue.record("the pattern \(pattern): \(error)")
        return UnicodeSet()
    }
}

private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

private extension UnicodeSet {
    func containsAll(_ text: String) -> Bool { text.unicodeScalars.allSatisfy { contains($0) } }
    func containsSome(_ text: String) -> Bool { text.unicodeScalars.contains { contains($0) } }
    /// The code points, in order.
    var codePoints: [UInt32] { ranges.flatMap { Array($0) } }
    /// ICU4C's abbreviateSet: of each range, its start and the `density / ranges` code points after it.
    func abbreviated(_ density: Int) -> [UInt32] {
        let perRange = ranges.isEmpty ? 0 : density / ranges.count
        return ranges.flatMap { range in Array(range.lowerBound...min(range.upperBound, range.lowerBound + UInt32(perRange))) }
    }
}

private func string(_ c: UInt32) -> String { String(Unicode.Scalar(c)!) }

/// ICU4C's legality of a source string for a round trip (a failure of an illegal string is not counted).
private typealias Legal = @Sendable (String) -> Bool

private let legalAll: Legal = { _ in true }

private func legalJamo(_ source: String) -> Bool {
    func type(_ c: UInt32?) -> Int {
        guard let c else { return -1 }
        switch c {
        case 0x1100...0x1112: return 0
        case 0x1161...0x1175: return 1
        case 0x11A8...0x11C2: return 2
        default: return -1
        }
    }
    let d = nfd.normalize(source).unicodeScalars.map(\.value)
    for i in d.indices {
        switch type(d[i]) {
        case 0: let t = type(i + 1 < d.count ? d[i + 1] : nil); if t != 0 && t != 1 { return false }
        case 1: let t = type(i > 0 ? d[i - 1] : nil); if t != 0 && t != 1 { return false }
        case 2: let t = type(i > 0 ? d[i - 1] : nil); if t != 1 && t != 2 { return false }
        default: break
        }
    }
    return true
}

private func legalGreek(full isFull: Bool) -> Legal {
    { source in
        let d = nfd.normalize(source).unicodeScalars.map(\.value)
        if !isFull { return !d.contains { [0x313, 0x314, 0x300, 0x302, 0x342, 0x345].contains($0) } }
        let vowels: Set<UInt32> = [0x3B1, 0x3B5, 0x3B7, 0x3B9, 0x3BF, 0x3C5, 0x3C9, 0x391, 0x395, 0x397, 0x399, 0x39F, 0x3A5, 0x3A9]
        var firstIsVowel = false, firstIsRho = false, noLetterYet = true, breathingCount = 0, letterCount = 0
        for c in d {
            if Unicode.Scalar(c)!.properties.isAlphabetic {
                letterCount += 1
                if noLetterYet { noLetterYet = false; firstIsVowel = vowels.contains(c); firstIsRho = c == 0x3C1 || c == 0x3A1 }
                if firstIsRho && letterCount == 2 && breathingCount == 0 { return false }
            }
            if c == 0x313 || c == 0x314 { breathingCount += 1 }
        }
        return firstIsVowel || firstIsRho ? breathingCount == 1 : breathingCount == 0
    }
}

private let legalHebrew: Legal = {
    let finals = set("[\\u05DA\\u05DD\\u05DF\\u05E3\\u05E5]"), nonFinals = set("[\\u05DB\\u05DE\\u05E0\\u05E4\\u05E6]"), letters = set("[:letter:]")
    return { source in
        // As ICU4C: its "next" is U+0000 after the last character, and else the same character (a slip the test keeps).
        let scalars = Array(source.unicodeScalars)
        for (i, c) in scalars.enumerated() {
            let nextIsLetter = i + 1 == scalars.count ? false : letters.contains(c)
            if finals.contains(c) { if nextIsLetter { return false } } else if nonFinals.contains(c) { if !nextIsLetter { return false } }
        }
        return true
    }
}()

private let legalIndic: Legal = {
    let vowelSigns = set("[\\u0902\\u0903\\u0904\\u093e-\\u094c\\u0962\\u0963\\u0982\\u0983\\u09be-\\u09cc\\u09e2\\u09e3\\u09D7\\u0a02\\u0a03\\u0a3e-\\u0a4c\\u0a62\\u0a63\\u0a70\\u0a71\\u0a82\\u0a83\\u0abe-\\u0acc\\u0ae2\\u0ae3\\u0b02\\u0b03\\u0b3e-\\u0b4c\\u0b62\\u0b63\\u0b56\\u0b57\\u0b82\\u0b83\\u0bbe-\\u0bcc\\u0be2\\u0be3\\u0bd7\\u0c02\\u0c03\\u0c3e-\\u0c4c\\u0c62\\u0c63\\u0c55\\u0c56\\u0c82\\u0c83\\u0cbe-\\u0ccc\\u0ce2\\u0ce3\\u0cd5\\u0cd6\\u0d02\\u0d03\\u0d3e-\\u0d4c\\u0d62\\u0d63\\u0d57]")
    let others = set("[\\u093d\\u09bd\\u0abd\\u0b3d\\u0cbd\\u093c\\u09bc\\u0a3c\\u0abc\\u0b3c\\u0cbc\\u094d\\u09cd\\u0a4d\\u0acd\\u0b4d\\u0bcd\\u0c4d\\u0ccd\\u0d4d\\u0951\\u0952\\u0953\\u0954\\u097d]")
    let chandrabindu = set("[\\u0901\\u0981\\u0A81\\u0b01\\u0c01]")
    return { source in
        let s = Array(source.unicodeScalars)
        guard let first = s.first else { return true }
        if vowelSigns.contains(first) || others.contains(first) { return false }
        if chandrabindu.contains(first) && s.count > 1 && vowelSigns.contains(s[1]) { return false }
        return true
    }
}()

/// ICU4C's RTTest in quick mode: the errors it would log (wrong script, not canonical, irrelevants, round trip).
private func roundTripErrors(_ identifier: String, source sourcePattern: String, target targetPattern: String, exclusions: String?,
                             legal: Legal, density: Int = 100, pairLimit: Int = 0x10000) throws -> [String] {
    let sourceToTarget = try Transliterator(identifier, data: full.transliterationData, properties: full.propertySource)
    let targetToSource = try sourceToTarget.inverse()
    let neverOk = set("[:Other:]"), okAnyway = set("[^[:Letter:]]"), bad = set("[:Other:]")
    let sourceRange = set(sourcePattern).subtracting(neverOk), targetRange = set(targetPattern).subtracting(neverOk)
    let toSource = set(sourcePattern).union(okAnyway), toTarget = set(targetPattern).union(okAnyway)
    let excluded = exclusions.map(set) ?? UnicodeSet()
    #expect(sourceRange.count > 10 && targetRange.count > 10, "\(identifier): \(sourceRange.count) source, \(targetRange.count) target code points")
    var errors: [String] = []
    func log(_ text: String) { if errors.count < 20 { errors.append(text) } else { errors[19] = "... \(text)" } }
    func hex(_ s: String) -> String { s.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ") }
    func isCamel(_ a: String) -> Bool {
        var haveLower = false
        for c in a.unicodeScalars {
            switch c.properties.generalCategory {
            case .uppercaseLetter: if haveLower { return true }
            case .titlecaseLetter: if haveLower { return true }; haveLower = true
            case .lowercaseLetter: haveLower = true
            default: break
            }
        }
        return false
    }
    func isSame(_ a: String, _ b: String) -> Bool {
        if same(a, b) { return true }
        if same(caseMapper.fold(a), caseMapper.fold(b)) && isCamel(a) { return true }
        let aa = nfd.normalize(a), bb = nfd.normalize(b)
        if same(aa, bb) { return true }
        return same(caseMapper.fold(aa), caseMapper.fold(bb)) && isCamel(aa)
    }
    // Irrelevant characters: at least one is left alone.
    let irrelevants = [0x2000, 0x2001, 0x2126, 0x212A, 0x212B, 0x2329].map { string(UInt32($0)) }
    if !irrelevants.contains(where: { same(sourceToTarget.transliterate($0), $0) }) { log("Source-Target, irrelevants") }
    if !irrelevants.contains(where: { same(targetToSource.transliterate($0), $0) }) { log("Target-Source, irrelevants") }
    // Source to target: each character, then pairs.
    var failSourceTarget = UnicodeSet()
    func checkSourceToTarget(_ text: String) -> Bool {
        let target = sourceToTarget.transliterate(text)
        if !toTarget.containsAll(target) || bad.containsSome(target) {
            let decomposed = nfd.normalize(target)
            if !toTarget.containsAll(decomposed) || bad.containsSome(decomposed) { log("wrong script Source-Target \(hex(text)) → \(hex(target))"); return false }
        }
        let target2 = sourceToTarget.transliterate(nfd.normalize(text))
        if !same(target, target2) { log("not canonical Source-Target \(hex(text)) → \(hex(target)), NFD → \(hex(target2))") }
        return true
    }
    for c in sourceRange.codePoints where !checkSourceToTarget(string(c)) { failSourceTarget.formUnion(UnicodeSet(c...c)) }
    let sources = sourceRange.subtracting(failSourceTarget).abbreviated(density)
    for c in sources { for d in sources { _ = checkSourceToTarget(string(c) + string(d)) } }
    // Target to source and back.
    var failTargetSource = UnicodeSet(), failRound = UnicodeSet()
    func checkTargetToSource(_ text: String, _ excludedHere: Bool) -> (wrongScript: Bool, round: Bool) {
        let target = targetToSource.transliterate(text), reverse = sourceToTarget.transliterate(target)
        if !toSource.containsAll(target) || bad.containsSome(target) {
            let decomposed = nfd.normalize(target)
            if !toSource.containsAll(decomposed) || bad.containsSome(decomposed) { log("wrong script Target-Source \(hex(text)) → \(hex(target))"); return (true, false) }
        }
        if !isSame(text, reverse) && !excludedHere {
            if legal(text) { log("round trip \(hex(text)) → \(hex(target)) → \(hex(reverse))") }
            return (false, true)
        }
        let reverse2 = sourceToTarget.transliterate(nfd.normalize(target))
        if !same(reverse, reverse2) { log("not canonical Target-Source \(hex(target)) → \(hex(reverse)), NFD → \(hex(reverse2))") }
        return (false, false)
    }
    var elements = targetRange.codePoints.map(string)
    elements += targetRange.multiCodePointStrings
    for text in elements {
        let c = text.unicodeScalars.first!.value
        let result = checkTargetToSource(text, excluded.contains(c) || excluded.contains(text))
        if result.wrongScript { failTargetSource.formUnion(UnicodeSet(c...c)) }
        if result.round { failRound.formUnion(UnicodeSet(c...c)) }
    }
    let targets = targetRange.subtracting(failTargetSource).subtracting(failRound).abbreviated(density)
    for (count, c) in targets.enumerated() {
        if count + 1 > pairLimit { break }
        for d in targets {
            let text = string(c) + string(d)
            _ = checkTargetToSource(text, excluded.contains(c) || excluded.contains(d) || excluded.contains(text))
        }
    }
    return errors
}

private func check(_ identifier: String, _ source: String, _ target: String, _ exclusions: String?, _ legal: Legal = legalAll,
                   density: Int = 100, pairLimit: Int = 0x10000, sourceLocation: SourceLocation = #_sourceLocation) throws {
    let errors = try roundTripErrors(identifier, source: source, target: target, exclusions: exclusions, legal: legal, density: density, pairLimit: pairLimit)
    #expect(errors.isEmpty, "\(identifier): \(errors.joined(separator: "; "))", sourceLocation: sourceLocation)
}

private let katakana = "[[[:katakana:][\\u30A1-\\u30FA\\u30FC]]-[\\u30FF\\u31F0-\\u31FF]-[:^age=5.2:]]"
private let hiragana = "[[[:hiragana:][\\u3040-\\u3094]]-[\\u3095-\\u3096\\u309F-\\u30A0\\U0001F200-\\U0001F2FF]-[:^age=5.2:]]"
private let greek = "[\\u003B\\u00B7[[:Greek:]&[:Letter:]]-[\\u1D26-\\u1D2A\\u1D5D-\\u1D61\\u1D66-\\u1D6A\\u03D7-\\u03EF] & [:Age=4.0:]]"
private let latinForIndic = "[['.0-9A-Za-z~\\u00C0-\\u00C5\\u00C7-\\u00CF\\u00D1-\\u00D6\\u00D9-\\u00DD\\u00E0-\\u00E5\\u00E7-\\u00EF\\u00F1-\\u00F6\\u00F9-\\u00FD\\u00FF-\\u010F\\u0112-\\u0125\\u0128-\\u0130\\u0134-\\u0137\\u0139-\\u013E\\u0143-\\u0148\\u014C-\\u0151\\u0154-\\u0165\\u0168-\\u017E\\u01A0-\\u01A1\\u01AF-\\u01B0\\u01CD-\\u01DC\\u01DE-\\u01E3\\u01E6-\\u01ED\\u01F0\\u01F4-\\u01F5\\u01F8-\\u01FB\\u0200-\\u021B\\u021E-\\u021F\\u0226-\\u0233\\u0294\\u0303-\\u0304\\u0306\\u0314-\\u0315\\u0325\\u040E\\u0419\\u0439\\u045E\\u04C1-\\u04C2\\u04D0-\\u04D1\\u04D6-\\u04D7\\u04E2-\\u04E3\\u04EE-\\u04EF\\u1E00-\\u1E99\\u1EA0-\\u1EF9\\u1F01\\u1F03\\u1F05\\u1F07\\u1F09\\u1F0B\\u1F0D\\u1F0F\\u1F11\\u1F13\\u1F15\\u1F19\\u1F1B\\u1F1D\\u1F21\\u1F23\\u1F25\\u1F27\\u1F29\\u1F2B\\u1F2D\\u1F2F\\u1F31\\u1F33\\u1F35\\u1F37\\u1F39\\u1F3B\\u1F3D\\u1F3F\\u1F41\\u1F43\\u1F45\\u1F49\\u1F4B\\u1F4D\\u1F51\\u1F53\\u1F55\\u1F57\\u1F59\\u1F5B\\u1F5D\\u1F5F\\u1F61\\u1F63\\u1F65\\u1F67\\u1F69\\u1F6B\\u1F6D\\u1F6F\\u1F81\\u1F83\\u1F85\\u1F87\\u1F89\\u1F8B\\u1F8D\\u1F8F\\u1F91\\u1F93\\u1F95\\u1F97\\u1F99\\u1F9B\\u1F9D\\u1F9F\\u1FA1\\u1FA3\\u1FA5\\u1FA7\\u1FA9\\u1FAB\\u1FAD\\u1FAF-\\u1FB1\\u1FB8-\\u1FB9\\u1FD0-\\u1FD1\\u1FD8-\\u1FD9\\u1FE0-\\u1FE1\\u1FE5\\u1FE8-\\u1FE9\\u1FEC\\u212A-\\u212B\\uE04D\\uE064]-[\\uE000-\\uE080 \\u01E2\\u01E3]& [[:latin:][:mark:]]]"
/// interIndicArray of transrt.cpp, the 5 pairs of quick mode: identifier, source, target, round-trip exclusions.
private let interIndic: [(String, String, String, String)] = [
    ("BENGALI-DEVANAGARI", "[:BENGALI:]", "[[:Devanagari:]-[\\u0970]]", "[\\u0904\\u0951-\\u0954\\u0943-\\u0949\\u094a\\u0962\\u0963\\u090D\\u090e\\u0911\\u0912\\u0929\\u0933\\u0934\\u0935\\u093d\\u0950\\u0958\\u0959\\u095a\\u095b\\u095e\\u097d]"),
    ("DEVANAGARI-BENGALI", "[[:Devanagari:]-[\\u0970]]", "[:BENGALI:]", "[\\u0951-\\u0954\\u0951-\\u0954\\u09D7\\u090D\\u090e\\u0911\\u0912\\u0929\\u0933\\u0934\\u0935\\u093d\\u0950\\u0958\\u0959\\u095a\\u095b\\u095e\\u09f0\\u09f1\\u09f2-\\u09fa\\u09ce]"),
    ("GURMUKHI-DEVANAGARI", "[:GURMUKHI:]", "[[:Devanagari:]-[\\u0970]]", "[\\u0904\\u0901\\u0902\\u0936\\u0933\\u0951-\\u0954\\u0902\\u0903\\u0943-\\u0949\\u094a\\u0962\\u0963\\u090B\\u090C\\u090D\\u090e\\u0911\\u0912\\u0934\\u0937\\u093D\\u0950\\u0960\\u0961\\u097d]"),
    ("DEVANAGARI-GURMUKHI", "[[:Devanagari:]-[\\u0970]]", "[:GURMUKHI:]", "[\\u0904\\u0A02\\u0946\\u0A5C\\u0951-\\u0954\\u0A70\\u0A71\\u090B\\u090C\\u090D\\u090e\\u0911\\u0912\\u0934\\u0937\\u093D\\u0950\\u0960\\u0961\\u0a72\\u0a73\\u0a74]"),
    ("GUJARATI-DEVANAGARI", "[:GUJARATI:]", "[[:Devanagari:]-[\\u0970]]", "[\\u0946\\u094A\\u0962\\u0963\\u0951-\\u0954\\u0961\\u090c\\u090e\\u0912\\u097d]")]

@Suite struct TransliteratorRoundTripTest {
    @Test func TestCyrillic() throws {
        try check("Latin-Cyrillic", "[a-zA-Z\\u0110\\u0111\\u02BA\\u02B9]", "[[\\u0400-\\u045F] & [:Age=3.2:]]", nil)
    }

    @Test func TestHiragana() throws {
        try check("Latin-Hiragana", "[a-zA-Z]", hiragana, "[\\u309D\\u309E]")
    }

    @Test func TestKatakana() throws {
        try check("Latin-Katakana", "[a-zA-Z]", katakana, "[[\\u30FD\\u30FE][\\uFF65-\\uFF9D]]")
    }

    @Test func TestJamo() throws {
        try check("Latin-Jamo", "[a-zA-Z]", "[\\u1100-\\u1112 \\u1161-\\u1175 \\u11A8-\\u11C2]", nil, legalJamo)
    }

    @Test func TestHangul() throws {
        try check("Latin-Hangul", "[a-zA-Z]", "[\\uAC00-\\uD7A4]", nil, density: 1, pairLimit: 1000)
    }

    @Test func TestGreek() throws {
        try check("Latin-Greek", "[a-zA-Z]", greek, "[\\u00B5\\u037A\\u03D0-\\u03F5\\u03f9]", legalGreek(full: true), density: 50)
    }

    @Test func TestGreekUNGEGN() throws {
        try check("Latin-Greek/UNGEGN", "[a-zA-Z]", greek, "[\\u0385\\u00B5\\u037A\\u03D0-\\uFFFF {\\u039C\\u03C0}]", legalGreek(full: false))
    }

    @Test func Testel() throws {
        try check("Latin-el", "[a-zA-Z]", greek, "[\\u00B5\\u037A\\u03D0-\\uFFFF {\\u039C\\u03C0}]", legalGreek(full: false))
    }

    /// A filtered compound with Bengali-InterIndic;InterIndic-Gujarati has an inverse; then Latin-Devanagari.
    @Test func TestDevanagariLatin() throws {
        let compound = try Transliterator("[\\u0964-\\u0965\\u0981-\\u0983\\u0985-\\u098C\\u098F-\\u0990\\u0993-\\u09A8\\u09AA-\\u09B0\\u09B2\\u09B6-\\u09B9\\u09BC\\u09BE-\\u09C4\\u09C7-\\u09C8\\u09CB-\\u09CD\\u09D7\\u09DC-\\u09DD\\u09DF-\\u09E3\\u09E6-\\u09FA];NFD;Bengali-InterIndic;InterIndic-Gujarati;NFC;",
                                          data: full.transliterationData, properties: full.propertySource)
        #expect((try? compound.inverse()) != nil)
        try check("Latin-Devanagari", latinForIndic, "[[[:Devanagari:][\\u094d][\\u0964\\u0965]]&[:Age=4.1:]-[\\u0970]]", "[\\u0965\\u0904]", legalIndic, density: 50)
    }

    /// The 5 pairs of quick mode, as ICU4C runs them while CLDR bug 1911 is known: the sets of Unicode 4.1.
    @Test func TestInterIndic() throws {
        for (identifier, source, target, exclusions) in interIndic {
            try check(identifier, "[\(source) & [:Age=4.1:]]", "[\(target) & [:Age=4.1:]]", exclusions, legalIndic, density: 50)
        }
    }

    @Test func TestHebrew() throws {
        try check("Latin-Hebrew", "[a-zA-Z\\u02BC\\u02BB]", "[[[:hebrew:]-[\\u05BD\\uFB00-\\uFBFF]]&[:Age=4.0:]]", "[\\u05F0\\u05F1\\u05F2]", legalHebrew)
    }

    @Test func TestArabic() throws {
        try check("Latin-Arabic", "[a-zA-Z\\u02BE\\u02BF\\u207F]",
                  "[\\u060C\\u061B\\u061F\\u0621\\u0627-\\u063A\\u0641-\\u0655\\u0660-\\u066C\\u067E\\u0686\\u0698\\u06A4\\u06AD\\u06AF\\u06CB-\\u06CC\\u06F0-\\u06F9]",
                  "[a-zA-Z\\u02BE\\u02BF\\u207F]")
    }

    /// Han-Latin leaves no Han in a text of the zh exemplar characters; Latin-NumericPinyin leaves no tone marks and its
    /// inverse gives the pinyin back. (ICU4C reads the exemplars with ulocdata; here they are the characters ICU4C 80's
    /// zh exemplar set holds: CLDR's zh.xml main exemplars, read from the CLDR checkout.)
    @Test func TestHan() throws {
        let text = try zhExemplars()
        #expect(text.unicodeScalars.count > 1000)
        let latin = try Transliterator("Han-Latin", data: full.transliterationData, properties: full.propertySource).transliterate(text)
        #expect(!set("[:han:]").containsSome(latin))
        let pn = try Transliterator("Latin-NumericPinyin", data: full.transliterationData, properties: full.propertySource)
        let numeric = pn.transliterate(latin)
        #expect(!set("[\\u0304\\u0301\\u030C\\u0300\\u0306]").containsSome(nfd.normalize(numeric)))
        #expect(same(try pn.inverse().transliterate(numeric), latin))
    }
}

/// The main exemplar characters of zh in CLDR (work/cldr/common/main/zh.xml), in code point order.
private func zhExemplars() throws -> String {
    let xml = try String(contentsOfFile: LoadedData.checkout + "/work/cldr/common/main/zh.xml", encoding: .utf8)
    guard let start = xml.range(of: "<exemplarCharacters>["), let end = xml.range(of: "]</exemplarCharacters>", range: start.upperBound..<xml.endIndex) else { return "" }
    return String(String.UnicodeScalarView(xml[start.upperBound..<end.lowerBound].unicodeScalars.filter { $0 != " " }.sorted { $0.value < $1.value }))
}

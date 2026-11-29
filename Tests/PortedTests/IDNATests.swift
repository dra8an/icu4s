// ICU4C's tests of UTS #46 (test/intltest/uts46test.cpp: IdnaTest with Unicode's IdnaTestV2.txt; TestAPI, TestSomeCases
// in part) on the module IDNA. IdnaTestV2.txt is read from ICU4C's source tree. Every source of it is compared with
// ICU4C's UTS46 (4 functions, 5 sets of options) by Scripts/verify-icu4c.sh idna.

import Foundation
import Testing
import Core
@testable import IDNA
import TestSupport

private let testData = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/test/testdata/"

private func unescape(_ text: String) -> String? {
    var out = String.UnicodeScalarView(), i = text.unicodeScalars.startIndex
    let scalars = text.unicodeScalars
    while i < scalars.endIndex {
        if scalars[i] == "\\", scalars.index(after: i) < scalars.endIndex {
            let kind = scalars[scalars.index(after: i)]
            if kind == "u" {
                let start = scalars.index(i, offsetBy: 2)
                let end = scalars.index(start, offsetBy: 4)
                guard let value = UInt32(String(scalars[start..<end]), radix: 16), let scalar = Unicode.Scalar(value) else { return nil }
                out.append(scalar)
                i = end
                continue
            }
            if kind == "x", scalars[scalars.index(i, offsetBy: 2)] == "{" {
                let start = scalars.index(i, offsetBy: 3)
                let end = scalars[start...].firstIndex(of: "}")!
                guard let value = UInt32(String(scalars[start..<end]), radix: 16), let scalar = Unicode.Scalar(value) else { return nil }
                out.append(scalar)
                i = scalars.index(after: end)
                continue
            }
        }
        out.append(scalars[i])
        i = scalars.index(after: i)
    }
    return String(out)
}

@Suite struct UTS46Test {
    // As uts46test.cpp: UIDNA_USE_STD3_RULES | UIDNA_CHECK_BIDI | UIDNA_CHECK_CONTEXTJ | UIDNA_CHECK_CONTEXTO, transitional
    // and nontransitional.
    let trans = full.idnaData.converter(options: [.useSTD3Rules, .checkBidi, .checkContextJ, .checkContextO])
    let nontrans = full.idnaData.converter(options: [.useSTD3Rules, .checkBidi, .checkContextJ, .checkContextO, .nontransitionalToASCII, .nontransitionalToUnicode])

    /// s16FromField: blank is another field, "" the empty string.
    func field(_ text: String, _ sameAs: String?) -> String? {
        if text.isEmpty { return sameAs }
        if text == "\"\"" { return "" }
        return unescape(text)
    }

    /// checkIdnaTestResult: errors exactly when the status is not [], but ICU4C does not report the empty root label
    /// (a trailing dot) in toASCII; the result where there is no error.
    func check(_ type: String, _ expected: String, _ result: DomainNameResult, _ status: String) -> String? {
        var expectedHasErrors = !status.isEmpty && status != "[]"
        if type.hasPrefix("toASCII") && status == "[A4_2]" && result.errors.isEmpty && result.text.hasSuffix(".") && !result.text.contains("..") {
            expectedHasErrors = false
        }
        if expectedHasErrors != !result.errors.isEmpty { return "\(type) errors \(String(result.errors.rawValue, radix: 16)) / \(status)" }
        if !expectedHasErrors && !result.text.unicodeScalars.elementsEqual(expected.unicodeScalars) { return "\(type) \(result.text) / \(expected)" }
        return nil
    }

    /// IdnaTest: IdnaTestV2.txt (idnaTestOneLine).
    @Test func IdnaTest() throws {
        let text = try String(contentsOfFile: testData + "IdnaTestV2.txt", encoding: .utf8)
        var checked = 0, failures = 0, skipped = 0
        for line in text.split(separator: "\n") {
            let data = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
            let fields = data.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 7 else { continue }
            guard let source = field(fields[0], ""), let toUnicode = field(fields[1], source), let toAsciiN = field(fields[3], toUnicode),
                  let toAsciiT = field(fields[5], toAsciiN) else { skipped += 1; continue }
            let toUnicodeStatus = fields[2]
            let toAsciiNStatus = fields[4].isEmpty ? toUnicodeStatus : fields[4]
            let toAsciiTStatus = fields[6].isEmpty ? toAsciiNStatus : fields[6]
            checked += 1
            let wrong = [check("toUnicodeNontrans", toUnicode, nontrans.toUnicode(source), toUnicodeStatus),
                         check("toASCIINontrans", toAsciiN, nontrans.toASCII(source), toAsciiNStatus),
                         check("toASCIITrans", toAsciiT, trans.toASCII(source), toAsciiTStatus)].compactMap { $0 }
            if !wrong.isEmpty {
                failures += 1
                if failures <= 5 { Issue.record("\(fields[0]): \(wrong.joined(separator: "; "))") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked > 6000, "\(checked), \(skipped) skipped")
    }

    /// TestSomeCases in part: known results.
    /// The ASCII path of `normalize` (S2, 2026-11-28): the mapping of the data lowercases A to Z and keeps every other
    /// ASCII character.
    @Test func asciiMapping() {
        let p = full.idnaData.converter()
        for c in UInt32(0)..<0x80 {
            let value = p.data.mapping.value(c)
            if (0x41...0x5A).contains(c) {
                var mapped: [UInt32] = []
                p.data.mapping.appendUnits(Int(value >> 8), Int((value >> 1) & 0x7F), to: &mapped)
                #expect(value & 1 != 0 && mapped == [c + 0x20], "\(c)")
            } else {
                #expect(value & 1 == 0, "\(c)")
            }
        }
    }

    @Test func someCases() {
        let p = full.idnaData.converter()
        #expect(p.toASCII("www.eXample.cOm").text == "www.example.com")
        #expect(p.toASCII("Bücher.de").text == "xn--bcher-kva.de")
        #expect(p.toUnicode("xn--bcher-kva.de").text == "bücher.de")
        #expect(p.toASCII("faß.de").text == "xn--fa-hia.de")
        let transitional = full.idnaData.converter(options: [])
        #expect(transitional.toASCII("faß.de").text == "fass.de" && transitional.toASCII("faß.de").isTransitionalDifferent)
        #expect(p.toASCII("a..b").errors.contains(.emptyLabel))
        #expect(p.labelToASCII("-abc").errors.contains(.leadingHyphen))
    }

    /// The default options (decision 153) check bidi and joiners, which ICU4C's default (0x30) does not: a right-to-left
    /// label that ends with a Latin letter, and a zero width joiner that does not follow a virama. Both are errors in
    /// ICU4C with these options (Verification/oracle/icu_idna.cpp, the set 0x3C), and not with its default.
    @Test func defaultOptions() {
        #expect(DomainNameConverter.Options.default.rawValue == 0x3C)
        let p = full.idnaData.converter()
        let icuDefault = full.idnaData.converter(options: [.nontransitionalToASCII, .nontransitionalToUnicode])
        #expect(p.toASCII("\u{05D0}a.com").errors.contains(.bidi) && icuDefault.toASCII("\u{05D0}a.com").errors.isEmpty)
        #expect(p.toASCII("a\u{200D}b.com").errors.contains(.contextJ) && icuDefault.toASCII("a\u{200D}b.com").errors.isEmpty)
    }
}

/// ICU4C's uts46test.cpp tests that the audit listed as missing (overnight D9): TestNotSTD3, TestInvalidPunycodeDigits,
/// TestACELabelEdgeCases, TestDefaultNontransitional. TestTooLong is not applicable (it tests ICU4C's public Punycode
/// API, which icu4s does not have).
struct UTS46EdgeTests {
    private func converter(_ options: DomainNameConverter.Options) -> DomainNameConverter { full.idnaData.converter(options: options) }

    @Test func notSTD3() {
        let not3 = converter(.checkBidi)
        let result = not3.toUnicode("\u{0}A_2+2=4\n.e\u{DF}en.net")
        #expect(result.text == "\u{0}a_2+2=4\n.essen.net" && result.errors.isEmpty, "\(result)")
        let ascii = not3.toASCII("a z.xn--4db.edu")
        #expect(ascii.text == "a z.xn--4db.edu" && ascii.errors == .bidi, "\(ascii)")
    }

    @Test func invalidPunycodeDigits() {
        let idna = converter([])
        let normal = idna.toUnicode("xn--pleP")
        #expect(!normal.errors.contains(.punycode) && normal.text == "ᔼᔴ", "\(normal)")
        for name in ["xn--pleѐ", "xn--ple/", "xn--ple:", "xn--ple@", "xn--ple[", "xn--ple`", "xn--ple{"] {
            #expect(idna.toUnicode(name).errors.contains(.punycode), "\(name)")
        }
    }

    @Test func aceLabelEdgeCases() {
        let idna = converter([])
        #expect(idna.labelToUnicode("xn--").errors.contains(.invalidACELabel))
        #expect(idna.labelToUnicode("xN--ASCII-").errors.contains(.invalidACELabel))
        #expect(idna.labelToUnicode("Xn---").errors.contains(.punycode))
        #expect(idna.labelToUnicode("xn--xn---epa").errors.contains(.invalidACELabel))
    }

    @Test func defaultNontransitional() {
        let forZero = converter([]), forDefault = converter(.default)
        #expect(forZero.labelToUnicode("Fⓤßẞ").text == "fussss")
        #expect(forZero.labelToASCII("Fⓤßẞ").text == "fussss")
        #expect(forDefault.labelToUnicode("Fⓤßẞ").text == "fußß")
        #expect(forDefault.labelToASCII("Fⓤßẞ").text == "xn--fu-hiaa")
    }
}

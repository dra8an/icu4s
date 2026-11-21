// ICU4C's tests of UTS #46 (test/intltest/uts46test.cpp: IdnaTest with Unicode's IdnaTestV2.txt; TestAPI, TestSomeCases
// in part) on the module IDNA. IdnaTestV2.txt is read from ICU4C's source tree. Every source of it is compared with
// ICU4C's UTS46 (4 functions, 4 sets of options) by Scripts/verify-icu4c.sh idna.

import Foundation
import Testing
import Core
import IDNA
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
    let trans = full.idnaData.uts46(options: [.useSTD3Rules, .checkBidi, .checkContextJ, .checkContextO])
    let nontrans = full.idnaData.uts46(options: [.useSTD3Rules, .checkBidi, .checkContextJ, .checkContextO, .nontransitionalToASCII, .nontransitionalToUnicode])

    /// s16FromField: blank is another field, "" the empty string.
    func field(_ text: String, _ sameAs: String?) -> String? {
        if text.isEmpty { return sameAs }
        if text == "\"\"" { return "" }
        return unescape(text)
    }

    /// checkIdnaTestResult: errors exactly when the status is not [], but ICU4C does not report the empty root label
    /// (a trailing dot) in toASCII; the result where there is no error.
    func check(_ type: String, _ expected: String, _ result: IDNAResult, _ status: String) -> String? {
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
            let wrong = [check("toUnicodeNontrans", toUnicode, nontrans.nameToUnicode(source), toUnicodeStatus),
                         check("toASCIINontrans", toAsciiN, nontrans.nameToASCII(source), toAsciiNStatus),
                         check("toASCIITrans", toAsciiT, trans.nameToASCII(source), toAsciiTStatus)].compactMap { $0 }
            if !wrong.isEmpty {
                failures += 1
                if failures <= 5 { Issue.record("\(fields[0]): \(wrong.joined(separator: "; "))") }
            }
        }
        #expect(failures == 0, "\(failures) of \(checked)")
        #expect(checked > 6000, "\(checked), \(skipped) skipped")
    }

    /// TestSomeCases in part: known results.
    @Test func someCases() {
        let p = full.idnaData.uts46()
        #expect(p.nameToASCII("www.eXample.cOm").text == "www.example.com")
        #expect(p.nameToASCII("Bücher.de").text == "xn--bcher-kva.de")
        #expect(p.nameToUnicode("xn--bcher-kva.de").text == "bücher.de")
        #expect(p.nameToASCII("faß.de").text == "xn--fa-hia.de")
        let transitional = full.idnaData.uts46(options: [])
        #expect(transitional.nameToASCII("faß.de").text == "fass.de" && transitional.nameToASCII("faß.de").isTransitionalDifferent)
        #expect(p.nameToASCII("a..b").errors.contains(.emptyLabel))
        #expect(p.labelToASCII("-abc").errors.contains(.leadingHyphen))
    }
}

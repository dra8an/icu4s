// CLDR's person name tests (common/testData/personNameTest of CLDR 49; Tests/Golden/person-names.tsv, made by
// Verification/person_name_cases.py), the tests that ICU4J's PersonNameConsistencyTest runs (overnight T9).

import PersonNames
import Testing
import DataKit
import TestSupport

@Suite struct PersonNameTests {
    @Test func cldrTestFiles() {
        let data = full.personNameData
        var name = PersonName(), fileLocale = ""
        var cases = 0, wrong: [String] = [], wrongByFile: [String: Int] = [:]
        for line in golden("person-names.tsv") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if f[0] == "N" {
                fileLocale = LocaleForm.bcp47(f[1])    // CLDR's file names are in ICU's form (decision 214)
                name = PersonName()
                for field in f[2].split(separator: "\u{1F}") {
                    let pair = field.split(separator: "=", maxSplits: 1).map(String.init)
                    switch pair[0] {
                    case "locale": name.locale = LocaleForm.bcp47(pair[1])
                    case "title": name.title = pair[1]
                    case "given": name.given = pair[1]
                    case "given-informal": name.givenInformal = pair[1]
                    case "given2": name.given2 = pair[1]
                    case "surname": name.surname = pair[1]
                    case "surname-prefix": name.surnamePrefix = pair[1]
                    case "surname-core": name.surnameCore = pair[1]
                    case "surname2": name.surname2 = pair[1]
                    case "generation": name.generation = pair[1]
                    case "credentials": name.credentials = pair[1]
                    default: Issue.record("unknown field \(pair[0])")
                    }
                }
                continue
            }
            let codes = Array(f[2])
            for k in stride(from: 0, to: codes.count, by: 4) {
                let order: PersonNameFormatter.DisplayOrder = codes[k] == "g" ? .givenFirst : codes[k] == "s" ? .surnameFirst : .sorting
                let length: PersonNameFormatter.Length = codes[k + 1] == "l" ? .long : codes[k + 1] == "m" ? .medium : .short
                let usage: PersonNameFormatter.Usage = codes[k + 2] == "r" ? .referring : codes[k + 2] == "a" ? .addressing : .monogram
                let formality: PersonNameFormatter.Formality = codes[k + 3] == "f" ? .formal : .informal
                let formatter = PersonNameFormatter(data: data, inLocaleIdentifier: fileLocale, length: length, usage: usage, formality: formality,
                                                    displayOrder: order, surnameAllCaps: false)
                let got = formatter.format(name)
                cases += 1
                if got != f[1] {
                    wrongByFile[fileLocale, default: 0] += 1
                    if wrong.count < 30 { wrong.append("\(fileLocale) \(String(codes[k..<(k + 4)])) \(name): \(got) | CLDR \(f[1])") }
                }
            }
        }
        let failed = wrongByFile.values.reduce(0, +)
        #expect(cases == 37296)
        // Known (Verification/known-differences.md): 1 case of my, the initials of "ဘရူ", one word for ICU4C 80's
        // Burmese dictionary (as icu4s), two for the CLDR test ("ဘ. ရူ.").
        #expect(failed == 1 && wrongByFile["my"] == 1, "\(failed) of \(cases) differ, by file: \(wrongByFile.sorted { $0.value > $1.value }.prefix(30))\n\(wrong.joined(separator: "\n"))")
    }
}

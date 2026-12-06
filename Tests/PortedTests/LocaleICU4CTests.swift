// ICU4C's tests of Locale (intltest/loctest.cpp) that are about a BCP 47 identifier's parts, run with `Locale`
// (question 25, decisions 214–216). ICU4C's identifiers in ICU's form are read through `LocaleForm.bcp47` (as ICU4C's
// uloc_toLanguageTag). The others of loctest.cpp: ported elsewhere (LocaleTransformTests, LocaleTransformICU4CTests) or
// not applicable by design (Verification/icu4c-test-audit.tsv).

import Testing
import DataKit
import Locales

@Suite struct LocaleICU4CTests {
    @Test func TestUnd() throws {
        // ICU4C's "", "root" and "und" are all "und"; in BCP 47 only "und" is an identifier (decision 214), and ICU's
        // names of the root read as it.
        #expect(try Locale("und").identifier == "und" && Locale(language: "und").identifier == "und")
        #expect(throws: LocaleParseError.self) { try Locale("") }
        #expect(throws: LocaleParseError.self) { try Locale("root") }
        #expect(LocaleForm.bcp47("") == "und" && LocaleForm.bcp47("root") == "und")
    }

    @Test func TestUndScript() throws {
        let locale = try Locale("und-Cyrl")
        #expect(locale.language == "und" && locale.script == "Cyrl" && locale.region == nil && locale.identifier == "und-Cyrl")
        #expect(try Locale(language: "und", script: "Cyrl") == locale && LocaleForm.bcp47("_Cyrl") == "und-Cyrl")
    }

    @Test func TestUndRegion() throws {
        let locale = try Locale("und-AQ")
        #expect(locale.language == "und" && locale.script == nil && locale.region == "AQ" && locale.identifier == "und-AQ")
        #expect(try Locale(language: "und", region: "AQ") == locale && LocaleForm.bcp47("_AQ") == "und-AQ")
    }

    @Test func TestToLanguageTagOmitTrue() throws {
        #expect(try Locale("en-u-kn-true").identifier == "en-u-kn" && Locale("en-u-kn").identifier == "en-u-kn")
        #expect(try Locale("de-u-co").identifier == "de-u-co")
        #expect(try Locale(LocaleForm.bcp47("de@collation=yes")).identifier == "de-u-co")
        // ICU4C also leaves out "yes" in BCP 47 ("de-u-co-yes" gives "de-u-co"), its legacy word for true; UTS #35 and
        // ICU4X leave out only "true" (known-differences.md, "Locale identifiers").
        #expect(try Locale("de-u-co-yes").identifier == "de-u-co-yes")
    }

    @Test func TestBug13417VeryLongLanguageTag() throws {
        let tag = "zh-x" + String(repeating: "-foo-bar-baz", count: 13) + "-fxx"
        #expect(try Locale(tag).identifier == tag)
    }

    @Test func TestCreateUnicodeKeywords() throws {
        let locale = try Locale(LocaleForm.bcp47("de@calendar=buddhist;collation=phonebook"))
        #expect(locale.keywords.map(\.key) == ["ca", "co"])
    }

    @Test func TestCreateUnicodeKeywordSet() throws {
        let locale = try Locale(LocaleForm.bcp47("de@calendar=buddhist;collation=phonebook"))
        #expect(Set(locale.keywords.map(\.key)) == ["ca", "co"] && locale.keywords.count == 2)
    }

    @Test func TestGetUnicodeKeywordValueStdString() throws {
        #expect(try Locale(LocaleForm.bcp47("de@calendar=buddhist;collation=phonebook")).keyword("co") == "phonebk")
    }
}

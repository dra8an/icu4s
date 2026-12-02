// ICU4C's test of the names of converters in standards (cintltst/stdnmtst.c), in Swift, with the names of the full data.
// The C test also reads the names as UChar strings and again after uenum_reset; those are parts of ICU4C's API that
// this library does not have (a list is an array).

import Testing
@testable import Converters
@testable import StatefulConverters
@testable import TableConverters
import TestSupport

@Suite struct StandardNamesTests {
    let names = LoadedData.full.converterNames

    @Test func TestStandardName() {
        let standards = names.standards
        // Each standard has a name, but the last, which is "": the names of no standard.
        #expect(!standards.isEmpty && standards.dropLast().allSatisfy { !$0.isEmpty } && standards.last == "")
        for (name, standard, expected) in [("ibm-1208", "MIME", "UTF-8"), ("ascii", "MIME", "US-ASCII"), ("csiso2022jp2", "MIME", "ISO-2022-JP-2"),
                                           ("Iso20-22__cN", "IANA", "ISO-2022-CN"), ("ascii", "IANA", "ANSI_X3.4-1968"), ("cp850", "IANA", "IBM850"),
                                           ("crazy", "MIME", nil), ("ASCII", "crazy", nil), ("LMBCS-1", "MIME", nil)] as [(String, String, String?)] {
            #expect(names.standardName(of: name, standard: standard) == expected, "\(name) \(standard)")
        }
    }

    @Test func TestCanonicalName() {
        for (name, standard, expected) in [
            ("UTF-8", "IANA", "UTF-8"), ("UTF-8", "MIME", "UTF-8"), ("ibm-1208", "IBM", "UTF-8"), ("ibm-5305", "IBM", "UTF-8"),
            ("ibm-5305", "MIME", nil), ("ascii", "MIME", nil), ("ibm-1208", "IANA", nil), ("ibm-5305", "IANA", nil),
            ("cp1208", "", "UTF-8"), ("UTF16_BigEndian", "", "UTF-16BE"), ("ISO-2022-CN", "IANA", "ISO_2022,locale=zh,version=0"),
            ("Shift_JIS", "MIME", "ibm-943_P15A-2003"), ("Shift_JIS", "", "ibm-943_P130-1999"), ("ibm-943", "", "ibm-943_P15A-2003"),
            ("ibm-943", "IBM", "ibm-943_P130-1999"), ("ibm-1363", "", "ibm-1363_P11B-1998"), ("ibm-1363", "IBM", "ibm-1363_P110-1997"),
            ("crazy", "MIME", nil), ("ASCII", "crazy", nil),
        ] as [(String, String, String?)] {
            #expect(names.canonicalName(of: name, standard: standard) == expected, "\(name) \(standard)")
        }
    }

    @Test func TestStandardNames() {
        let asciiIANA = ["ANSI_X3.4-1968", "US-ASCII", "ASCII", "ANSI_X3.4-1986", "ISO_646.irv:1991", "ISO646-US", "us", "csASCII", "iso-ir-6", "cp367", "IBM367"]
        #expect(names.standardNames(of: "ASCII", standard: "IANA") == asciiIANA)
        #expect(names.standardNames(of: "US-ASCII", standard: "IANA") == asciiIANA)
        #expect(names.standardNames(of: "ASCII", standard: "MIME") == ["US-ASCII"])
        #expect(names.standardNames(of: "ascii", standard: "mime") == ["US-ASCII"])
        // No such standard, no such converter: no list. A converter with no name in the standard: an empty list.
        #expect(names.standardNames(of: "ASCII", standard: "crazy") == nil && names.standardNames(of: "crazy", standard: "MIME") == nil)
        #expect(names.standardNames(of: "LMBCS-1", standard: "MIME") == [])
        #expect(names.standardNames(of: "ISO_2022,locale=ko,version=0", standard: "MIME") == ["ISO-2022-KR"])
        #expect(names.standardNames(of: "csiso2022kr", standard: "MIME") == ["ISO-2022-KR"])
    }
}

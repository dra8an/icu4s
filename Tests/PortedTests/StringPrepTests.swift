// ICU4C's tests of StringPrep (test/cintltst/spreptst.c: TestStringPrepProfiles) on the module StringPrep. Every code
// point alone and 20,000 random texts in every profile, with and without USPREP_ALLOW_UNASSIGNED, are compared with
// ICU4C by Scripts/verify-icu4c.sh stringprep.

import Testing
import Core
import StringPrep
import TestSupport

@Suite struct StringPrepTest {
    /// Each case: the profile's file of ICU4C (usprep.cpp PROFILE_NAMES), the source, the result (nil: an error).
    static let cases: [(String, String, String?)] = [
        ("rfc4013", "user:\u{00A0}\u{0AC6}\u{1680}\u{00AD}password1", "user: \u{0AC6} password1"),
        ("rfc4011", "Policy\u{034F}\u{200D}Base\u{0020}d\u{1806}\u{200C}", "PolicyBase d"),
        ("rfc4505", "Anony\u{0020}\u{00A0}mous\u{3000}\u{0B9D}\u{034F}\u{00AD}", "Anony\u{0020}\u{00A0}mous\u{3000}\u{0B9D}\u{034F}\u{00AD}"),
        ("rfc4518", "Ldap\u{FB01}\u{00AD}Test\u{0020}\u{00A0}\u{2062}ing", "LdapfiTest  ing"),
        ("rfc4518ci", "Ldap\u{FB01}\u{00AD}Test\u{0020}\u{00A0}\u{2062}ing12345", "ldapfitest  ing12345"),
        ("rfc3920res", "ServerXM\u{2060}\u{FE00}\u{FE09}PP s p ", "ServerXMPP s p "),
        ("rfc3920node", "Server\u{200D}XMPPGreEK\u{03D0}", "serverxmppgreek\u{03B2}"),
        ("rfc3722", "InternetSmallComputer\u{FB01}\u{0032}\u{2075}Interface", "internetsmallcomputerfi25interface"),
        ("rfc3722", "FAILThisShouldFailBecauseOfThis\u{002F}", nil),
        ("rfc3530cs", "\u{00AD}User\u{2060}Name@ \u{06DD}DOMAIN.com", "UserName@ \u{06DD}DOMAIN.com"),
        ("rfc3530csci", "\u{00AD}User\u{2060}Name@ \u{06DD}DOMAIN.com", "username@ \u{06DD}domain.com"),
        ("rfc3491", "AA\u{200C}\u{200D} @@DomAin.org", "aa @@domain.org"),          // NFS4_CIS_PREP
        ("rfc3530mixp", "PrefixUser \u{007F}\u{FB01}End", "PrefixUser \u{007F}fiEnd"),
        ("rfc3491", "SuffixDomain \u{007F}\u{FB01}EnD", "suffixdomain \u{007F}fiend"),  // NFS4_MIXED_PREP_SUFFIX
    ]

    @Test func TestStringPrepProfiles() {
        for (file, source, expected) in Self.cases {
            let result = try? full.stringPrepProfile(file).prepare(source, allowUnassigned: true)
            #expect(result.map { Array($0.unicodeScalars) } == expected.map { Array($0.unicodeScalars) }, "\(file): \(source)")
        }
    }

    /// The errors with the character that fails (decision 158); ICU4C's errors and offsets for the same texts in SASLprep
    /// (its oracle: U_STRINGPREP_PROHIBITED_ERROR 1, U_STRINGPREP_UNASSIGNED_ERROR 1, U_STRINGPREP_CHECK_BIDI_ERROR 0).
    @Test func errors() throws {
        let saslprep = full.stringPrepProfile("rfc4013")
        func failure(_ text: String) -> (StringPrepError, Int)? {
            do { _ = try saslprep.prepareReportingOffset(text); return nil } catch { return (error.error, error.offset) }
        }
        #expect(failure("I\u{7}X")! == (.prohibited("\u{7}"), 1))
        #expect(failure("a\u{221}b")! == (.unassigned("\u{221}"), 1))
        #expect(failure("\u{627}1")! == (.bidi, 0))
        // The public error: the same, without the offset.
        do {
            _ = try saslprep.prepare("a\u{221}b")
            Issue.record("no error")
        } catch {
            #expect(error == .unassigned("\u{221}"))
        }
        #expect(try saslprep.prepare("a\u{221}b", allowUnassigned: true) == "a\u{221}b")
    }
}

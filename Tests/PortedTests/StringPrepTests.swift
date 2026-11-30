// ICU4C's tests of StringPrep (test/cintltst/spreptst.c: TestStringPrepProfiles) on the module StringPrep. Every code
// point alone and 20,000 random texts in every profile, with and without USPREP_ALLOW_UNASSIGNED, are compared with
// ICU4C by Scripts/verify-icu4c.sh stringprep.

import Foundation
import Testing
import Core
import StringPrep
import UnicodeProperties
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

/// spreptst.c's conformanceTestCases (profile nfs4_cis_prep): comment, input, output, the expected error (nil: none).
private let conformanceTestCases: [(String, String, String?, String?)] = [
    ("Case folding ASCII U+0043 U+0041 U+0046 U+0045", "CAFE", "cafe", nil),
    ("Case folding 8bit U+00DF (german sharp s)", "\u{DF}", "ss", nil),
    ("Non-ASCII multibyte space character U+1680", "\u{1680}", nil, "prohibited"),
    ("Non-ASCII 8bit control character U+0085", "\u{85}", nil, "prohibited"),
    ("Non-ASCII multibyte control character U+180E", "\u{180E}", nil, "prohibited"),
    ("Non-ASCII control character U+1D175", "\u{1D175}", nil, "prohibited"),
    ("Plane 0 private use character U+F123", "\u{F123}", nil, "prohibited"),
    ("Plane 15 private use character U+F1234", "\u{F1234}", nil, "prohibited"),
    ("Plane 16 private use character U+10F234", "\u{10F234}", nil, "prohibited"),
    ("Non-character code point U+8FFFE", "\u{8FFFE}", nil, "prohibited"),
    ("Non-character code point U+10FFFF", "\u{10FFFF}", nil, "prohibited"),
    ("Non-plain text character U+FFFD", "\u{FFFD}", nil, "prohibited"),
    ("Ideographic description character U+2FF5", "\u{2FF5}", nil, "prohibited"),
    ("Display property character U+0341", "\u{341}", "\u{301}", nil),
    ("Left-to-right mark U+200E", "\u{200E}", "\u{301}", "prohibited"),
    ("Deprecated U+202A", "\u{202A}", "\u{301}", "prohibited"),
    ("Language tagging character U+E0001", "\u{E0001}", "\u{301}", "prohibited"),
    ("Language tagging character U+E0042", "\u{E0042}", nil, "prohibited"),
    ("Bidi: RandALCat character U+05BE and LCat characters", "foo\u{5BE}bar", nil, "bidi"),
    ("Bidi: RandALCat character U+FD50 and LCat characters", "foo\u{FD50}bar", nil, "bidi"),
    ("Bidi: RandALCat character U+FB38 and LCat characters", "foo\u{FE76}bar", "foo \u{64E}bar", nil),
    ("Bidi: RandALCat without trailing RandALCat U+0627 U+0031", "\u{627}1", nil, "bidi"),
    ("Bidi: RandALCat character U+0627 U+0031 U+0628", "\u{627}1\u{628}", "\u{627}1\u{628}", nil),
    ("Unassigned code point U+E0002", "\u{E0002}", nil, "unassigned")]

/// spreptst.c's mixed_prep_data.
private let mixedPrepData = ["OWNER@", "GROUP@", "EVERYONE@", "INTERACTIVE@", "NETWORK@", "DIALUP@", "BATCH@", "ANONYMOUS@", "AUTHENTICATED@", "\u{930}\u{94D}\u{92E}\u{94D}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}@slip129-37-118-146.nc.us.ibm.net", "\u{936}\u{94D}\u{930}\u{940}\u{92E}\u{926}\u{94D}@saratoga.pe.utexas.edu", "\u{92D}\u{917}\u{935}\u{926}\u{94D}\u{917}\u{940}\u{924}\u{93E}@dial-120-45.ots.utexas.edu", "\u{905}\u{927}\u{94D}\u{92F}\u{93E}\u{92F}@woo-085.dorms.waller.net", "\u{905}\u{930}\u{94D}\u{91C}\u{941}\u{928}@hd30-049.hil.compuserve.com", "\u{935}\u{93F}\u{937}\u{93E}\u{926}@pem203-31.pe.ttu.edu", "\u{92F}\u{94B}\u{917}@56K-227.MaxTNT3.pdq.net", "\u{927}\u{943}\u{924}\u{930}\u{93E}\u{937}\u{94D}\u{91F}\u{94D}\u{930}@dial-36-2.ots.utexas.edu", "\u{909}\u{935}\u{93E}\u{91A}\u{943}@slip129-37-23-152.ga.us.ibm.net", "\u{927}\u{930}\u{94D}\u{92E}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}@ts45ip119.cadvision.com", "\u{915}\u{941}\u{930}\u{941}\u{915}\u{94D}\u{937}\u{947}\u{924}\u{94D}\u{930}\u{947}@sdn-ts-004txaustP05.dialsprint.net", "\u{938}\u{92E}\u{935}\u{947}\u{924}\u{93E}@bar-tnt1s66.erols.com", "\u{92F}\u{941}\u{92F}\u{941}\u{924}\u{94D}\u{938}\u{935}\u{903}@101.st-louis-15.mo.dial-access.att.net", "\u{92E}\u{93E}\u{92E}\u{915}\u{93E}\u{903}@h92-245.Arco.COM", "\u{92A}\u{93E}\u{923}\u{94D}\u{921}\u{935}\u{93E}\u{936}\u{94D}\u{91A}\u{948}\u{935}@dial-13-2.ots.utexas.edu", "\u{915}\u{93F}\u{92E}\u{915}\u{941}\u{930}\u{94D}\u{935}\u{924}@net-redynet29.datamarkets.com.ar", "\u{938}\u{902}\u{91C}\u{935}@ccs-shiva28.reacciun.net.ve", "\u{C30}\u{C18}\u{C41}\u{C30}\u{C3E}\u{C2E}\u{C4D}@7.houston-11.tx.dial-access.att.net", "\u{C35}\u{C3F}\u{C36}\u{C4D}\u{C35}\u{C28}\u{C3E}\u{C27}@ingw129-37-120-26.mo.us.ibm.net", "\u{C06}\u{C28}\u{C02}\u{C26}\u{C4D}@dialup6.austintx.com", "\u{C35}\u{C26}\u{C4D}\u{C26}\u{C3F}\u{C30}\u{C3E}\u{C1C}\u{C41}@dns2.tpao.gov.tr", "\u{C30}\u{C3E}\u{C1C}\u{C40}\u{C35}\u{C4D}@slip129-37-119-194.nc.us.ibm.net", "\u{C15}\u{C36}\u{C30}\u{C2C}\u{C3E}\u{C26}@cs7.dillons.co.uk.203.119.193.in-addr.arpa", "\u{C38}\u{C02}\u{C1C}\u{C40}\u{C35}\u{C4D}@swprd1.innovplace.saskatoon.sk.ca", "\u{C15}\u{C36}\u{C30}\u{C2C}\u{C3E}\u{C26}@bikini.bologna.maraut.it", "\u{C38}\u{C02}\u{C1C}\u{C40}\u{C2C}\u{C4D}@node91.subnet159-198-79.baxter.com", "\u{C38}\u{C46}\u{C28}\u{C4D}\u{C17}\u{C41}\u{C2A}\u{C4D}\u{C24}@cust19.max5.new-york.ny.ms.uu.net", "\u{C05}\u{C2E}\u{C30}\u{C47}\u{C02}\u{C26}\u{C4D}\u{C30}@balexander.slip.andrew.cmu.edu", "\u{C39}\u{C28}\u{C41}\u{C2E}\u{C3E}\u{C28}\u{C41}\u{C32}@pool029.max2.denver.co.dynip.alter.net", "\u{C30}\u{C35}\u{C3F}@cust49.max9.new-york.ny.ms.uu.net", "\u{C15}\u{C41}\u{C2E}\u{C3E}\u{C30}\u{C4D}@s61.abq-dialin2.hollyberry.com", "\u{C35}\u{C3F}\u{C36}\u{C4D}\u{C35}\u{C28}\u{C3E}\u{C27}@\u{917}\u{928}\u{947}\u{936}.sanjose.ibm.com", "\u{C06}\u{C26}\u{C3F}\u{C24}\u{C4D}\u{C2F}@www.\u{E0}\u{B3}\u{AF}.com", "\u{C15}\u{C02}\u{C26}\u{C4D}\u{C30}\u{C47}\u{C17}\u{C41}\u{C32}@www.\u{C2}\u{A4}.com", "\u{C36}\u{C4D}\u{C30}\u{C40}\u{C27}\u{C30}\u{C4D}@www.\u{C2}\u{A3}.com", "\u{C15}\u{C02}\u{C1F}\u{C2E}\u{C36}\u{C46}\u{C1F}\u{C4D}\u{C1F}\u{C3F}@%", "\u{C2E}\u{C3E}\u{C27}\u{C35}\u{C4D}@\u{5C}\u{5C}", "\u{C26}\u{C46}\u{C36}\u{C46}\u{C1F}\u{C4D}\u{C1F}\u{C3F}@www.!.com", "test@www.$.com", "help@\u{C3}\u{BC}.com"]

private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

private func failure(_ profile: StringPrepProfile, _ text: String, allowUnassigned: Bool = false) -> StringPrepError? {
    do { _ = try profile.prepare(text, allowUnassigned: allowUnassigned); return nil } catch { return error }
}

private func errorName(_ error: StringPrepError?) -> String? {
    switch error {
    case nil: return nil
    case .prohibited: return "prohibited"
    case .unassigned: return "unassigned"
    case .bidi: return "bidi"
    }
}

/// ICU4C's NFS4 tests of spreptst.c (the fallback of the run, 2026-11-25), with ICU4C's names and expected values. ICU4C
/// builds test profiles from test/testdata (nfscsi, nfscss, nfscis, nfsmxs, nfsmxp); their tables are the same as those of
/// the built-in profiles rfc3530csci, rfc3530cs, rfc3491 and rfc3530mixp (the files differ only in the lines
/// "@normalize" and "@check-bidi"), so the tests run on those.
@Suite struct NFS4StringPrepTest {
    /// doStringPrepTest (sprpdata.c): each line of the profile's file. A mapped code point gives its mapping (after
    /// normalization in a profile that normalizes); an unassigned one fails as unassigned; a prohibited one fails as
    /// prohibited. Surrogates are left out (a Swift string has none).
    private func checkData(_ file: String, _ profileName: String, normalizes: Bool) throws {
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/test/testdata/" + file
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let profile = full.stringPrepProfile(profileName)
        func scalars(_ field: Substring) -> String {
            String(String.UnicodeScalarView(field.split(separator: " ").map { Unicode.Scalar(UInt32($0, radix: 16)!)! }))
        }
        var checked = 0, failures = 0, normalizedAway = 0
        func fail(_ message: String) { failures += 1; if failures <= 5 { Issue.record("\(file): \(message)") } }
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].split(separator: ";", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces)[...] }
            guard fields.count >= 3 else { continue }
            let bounds = fields[0].components(separatedBy: "..").map { UInt32($0, radix: 16)! }
            for c in bounds[0]...(bounds.last!) where !(0xD800...0xDFFF).contains(c) {
                let source = String(Unicode.Scalar(c)!)
                checked += 1
                switch fields[2] {
                case "MAP":
                    let mapping = scalars(fields[1])
                    let expected = normalizes ? ((try? profile.prepare(mapping, allowUnassigned: true)) ?? "?") : mapping
                    let made = try? profile.prepare(source, allowUnassigned: true)
                    if !(made.map { $0.unicodeScalars.elementsEqual(expected.unicodeScalars) } ?? false) { fail("\(fields[0]) → \(String(describing: made))") }
                case "UNASSIGNED":
                    if failure(profile, source) != .unassigned(Unicode.Scalar(c)!) { fail("\(fields[0]) \(String(c, radix: 16)) not unassigned") }
                case "PROHIBITED":
                    // ICU4C's test reads the profile's trie; prepare checks the text after normalization, so a prohibited
                    // character that NFKC changes (U+00A0 and U+2000...U+200B to U+0020) passes when the profile normalizes.
                    let error = failure(profile, source, allowUnassigned: true)
                    if error == nil, normalizes, let made = try? profile.prepare(source, allowUnassigned: true), !same(made, source) { normalizedAway += 1; continue }
                    if error != .prohibited(Unicode.Scalar(c)!) { fail("\(fields[0]) \(String(c, radix: 16)) not prohibited") }
                default: fail("type \(fields[2])")
                }
            }
        }
        #expect(failures == 0, "\(file): \(failures) of \(checked)")
        #expect(checked > 1000, "\(file): \(checked)")
        #expect(normalizedAway <= 22, "\(file): \(normalizedAway)")
    }

    @Test func Test_nfs4_cs_prep_data() throws {
        try checkData("nfs4_cs_prep_ci.txt", "rfc3530csci", normalizes: false)
        try checkData("nfs4_cs_prep_cs.txt", "rfc3530cs", normalizes: false)
    }

    @Test func Test_nfs4_cis_prep_data() throws {
        try checkData("nfs4_cis_prep.txt", "rfc3491", normalizes: true)
    }

    @Test func Test_nfs4_mixed_prep_data() throws {
        try checkData("nfs4_mixed_prep_s.txt", "rfc3491", normalizes: true)
        try checkData("nfs4_mixed_prep_p.txt", "rfc3530mixp", normalizes: true)
    }

    /// nfs4_cs_prepare: case sensitive (nfscss) or not (nfscsi). ICU4C's nfscss has no bidi check, so its first case (Korean
    /// with Arabic letters) passes there; rfc3530cs checks bidi (RFC 3530), so here that text fails the bidi check.
    @Test func Test_nfs4_cs_prep() {
        let cs = full.stringPrepProfile("rfc3530cs"), csci = full.stringPrepProfile("rfc3530csci")
        let mixed = "\u{C138}\u{ACC4}\u{C758}\u{BAA8}\u{B4E0}\u{C0AC}\u{B78C}\u{B4E4}\u{C774}\u{644}\u{64A}\u{647}\u{D55C}\u{AD6D}\u{C5B4}\u{B97C}\u{C774}\u{D574}\u{D55C}\u{B2E4}\u{BA74}"
        #expect(failure(cs, mixed) == .bidi)
        let unnormalized = "www.\u{E0}\u{B3}\u{AF}.com"
        #expect((try? csci.prepare(unnormalized)).map { same($0, unnormalized) } == true)
        #expect((try? cs.prepare("THISISATEST")).map { same($0, "THISISATEST") } == true)
        #expect((try? csci.prepare("THISISATEST")).map { same($0, "thisisatest") } == true)
    }

    /// The conformance cases on nfs4_cis_prep (nfscis: the tables of rfc3491, with normalization and the bidi check).
    @Test func Test_nfs4_cis_prep() {
        let profile = full.stringPrepProfile("rfc3491")
        for (comment, input, output, error) in conformanceTestCases {
            #expect(errorName(failure(profile, input)) == error, "\(comment)")
            if error == nil, let output { #expect((try? profile.prepare(input)).map { same($0, output) } == true, "\(comment)") }
        }
    }

    /// nfs4_mixed_prepare: the text before "@" in nfsmxp (rfc3530mixp), the text after it in nfsmxs (rfc3491); every
    /// item succeeds. (Its error case, "OWNER@" followed by a domain, is a rule of the test's helper nfsprep.c, not of
    /// StringPrep.)
    @Test func Test_nfs4_mixed_prep() {
        let prefixes = full.stringPrepProfile("rfc3530mixp"), suffixes = full.stringPrepProfile("rfc3491")
        for item in mixedPrepData {
            let parts = item.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)
            #expect(failure(prefixes, String(parts[0])) == nil, "\(item)")
            if parts.count > 1, !parts[1].isEmpty { #expect(failure(suffixes, String(parts[1])) == nil, "\(item)") }
        }
    }
}

/// The bidi check reads the bidi classes only for a text with a code point of `mayBeRightToLeft` (S2, 2026-11-29): every
/// code point of the data with the class R or AL must be in its ranges.
@Suite struct StringPrepRightToLeftRangesTests {
    @Test func everyRightToLeftCodePointIsInTheRanges() {
        let (table, locales) = full.table("properties/bc")
        let classes = CodePointMap(table, locales, kind: 176, name: "properties/bc", property: 0x1000)
        var outside: [UInt32] = []
        for c in UInt32(0)...0x10FFFF where (classes.value(c) == 1 || classes.value(c) == 13) && !StringPrepProfile.mayBeRightToLeft(c) {
            outside.append(c)
        }
        #expect(outside.isEmpty, "\(outside.prefix(10).map { String($0, radix: 16) })")
    }
}

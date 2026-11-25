// The profiles of ICU4C (UStringPrepProfileType), each reading only its own data (decision 112). Generated with the
// kinds of DataBuild/kind_stringprep.py.

import Core

extension StringPrepRFC3491: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3491.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 38, name: "stringprep/rfc3491")
    }
}

extension StringPrepRFC3530CS: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3530cs.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 39, name: "stringprep/rfc3530cs")
    }
}

extension StringPrepRFC3530CSCI: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3530csci.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 40, name: "stringprep/rfc3530csci")
    }
}

extension StringPrepRFC3530MIXP: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3530mixp.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 41, name: "stringprep/rfc3530mixp")
    }
}

extension StringPrepRFC3722: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3722.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 42, name: "stringprep/rfc3722")
    }
}

extension StringPrepRFC3920NODE: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3920node.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 43, name: "stringprep/rfc3920node")
    }
}

extension StringPrepRFC3920RES: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc3920res.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 44, name: "stringprep/rfc3920res")
    }
}

extension StringPrepRFC4011: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc4011.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 45, name: "stringprep/rfc4011")
    }
}

extension StringPrepRFC4013: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc4013.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 46, name: "stringprep/rfc4013")
    }
}

extension StringPrepRFC4505: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc4505.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 47, name: "stringprep/rfc4505")
    }
}

extension StringPrepRFC4518: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc4518.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 48, name: "stringprep/rfc4518")
    }
}

extension StringPrepRFC4518CI: @unchecked @retroactive Sendable {
    /// The profile of this data (data/sprep/rfc4518ci.txt of ICU4C).
    @usableFromInline
    package func profile() -> StringPrepProfile {
        StringPrepProfile(profile: profile, unicode32: unicode32, bidi: bidi, canonical: canonical, compat: compat, locales: locales, kind: 49, name: "stringprep/rfc4518ci")
    }
}

extension StringPrepProfile {
    /// ICU4C's profile nameprep (data/sprep/rfc3491.txt).
    public static var nameprep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3491.tables.profile() } }
    /// ICU4C's profile nfs4CSPrep (data/sprep/rfc3530cs.txt).
    public static var nfs4CSPrep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3530CS.tables.profile() } }
    /// ICU4C's profile nfs4CSPrepCaseInsensitive (data/sprep/rfc3530csci.txt).
    public static var nfs4CSPrepCaseInsensitive: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3530CSCI.tables.profile() } }
    /// ICU4C's profile nfs4CISPrep (data/sprep/rfc3491.txt).
    public static var nfs4CISPrep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3491.tables.profile() } }
    /// ICU4C's profile nfs4MixedPrepPrefix (data/sprep/rfc3530mixp.txt).
    public static var nfs4MixedPrepPrefix: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3530MIXP.tables.profile() } }
    /// ICU4C's profile nfs4MixedPrepSuffix (data/sprep/rfc3491.txt).
    public static var nfs4MixedPrepSuffix: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3491.tables.profile() } }
    /// ICU4C's profile iscsi (data/sprep/rfc3722.txt).
    public static var iscsi: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3722.tables.profile() } }
    /// ICU4C's profile xmppNodeprep (data/sprep/rfc3920node.txt).
    public static var xmppNodeprep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3920NODE.tables.profile() } }
    /// ICU4C's profile xmppResourceprep (data/sprep/rfc3920res.txt).
    public static var xmppResourceprep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC3920RES.tables.profile() } }
    /// ICU4C's profile mib (data/sprep/rfc4011.txt).
    public static var mib: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC4011.tables.profile() } }
    /// ICU4C's profile saslprep (data/sprep/rfc4013.txt).
    public static var saslprep: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC4013.tables.profile() } }
    /// ICU4C's profile trace (data/sprep/rfc4505.txt).
    public static var trace: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC4505.tables.profile() } }
    /// ICU4C's profile ldap (data/sprep/rfc4518.txt).
    public static var ldap: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC4518.tables.profile() } }
    /// ICU4C's profile ldapCaseInsensitive (data/sprep/rfc4518ci.txt).
    public static var ldapCaseInsensitive: StringPrepProfile { @_alwaysEmitIntoClient get { StringPrepRFC4518CI.tables.profile() } }
}

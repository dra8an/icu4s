# ``StringPrep``

StringPrep (RFC 3454): ICU4C's profiles (nameprep, SASLprep, XMPP, LDAP, NFS4, iSCSI, ...).

## Overview

StringPrep (RFC 3454) with ICU4C's profiles: nameprep (RFC 3491), SASLprep, the XMPP profiles, LDAP, NFS4,
iSCSI and others: mapping, normalization and the prohibited and bidi checks.

```swift
import Core
import StringPrep

print(try StringPrepRFC3491.tables.profile().prepare("Bücher.EXAMPLE"))   // bücher.example
```

### Data

The profile's tables (stringprep/...), the same in every locale.

"""The kind collation: the collation data of ICU4C 80 (decision 129), as Scripts/get-icu-collation.sh exports it into
work/icu-collation: the root data (ucadata.icu, the "UCol" format with its data header, as ICU4C's data has it) and, for
each locale, the compiled tailoring that ICU4C's collator of that locale uses (its default type: sv, zh-pinyin for zh,
zh-stroke for zh-Hant, none for root).

Key 0, only in root: the root data. Key 1: the tailoring of a locale (empty: the root order), an entry only where it
differs from that of its parent by truncation (ICU4C's collation data falls back by truncation, see finish()),
so that the data tool's cut by locale gives an app only the tailorings of its locales. The values have a length of 32 bits.
The module Collation reads them with the engine of the user's collation branch of swift-foundation.
"""
import os

import cldr
import tables

# The collation types of ICU4C, keys of collation/types (tables.COLLATION_TYPES). Their names in BCP 47 ("-u-co-phonebk")
# are in the module Collation.
TYPES = tables.COLLATION_TYPES


def truncated_parents(identifiers):
    """ICU4C's collation data falls back by truncation (az-IQ to az to root), not by the parents and run-time fallbacks
    of the other data (az-IQ to az-Arab): each identifier with its first truncation that is in the list, else und."""
    parents = {}
    for locale in identifiers:
        parent = locale
        while True:
            parent = parent.rsplit("-", 1)[0] if "-" in parent else "und"
            if parent in identifiers or parent == "und":
                break
        parents[locale] = None if locale == "und" else parent
    return parents


class Collation:
    kind = "collation"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        index = os.path.join(self.folder, "index.tsv")
        if not os.path.exists(index):
            raise SystemExit("no %s: run Scripts/get-icu-collation.sh first" % index)
        own = {}
        for line in open(index, encoding="utf-8"):
            locale, name = line.rstrip("\n").split("\t")
            # Every locale has an entry, an empty one for the root order: a locale whose collator is root under a parent with
            # a tailoring (az-IQ under az) must not take the parent's (the empty entries that its parent has too go away).
            # All the identifiers of the pack's list, the aliases and run-time fallbacks too (zh-AU, zh-TW): build.py adds
            # them to `locales` only after the kinds are finished, and ICU4C gives some of them their own tailoring.
            own[locale] = {1: open(os.path.join(self.folder, "tailorings", name), "rb").read() if name else b""}
        # The entries are kept against the parent by truncation, and the module Collation looks them up by truncation.
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(own, truncated_parents(own))
        table.entries.setdefault("und", {})[0] = open(os.path.join(self.folder, "ucadata.icu"), "rb").read()
        print("collation: root %d bytes, %d locales with an entry of their own, %d bytes of tailorings"
              % (len(table.entries["und"][0]), len(table.entries) - 1, sum(len(v.get(1, b"")) for v in table.entries.values())))
        return table


class CollationImplicithanRoot:
    """The kind collation/implicithan (decision 168): ICU4C's other root, ucadata-implicithan.icu (Han in code point order,
    as ICU4X's default; 202,576 bytes against the default root's 601,744), key 0 in root only. ICU4C's data built with
    that root differs from its default data only in the root: its collation bundles are the same bytes on both roots
    (checked with genrb on all 176), so the tailorings of the kinds collation and collation/types serve both. An app that
    asks for it in icu-data.json ({"keys": {"collation-root": ["implicithan"]}}) gets the kind collation with this root
    in the place of the default one; it never ships as a kind of its own."""
    kind = "collation/implicithan"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        path = os.path.join(self.folder, "ucadata-implicithan.icu")
        if not os.path.exists(path):
            raise SystemExit("no %s: run Scripts/get-icu-collation.sh first" % path)
        data = open(path, "rb").read()
        # As ICU4C's packaging (icupkg): padded to a multiple of 16 bytes with 0xAA (as the default root of the pack).
        data += b"\xaa" * (-len(data) % 16)
        table = tables.Table(self.kind)
        table.entries = {"und": {0: data}}
        print("collation/implicithan: root %d bytes" % len(data))
        return table


class CollationTypes:
    """The kind collation/types: the other collation types of a locale ("de-u-co-phonebk", "zh-u-co-stroke"), apart from
    the kind collation so that an app that uses only the default orders does not get them. Key: the index of the type in
    TYPES. A value is the tailoring of ICU4C's collator of "<locale>@collation=<type>"; "=" when that is the locale's
    default collator (ICU4C gives the default for a type that the locale does not have); empty for the root order. An
    entry only where it differs from that of the parent by truncation. From Scripts/get-icu-collation.sh (types.tsv)."""
    kind = "collation/types"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        own = {}
        for line in open(os.path.join(self.folder, "types.tsv"), encoding="utf-8"):
            locale, name, result = line.rstrip("\n").split("\t")
            value = b"=" if result == "=" else open(os.path.join(self.folder, "types", result), "rb").read() if result else b""
            own.setdefault(locale, {})[TYPES.index(name)] = value
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(own, truncated_parents(own))
        print("collation/types: %d locales with an entry of their own, %d entries"
              % (len(table.entries), sum(len(values) for values in table.entries.values())))
        return table

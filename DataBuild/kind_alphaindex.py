"""The kind alphaindex: the buckets of ICU4C's AlphabeticIndex for each locale (decision 136), from
Scripts/get-icu-alphaindex.sh (work/icu-alphaindex/buckets.txt). Key 0.

A value: UTF-8 lines, the visible buckets "L<type>\\t<label>" (type 0 normal, 1 underflow, 2 inflow, 3 overflow), then all
buckets in order "B<display index>\\t<sort key>": the sort key of the lower boundary at primary strength, from ICU4C, in
hexadecimal (the boundaries hold U+FDD1 contractions, which the engine of the module Collation does not match when a
Hangul syllable follows; with ICU4C's keys of the boundaries and the module's keys of the names, the bucket is ICU4C's).
An entry for every identifier of the pack where it differs from its parent by truncation (as the kind collation,
whose fallback it follows); the module AlphabeticIndex looks up by truncation.

The kind alphaindex/english (decision 155): the same, with the labels of English added to each locale's (ICU4C's
addLabels(Locale::getEnglish())), from work/icu-alphaindex/buckets-english.txt: a kind of its own, so that only an app
that asks for English labels ships it.
"""
import os

import cldr
import tables
from kind_collation import truncated_parents

EXPORT = "work/icu-alphaindex/buckets.txt"


def text(hex_units):
    units = [int(u, 16) for u in hex_units.split(".")] if hex_units else []
    return b"".join(u.to_bytes(2, "little") for u in units).decode("utf-16-le")


class AlphaIndex:
    kind = "alphaindex"
    export = EXPORT

    def read(self, locale, root):
        pass

    def finish(self, locales):
        if not os.path.exists(self.export):
            raise SystemExit("no %s: run Scripts/get-icu-alphaindex.sh first" % self.export)
        lines = {}
        for line in open(self.export, encoding="utf-8"):
            fields = line.rstrip("\n").split("\t")
            locale, kind, value, number = fields[:4]
            lines.setdefault(locale, []).append("%s%s\t%s" % (kind, number, text(value) if kind == "L" else fields[4]))
        own = {locale: {0: "\n".join(items).encode("utf-8")} for locale, items in lines.items()}
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(own, truncated_parents(own))
        print("%s: %d locales with an entry, %d bytes" % (self.kind, len(table.entries), sum(len(v[0]) for v in table.entries.values())))
        return table


class AlphaIndexEnglish(AlphaIndex):
    kind = "alphaindex/english"
    export = "work/icu-alphaindex/buckets-english.txt"

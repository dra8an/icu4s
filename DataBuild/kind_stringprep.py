"""The kinds stringprep/<file>: the StringPrep profiles (RFC 3454) of ICU4C 80, from the text files that ICU4C builds
them from (data/sprep/*.txt, and data/unidata/NormalizationCorrections.txt as gensprep reads it), one kind for each file, so that an app gets only its profile; and stringprep/unicode32,
the code points assigned in Unicode 3.2 (ICU4C's uniset_getUnicode32Instance, [:age=3.2:]: the set of the filtered
NFKC of the profiles that normalize), from ICU4C's ages (work/icu-properties/properties.txt). Root only, key 0.
Decision 141.

A profile: u32 flags (1 normalize, 2 check bidi), then a CompactTrie (DataBuild/compact_trie.py): for each code point
with something, bits 0-1 the type (1 unassigned, 2 prohibited, 3 mapped), bit 2 also prohibited (a mapped code point
that the profile prohibits too: ICU4C's low bit), bits 3-7 the length of the mapping in UTF-16 units (0 with the type
mapped: deleted), bits 8-31 its offset in the trie's buffer.
unicode32: an inversion list (u32 count, the boundaries).
"""
import os
import re
import struct

import compact_trie
import tables

SOURCES = "experiments/02-icu4c-manifest/work/src/icu4c/source/data/sprep"
# gensprep: a profile that normalizes also maps the code points of the corrections after Unicode 3.2 to their old
# (Unicode 3.2) decompositions (normalizationCorrectionsLineFn).
CORRECTIONS = "experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/NormalizationCorrections.txt"
FILES = ["rfc3491", "rfc3530cs", "rfc3530csci", "rfc3530mixp", "rfc3722", "rfc3920node", "rfc3920res", "rfc4011", "rfc4013", "rfc4505",
         "rfc4518", "rfc4518ci"]


def profile_bytes(name):
    flags, entries = 0, {}
    for line in open(os.path.join(SOURCES, name + ".txt"), encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        if line.startswith("@"):
            flags |= {"@normalize": 1, "@check-bidi": 2}[line.split(";")[0]]
            continue
        fields = [f.strip() for f in line.split(";")]
        span, mapping, kind = fields[0], fields[1], fields[2]
        start, _, end = span.partition("..")
        for cp in range(int(start, 16), int(end or start, 16) + 1):
            entry = entries.setdefault(cp, {})
            if kind == "MAP":
                entry["map"] = [int(x, 16) for x in mapping.split()] if mapping else []
            elif kind == "PROHIBITED":
                entry["prohibited"] = True
            elif kind == "UNASSIGNED":
                entry["unassigned"] = True
            else:
                raise ValueError(line)
    if flags & 1:
        for line in open(CORRECTIONS, encoding="utf-8"):
            fields = [f.strip() for f in line.split("#", 1)[0].split(";")]
            if len(fields) < 4:
                continue
            if tuple(int(x) for x in fields[3].split(".")[:2]) > (3, 2):
                entries.setdefault(int(fields[0], 16), {})["map"] = [int(x, 16) for x in fields[1].split()]
    values, buffer, offsets = {}, [], {}
    for cp, entry in entries.items():
        if "map" in entry:
            units = compact_trie.utf16(entry["map"])
            key = tuple(units)
            if key not in offsets:
                offsets[key] = len(buffer)
                buffer += units
            values[cp] = 3 | (4 if entry.get("prohibited") else 0) | len(units) << 3 | offsets[key] << 8
        elif entry.get("prohibited"):
            values[cp] = 2
        elif entry.get("unassigned"):
            values[cp] = 1
    trie = min((compact_trie.pack_trie(values, buffer, False, top, data, nibbles=False)
                for top in (9, 10, 11, 12) for data in (3, 4, 5, 6) if data < top), key=len)
    return struct.pack("<I", flags) + trie


def unicode32_bytes(path="work/icu-properties/properties.txt"):
    bounds, inside = [], False
    for line in open(path, encoding="utf-8"):
        if line.startswith("age\t"):
            ranges = []
            for part in line.rstrip("\n").split("\t")[3].split(","):
                span, version = part.split(":")
                start, end = (int(x, 16) for x in span.split("-"))
                major, minor = (int(x) for x in version.split("."))
                if (major, minor) <= (3, 2):
                    ranges.append((start, end))
            for start, end in ranges:
                if bounds and bounds[-1] == start:
                    bounds[-1] = end + 1
                else:
                    bounds += [start, end + 1]
    return struct.pack("<I%dI" % len(bounds), len(bounds), *bounds)


class StringPrep:
    def __init__(self, name):
        self.name = name
        self.kind = "stringprep/" + name

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = {"und": {0: unicode32_bytes() if self.name == "unicode32" else profile_bytes(self.name)}}
        return table


def kinds():
    return [StringPrep(name) for name in FILES + ["unicode32"]]

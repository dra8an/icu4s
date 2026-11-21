"""The kind spoof: what ICU4C's spoof checker (UTS #39) reads (decision 135). Root only, key 0.

A value: the confusables, then a trie of Core's CompactTrie (DataBuild/compact_trie.py):
  confusables  from confusables.txt of ICU4C 80's sources (the file that ICU4C builds its confusables data from), as
               ICU4C keeps them: u32 count, u32 count of buffer units; the keys sorted (u32: code point << 8 | length),
               the offsets (u16) into the buffer, the buffer of UTF-16 units (an even number of units)
  properties   from ICU4C's API (Scripts/get-icu-spoof.sh: work/icu-spoof/properties.txt): bits 0-9 the flags of
               DataBuild/tools/spoof_export.c, bits 10-31 (offset << 5) | count of the code point's script
               extensions in the trie's buffer
"""
import os
import struct

import compact_trie
import tables

CONFUSABLES = "experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/confusables.txt"
PROPERTIES = "work/icu-spoof/properties.txt"


def best(values, buffer):
    return min((compact_trie.pack_trie(values, buffer, False, top, data, nibbles=False)
                for top in (9, 10, 11, 12) for data in (3, 4, 5, 6) if data < top), key=len)


def value_bytes():
    if not os.path.exists(PROPERTIES):
        raise SystemExit("no %s: run Scripts/get-icu-spoof.sh first" % PROPERTIES)
    entries, buffer, offsets = [], [], {}
    for line in open(CONFUSABLES, encoding="utf-8-sig"):
        data = line.split("#", 1)[0].strip()
        if not data:
            continue
        fields = [f.strip() for f in data.split(";")]
        if len(fields) < 3 or fields[2] != "MA":
            continue
        source = int(fields[0], 16)
        units = compact_trie.utf16([int(x, 16) for x in fields[1].split()])
        key = tuple(units)
        if key not in offsets:
            offsets[key] = len(buffer)
            buffer += units
        assert len(units) < 256 and offsets[key] < 65536
        entries.append((source, offsets[key], len(units)))
    entries.sort()
    if len(buffer) % 2:
        buffer.append(0)
    confusables = (struct.pack("<II", len(entries), len(buffer)) + b"".join(struct.pack("<I", cp << 8 | n) for cp, _, n in entries)
                   + b"".join(struct.pack("<H", o) for _, o, _ in entries) + struct.pack("<%dH" % len(buffer), *buffer))
    properties, lists, script_buffer = {}, {}, []
    for line in open(PROPERTIES, encoding="utf-8"):
        cp, flags, scripts = line.rstrip("\n").split("\t")
        key = tuple(int(s) for s in scripts.split(" "))
        if key not in lists:
            lists[key] = len(script_buffer)
            script_buffer += list(key)
        value = int(flags, 16) | (lists[key] << 5 | len(key)) << 10
        if value:
            properties[int(cp, 16)] = value
    return confusables + best(properties, script_buffer)


class Spoof:
    kind = "spoof"

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        value = value_bytes()
        table.entries = {"und": {0: value}}
        print("spoof: %d bytes" % len(value))
        return table

"""The kind idna: the data of UTS #46 as ICU4C has it (decision 134), from Scripts/get-icu-idna.sh (work/icu-idna/idna.txt,
ICU4C's own API). Root only, key 0.

A value: u32 the length of the first trie, the mapping trie, then the properties trie (both Core's CompactTrie,
DataBuild/compact_trie.py).
  mapping     the decomposition of ICU4C's "uts46" Normalizer2: (offset << 8) | (length << 1) | 1 into the trie's buffer
              of UTF-16 units; 0 when the code point has none (length 0: the code point is removed). Disallowed code
              points map to U+FFFD.
  properties  bits 0-4 the bidi class, 5-7 the joining type, 8 a mark, 9 a virama, 10-11 the script group (1 Greek,
              2 Hebrew, 3 Hiragana, Katakana, Han).
"""
import os
import struct

import compact_trie
import tables

EXPORT = "work/icu-idna/idna.txt"


def value_bytes(path=EXPORT):
    if not os.path.exists(path):
        raise SystemExit("no %s: run Scripts/get-icu-idna.sh first" % path)
    mappings, properties, buffer, offsets = {}, {}, [], {}
    for line in open(path, encoding="utf-8"):
        cp, mapping, props = line.rstrip("\n").split("\t")
        cp, props = int(cp, 16), int(props, 16)
        if props:
            properties[cp] = props
        if mapping != "-":
            units = compact_trie.utf16([int(x, 16) for x in mapping.split(" ")] if mapping else [])
            key = tuple(units)
            if key not in offsets:
                offsets[key] = len(buffer)
                buffer += units
            assert len(units) < 128
            mappings[cp] = offsets[key] << 8 | len(units) << 1 | 1
    # The buffer holds UTF-16 units already; pack_trie converts code points, and units below 0x10000 stay as they are.
    mapping_trie = min((compact_trie.pack_trie(mappings, buffer, False, top, data, nibbles=False)
                        for top in (9, 10, 11, 12) for data in (3, 4, 5, 6) if data < top), key=len)
    property_trie = min((compact_trie.pack_trie(properties, [], False, top, data, nibbles=False)
                         for top in (9, 10, 11, 12) for data in (3, 4, 5, 6) if data < top), key=len)
    return struct.pack("<I", len(mapping_trie)) + mapping_trie + property_trie


class IDNA:
    kind = "idna"

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        value = value_bytes()
        table.entries = {"und": {0: value}}
        print("idna: %d bytes" % len(value))
        return table

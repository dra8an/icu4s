"""The kind bidi: what the bidirectional algorithm (UAX #9) needs of each code point, from ppucd.txt of ICU4C 80 (Unicode
18.0), in a trie of the module Core (CompactTrie, DataBuild/compact_trie.py). Root only, key 0. Decision 131.

A value (32 bits): bits 0-4 the bidi class, in the order of ICU4C's UCharDirection (L 0, R 1, EN 2, ES 3, ET 4, AN 5, CS 6,
B 7, S 8, WS 9, ON 10, LRE 11, LRO 12, AL 13, RLE 14, RLO 15, PDF 16, NSM 17, BN 18, FSI 19, LRI 20, RLI 21, PDI 22);
bits 5-6 the paired bracket type (1 open, 2 close); bit 7 Bidi_Mirrored; bits 8-31 the signed distance to the
Bidi_Mirroring_Glyph (0: none). The paired bracket of a bracket is its mirroring glyph (checked here).
"""
import os

import compact_trie
import ppucd
import tables

CLASSES = ["L", "R", "EN", "ES", "ET", "AN", "CS", "B", "S", "WS", "ON", "LRE", "LRO", "AL", "RLE", "RLO", "PDF", "NSM", "BN",
           "FSI", "LRI", "RLI", "PDI"]


def bidi_value(values, cp):
    value = CLASSES.index(values.get("bc", "L"))
    bpt = values.get("bpt", "n")
    value |= {"n": 0, "o": 1, "c": 2}[bpt] << 5
    if values.get("Bidi_M") is True:
        value |= 1 << 7
    bmg = values.get("bmg")
    if bmg and bmg != "<code point>":
        delta = int(bmg, 16) - cp
        assert -(1 << 23) <= delta < (1 << 23)
        value |= (delta & 0xFFFFFF) << 8
    if bpt != "n":
        assert values.get("bpb") == bmg, (hex(cp), values.get("bpb"), bmg)
    return value


class Bidi:
    kind = "bidi"

    def __init__(self, unidata):
        self.path = os.path.join(unidata, "ppucd.txt")

    def read(self, locale, root):
        pass

    def finish(self, locales):
        values = {}
        for start, end, fields in ppucd.segments(self.path):
            for cp in range(start, end + 1):
                value = bidi_value(fields, cp)
                if value:
                    values[cp] = value
        # Shifts 10 and 3, entries of 16 bits: the fewest bytes (19.5 KB, against 20.9 KB with the default shifts).
        blob = compact_trie.pack_trie(values, [], False, 10, 3, nibbles=False)
        for cp in (0x28, 0x5D0, 0x627, 0x2329, 0x10FFFF, 0xE0001):
            assert compact_trie.trie_value(blob, cp) == values.get(cp, 0)
        table = tables.Table(self.kind)
        table.entries = {"und": {0: blob}}
        print("bidi: %d bytes, %d code points with a value" % (len(blob), len(values)))
        return table

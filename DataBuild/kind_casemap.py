"""The kinds casemap and casemap/title: the case properties of ICU4C 80 (Unicode 18.0), and the general categories that
title casing needs. Decision 127.

casemap, key 0, only in root: ICU4C's own case data as its library has it compiled in (common/ucase_props_data.h:
ucase_props_trieIndex, _exceptions, _unfold), so that the mappings are ICU4C's: u32 offset and length of the trie, u32
offset and count of the exceptions, u32 offset and count of the unfold table; then the trie in the serialized form of
ICU4C's UTrie2 (16-bit values: a 16-byte header "Tri2", then the index and the data in one array of u16), the exceptions
(u16), the unfold table (u16), each at an offset that is a multiple of 4. A value of the trie is ICU4C's 16-bit case
properties word (ucase.h).
casemap/title, key 0, only in root: a trie of DataBuild/compact_trie.py whose value for a code point is 1 for a letter
(not a modifier letter), a number or a symbol, 2 for a modifier letter, 4 for a mark (the private use code points, which
title casing takes as letters, are 3 fixed ranges, in the code, not in the data): what
ICU4C's title casing reads of the general category (ustrcase_isLNS, maybeTitleDutchIJ). From ppucd.txt of ICU4C.
"""
import os
import re
import struct

import compact_trie
import ppucd
import tables


def c_array(text, name):
    body = re.search(r"%s\[[^\]]*\]\s*=\s*\{(.*?)\};" % re.escape(name), text, re.S).group(1)
    return [int(value, 0) for value in re.findall(r"0x[0-9a-fA-F]+|\d+", body)]


def case_data(source):
    """The value of casemap, from ICU4C's common/ucase_props_data.h."""
    text = open(os.path.join(source, "common", "ucase_props_data.h"), encoding="utf-8").read()
    trie_index = c_array(text, "ucase_props_trieIndex")
    exceptions = c_array(text, "ucase_props_exceptions")
    unfold = c_array(text, "ucase_props_unfold")
    # The trie of the singleton: index, data16, data32, indexLength, dataLength, index2NullOffset, dataNullOffset,
    # initialValue, errorValue, highStart, highValueIndex.
    trie = re.search(r"ucase_props_trieIndex,\s*ucase_props_trieIndex\+(\d+),\s*nullptr,\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+)", text)
    index_length, data_length, index2_null, data_null, _, _, high_start, high_value_index = [int(v, 0) for v in trie.groups()[1:]]
    assert int(trie.group(1)) == index_length and len(trie_index) == index_length + data_length
    assert high_value_index == data_length - 4 + index_length
    serialized = struct.pack("<IHHHHHH", 0x54726932, 0, index_length, data_length >> 2, index2_null, data_null, high_start >> 11)
    serialized += struct.pack("<%dH" % len(trie_index), *trie_index)
    out = bytearray(struct.pack("<6I", 0, 0, 0, 0, 0, 0))
    for slot, part in enumerate([serialized, struct.pack("<%dH" % len(exceptions), *exceptions), struct.pack("<%dH" % len(unfold), *unfold)]):
        while len(out) % 4:
            out.append(0)
        count = len(part) if slot == 0 else len(part) // 2
        struct.pack_into("<2I", out, 8 * slot, len(out), count)
        out.extend(part)
    return bytes(out)


def title_data(unidata):
    """The value of casemap/title, from ppucd.txt."""
    values = {}
    for start, end, gc in ppucd.ranges(os.path.join(unidata, "ppucd.txt"), "gc"):
        if gc == "Lm":
            value = 2
        elif gc[0] in "LNS":
            value = 1
        elif gc[0] == "M":
            value = 4
        else:
            continue
        for cp in range(start, end + 1):
            values[cp] = value
    return compact_trie.pack_trie(values, [], small=True)


class CaseMap:
    kind = "casemap"

    def __init__(self, source, unidata):
        self.source, self.unidata = source, unidata

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries["und"] = {0: case_data(self.source)}
        print("casemap: %d bytes" % len(table.entries["und"][0]))
        return table


class CaseMapTitle:
    kind = "casemap/title"

    def __init__(self, unidata):
        self.unidata = unidata

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries["und"] = {0: title_data(self.unidata)}
        print("casemap/title: %d bytes" % len(table.entries["und"][0]))
        return table

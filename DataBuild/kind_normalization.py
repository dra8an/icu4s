"""The kinds normalization and normalization/compat: the data of the 4 normalization forms (NFC, NFD, NFKC, NFKD),
from ICU4C's own sources (data/unidata/norm2/nfc.txt and nfkc.txt of ICU4C 80: Unicode 18.0). They do not depend on a
locale: only root has entries, as for the converters. The values have a length of 32 bits (tables.LARGE_VALUE_KINDS).
2 kinds, so that an app with only NFC and NFD (and collation, which needs only NFD) does not carry the compatibility data.

normalization, key 0: the canonical data, a trie (below) whose value for a code point is: ccc (bits 0..7), the ccc of
    the first code point of its full canonical decomposition (8..15), the length of that decomposition in UTF-16 units
    (16..18; 7: a Hangul syllable, decomposed by arithmetic), its offset in the buffer (19..31). 0: ccc 0, no
    decomposition. As nfd.bin version 2 of the user's collation branch of swift-foundation (NormalizationData.swift),
    whose lookups the module keeps, in a smaller layout.
normalization, key 2: the compositions: u32 count of the BMP ones, u32 count of the others, then (u16 first, u16 second,
    u16 composite) for each BMP one, then (u32, u32, u32) for each other one; each list sorted by first and second. They
    are the canonical decompositions of 2 code points that compose again ("=" in nfc.txt). Hangul composes by arithmetic.
normalization/compat, key 0: the compatibility data, a trie whose value is the offset (bits 5..31) and the length in
    UTF-16 units (0..4) of the full compatibility decomposition (NFKD), for the code points where it differs from the
    canonical one.

A trie: u32 limit (from there on, every value is 0), u32 top shift (9), u32 data shift (4), u32 count of values, u32
count of top entries, u32 count of middle entries, u32 count of data entries, u32 count of buffer units; then u32
values[] (the distinct values; values[0] is 0), u16 top[] (a middle block for each 2^9 code points), u16 middle[] (a data
block for each 2^4 code points: blocks of 2^5 entries), u16 data[] (the number of a value for each code point: blocks of
2^4 entries), u16 buffer[] (the decompositions, in UTF-16). The blocks of each level are kept once.
"""
import os
import struct

import tables

HANGUL_FIRST, HANGUL_LAST = 0xAC00, 0xD7A3


def _code_points(text):
    if ".." in text:
        start, end = text.split("..")
        return range(int(start, 16), int(end, 16) + 1)
    return [int(text, 16)]


def read_norm2(folder):
    """The combining classes and the mappings of nfc.txt and nfkc.txt: (ccc, canonical, compatibility, composing)."""
    ccc, canonical, compat, composing = {}, {}, {}, set()

    def read(name, mappings):
        for line in open(os.path.join(folder, name), encoding="utf-8"):
            line = line.split("#", 1)[0].strip()
            if not line or line.startswith("*"):
                continue
            if ":" in line and "=" not in line and ">" not in line:
                points, value = line.split(":")
                for cp in _code_points(points):
                    ccc[cp] = int(value)
                continue
            separator = "=" if "=" in line else ">"
            left, right = line.split(separator)
            target = [int(part, 16) for part in right.split()]
            for cp in _code_points(left):
                mappings[cp] = target
                if separator == "=" and mappings is canonical:
                    composing.add(cp)

    read("nfc.txt", canonical)
    read("nfkc.txt", compat)
    return ccc, canonical, compat, composing


def full_decomposition(cp, mappings, fallback=None):
    """The full decomposition of a code point: its mapping, each part decomposed again. Hangul syllables by arithmetic."""
    if HANGUL_FIRST <= cp <= HANGUL_LAST:
        index = cp - HANGUL_FIRST
        result = [0x1100 + index // 588, 0x1161 + (index % 588) // 28]
        return result + ([0x11A7 + index % 28] if index % 28 else [])
    mapping = mappings.get(cp)
    if mapping is None and fallback is not None:
        mapping = fallback.get(cp)
    if mapping is None:
        return [cp]
    result = []
    for part in mapping:
        result.extend(full_decomposition(part, mappings, fallback))
    return result


TOP_SHIFT, DATA_SHIFT = 9, 4


def pack_trie(values, buffer):
    """The bytes of a trie of the values (a dictionary code point -> value) and of the buffer (code points)."""
    last = max((cp for cp, value in values.items() if value), default=0)
    limit = ((last >> TOP_SHIFT) + 1) << TOP_SHIFT
    distinct = [0] + sorted(set(values.values()) - {0})
    number = {value: index for index, value in enumerate(distinct)}
    data_blocks, middle_blocks, top, middle, data = {}, {}, [], [], []
    for top_start in range(0, limit, 1 << TOP_SHIFT):
        block = []
        for start in range(top_start, top_start + (1 << TOP_SHIFT), 1 << DATA_SHIFT):
            entries = tuple(number[values.get(cp, 0)] for cp in range(start, start + (1 << DATA_SHIFT)))
            if entries not in data_blocks:
                data_blocks[entries] = len(data_blocks)
                data.extend(entries)
            block.append(data_blocks[entries])
        block = tuple(block)
        if block not in middle_blocks:
            middle_blocks[block] = len(middle_blocks)
            middle.extend(block)
        top.append(middle_blocks[block])
    units = utf16(buffer)
    assert max(top + middle + data) < 65536 and len(distinct) < 65536
    return (struct.pack("<8I", limit, TOP_SHIFT, DATA_SHIFT, len(distinct), len(top), len(middle), len(data), len(units))
            + struct.pack("<%dI" % len(distinct), *distinct) + struct.pack("<%dH" % len(top), *top)
            + struct.pack("<%dH" % len(middle), *middle) + struct.pack("<%dH" % len(data), *data)
            + struct.pack("<%dH" % len(units), *units))


def trie_value(blob, cp):
    """The value of a code point in the bytes of a trie (the lookup of the module Normalization, for a check)."""
    limit, top_shift, data_shift, nv, nt, nm, nd, nb = struct.unpack_from("<8I", blob)
    if cp >= limit:
        return 0
    at = 32
    values_at, top_at = at, at + 4 * nv
    middle_at = top_at + 2 * nt
    data_at = middle_at + 2 * nm
    top = struct.unpack_from("<H", blob, top_at + 2 * (cp >> top_shift))[0]
    middle = struct.unpack_from("<H", blob, middle_at + 2 * ((top << (top_shift - data_shift)) + ((cp >> data_shift) & ((1 << (top_shift - data_shift)) - 1))))[0]
    data = struct.unpack_from("<H", blob, data_at + 2 * ((middle << data_shift) + (cp & ((1 << data_shift) - 1))))[0]
    return struct.unpack_from("<I", blob, values_at + 4 * data)[0]


def utf16(code_points):
    units = []
    for cp in code_points:
        if cp > 0xFFFF:
            cp -= 0x10000
            units.extend([0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF)])
        else:
            units.append(cp)
    return units


def build(folder):
    """The 3 values of the kinds, and the parts for a check: (canonical bytes, compat bytes, compositions bytes, parts,
    canonical values, compat values)."""
    ccc, canonical, compat, composing = read_norm2(folder)

    def add(decomposition, buffer, at):
        key = tuple(decomposition)
        if key not in at:
            at[key] = len(utf16(buffer))
            buffer.extend(decomposition)
        return at[key], len(utf16(decomposition))

    # Canonical: ccc, lead ccc, the full decomposition.
    buffer, at, values = [], {}, {}
    for cp in sorted(set(ccc) | set(canonical) | set(range(HANGUL_FIRST, HANGUL_LAST + 1))):
        own = ccc.get(cp, 0)
        if HANGUL_FIRST <= cp <= HANGUL_LAST:
            values[cp] = 7 << 16
        elif cp not in canonical:
            # The lead ccc of a code point with no decomposition is its own ccc (as in nfd.bin of the collation branch).
            values[cp] = own | own << 8
        else:
            decomposition = full_decomposition(cp, canonical)
            offset, length = add(decomposition, buffer, at)
            assert 1 <= length <= 6 and offset < 1 << 13, (hex(cp), decomposition)
            values[cp] = own | ccc.get(decomposition[0], 0) << 8 | length << 16 | offset << 19
    canonical_bytes = pack_trie(values, buffer)
    # Compatibility: the full NFKD where it differs from the full NFD.
    compat_buffer, compat_at, compat_values = [], {}, {}
    # Every code point with a mapping: one with only a canonical one can have a part with a compatibility one (U+1FEE).
    for cp in sorted(set(compat) | set(canonical)):
        nfkd = full_decomposition(cp, compat, canonical)
        if nfkd != full_decomposition(cp, canonical):
            offset, length = add(nfkd, compat_buffer, compat_at)
            assert length < 32, (hex(cp), nfkd)
            compat_values[cp] = offset << 5 | length
    compat_bytes = pack_trie(compat_values, compat_buffer)
    # Compositions.
    pairs = sorted((canonical[cp][0], canonical[cp][1], cp) for cp in composing if len(canonical[cp]) == 2)
    bmp = [pair for pair in pairs if max(pair) <= 0xFFFF]
    other = [pair for pair in pairs if max(pair) > 0xFFFF]
    compositions = (struct.pack("<2I", len(bmp), len(other)) + b"".join(struct.pack("<3H", *pair) for pair in bmp)
                    + b"".join(struct.pack("<3I", *pair) for pair in other))
    return canonical_bytes, compat_bytes, compositions, (ccc, canonical, compat, pairs), values, compat_values


class Normalization:
    kind = "normalization"

    def __init__(self, folder):
        self.folder = folder
        self.compat = None

    def read(self, locale, root):
        pass

    def finish(self, locales):
        canonical, compat, compositions = build(self.folder)[:3]
        self.compat = compat
        table = tables.Table(self.kind)
        table.entries["und"] = {0: canonical, 2: compositions}
        print("normalization: canonical %d bytes, compositions %d bytes; normalization/compat: %d bytes" % (len(canonical), len(compositions), len(compat)))
        return table


class NormalizationCompat:
    """The kind normalization/compat: made by Normalization (finish it after that one)."""
    kind = "normalization/compat"

    def __init__(self, normalization):
        self.normalization = normalization

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries["und"] = {0: self.normalization.compat}
        return table

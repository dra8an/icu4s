"""The kinds normalization and normalization/compat: the data of the 4 normalization forms (NFC, NFD, NFKC, NFKD),
from ICU4C's own sources (data/unidata/norm2/nfc.txt and nfkc.txt of ICU4C 80: Unicode 18.0). They do not depend on a
locale: only root has entries, as for the converters. The values have a length of 32 bits (tables.LARGE_VALUE_KINDS).
2 kinds, so that an app with only NFC and NFD (and collation, which needs only NFD) does not carry the compatibility data.

normalization, key 0: the canonical data, a trie (below) whose value for a code point is: ccc (bits 0..7), the ccc of
    the first code point of its full canonical decomposition (8..15), the length of that decomposition in UTF-16 units
    (16..18; 7: a Hangul syllable, decomposed by arithmetic), its offset in the buffer (19..30), and NFC_QC=Maybe (bit
    31; overnight T2, decision 193: the quick check and the composer read it with the lookup they make anyway, as
    ICU4C's norm16 says it, where they searched a list). 0: ccc 0, no decomposition, not Maybe. As nfd.bin version 2 of the user's collation branch of swift-foundation (NormalizationData.swift),
    whose lookups the module keeps, in a smaller layout.
normalization, key 2: the compositions: u32 count of the BMP ones, u32 count of the others, then (u16 first, u16 second,
    u16 composite) for each BMP one, then (u32, u32, u32) for each other one; each list sorted by first and second. They
    are the canonical decompositions of 2 code points that compose again ("=" in nfc.txt). Hangul composes by arithmetic.
normalization, key 3: NFC_QC=No, for the quick check (decision 170): u32 count of the ranges, then the ranges (u32
    first, u32 last; sorted). No: a code point with a canonical decomposition that does not compose back to itself
    (singletons, decompositions that start with a mark, composition exclusions; ">" in nfc.txt); only a code point that
    decomposes is looked up here. NFC_QC=Maybe is bit 31 of key 0: a code point that composes with the one before it (the
    second of a composition, the Hangul vowels and trailing consonants), and a composite whose decomposition starts with
    one (U+113C5). NFKC_QC is the same but No also for a compatibility decomposition (key 0 of normalization/compat).
normalization/compat, key 0: the compatibility data, a trie whose value is the offset (bits 5..31) and the length in
    UTF-16 units (0..4) of the full compatibility decomposition (NFKD), for the code points where it differs from the
    canonical one.

A trie: the layout of DataBuild/compact_trie.py.
"""
import os
import struct

import tables
from compact_trie import pack_trie, trie_value, utf16  # noqa: F401  (trie_value: for checks)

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
            assert 1 <= length <= 6 and offset < 1 << 12, (hex(cp), decomposition)
            values[cp] = own | ccc.get(decomposition[0], 0) << 8 | length << 16 | offset << 19
    # NFC_QC=Maybe (bit 31): composes with the one before (the second of a composition, the Hangul vowels and trailing
    # consonants), and a composite whose decomposition starts with one.
    pairs = sorted((canonical[cp][0], canonical[cp][1], cp) for cp in composing if len(canonical[cp]) == 2)
    seconds = {pair[1] for pair in pairs} | set(range(0x1161, 0x1176)) | set(range(0x11A8, 0x11C3))
    maybe = sorted(seconds | {cp for cp in composing if full_decomposition(cp, canonical)[0] in seconds})
    assert all(cp >= 0x300 for cp in maybe)
    for cp in maybe:
        values[cp] = values.get(cp, 0) | 1 << 31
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
    bmp = [pair for pair in pairs if max(pair) <= 0xFFFF]
    other = [pair for pair in pairs if max(pair) > 0xFFFF]
    compositions = (struct.pack("<2I", len(bmp), len(other)) + b"".join(struct.pack("<3H", *pair) for pair in bmp)
                    + b"".join(struct.pack("<3I", *pair) for pair in other))
    # NFC_QC=No (does not compose back): ranges.
    no = sorted(cp for cp in canonical if cp not in composing and not HANGUL_FIRST <= cp <= HANGUL_LAST)
    ranges = []
    for cp in no:
        if ranges and ranges[-1][1] == cp - 1:
            ranges[-1][1] = cp
        else:
            ranges.append([cp, cp])
    compositions_backward = struct.pack("<I", len(ranges)) + b"".join(struct.pack("<2I", *r) for r in ranges)
    return canonical_bytes, compat_bytes, compositions, (ccc, canonical, compat, pairs), values, compat_values, compositions_backward


class Normalization:
    kind = "normalization"

    def __init__(self, folder):
        self.folder = folder
        self.compat = None

    def read(self, locale, root):
        pass

    def finish(self, locales):
        built = build(self.folder)
        canonical, compat, compositions, backward = built[0], built[1], built[2], built[6]
        self.compat = compat
        table = tables.Table(self.kind)
        table.entries["und"] = {0: canonical, 2: compositions, 3: backward}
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

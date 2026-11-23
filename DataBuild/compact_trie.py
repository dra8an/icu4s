"""A trie of 3 levels for values of code points (the kinds normalization, normalization/compat, casemap/title), read by
CompactTrie of the module Core.

A trie: u32 limit (from there on, every value is 0), u32 top shift (9), u32 data shift (4), u32 count of values, u32
count of top entries, u32 count of middle entries, u32 count of data entries, u32 count of buffer units; then u32
values[] (the distinct values; values[0] is 0), u16 top[] (a middle block for each 2^9 code points), u16 middle[] (a data
block for each 2^4 code points: blocks of 2^5 entries), u16 data[] (the number of a value for each code point: blocks of
2^4 entries), u16 buffer[] (the decompositions, in UTF-16). The blocks of each level are kept once.
The data shift field has bit 8 set when the data entries have 4 bits, 2 in a byte, the lower 4 bits first (a trie of at most
16 distinct values, made with small=True, whose shifts are the ones that give the fewest bytes); its count is then the
number of entries. It has bit 9 set when the data entries have 8 bits, one byte each (a trie of at most 256 distinct
values, made with bytes_=True; decision 145). In both, the data is padded to an even number of bytes.
"""
import struct

TOP_SHIFT, DATA_SHIFT = 9, 4


def pack_trie(values, buffer, small=False, top_shift=TOP_SHIFT, data_shift=DATA_SHIFT, nibbles=None, bytes_=False):
    """The bytes of a trie of the values (a dictionary code point -> value) and of the buffer (code points). small: at
    most 16 distinct values, in 4 bits each, with the shifts that give the fewest bytes. nibbles False: entries of 16
    bits with other shifts than the default (the kind bidi); None: 4 bits exactly when the shifts are not the default.
    bytes_: entries of 8 bits (at most 256 distinct values; decision 145)."""
    if small:
        return min((pack_trie(values, buffer, False, top, data) for top in (9, 10, 11, 12) for data in (4, 5, 6) if data < top), key=len)
    if nibbles is None:
        nibbles = (top_shift, data_shift) != (TOP_SHIFT, DATA_SHIFT) and not bytes_
    last = max((cp for cp, value in values.items() if value), default=0)
    limit = ((last >> top_shift) + 1) << top_shift
    distinct = [0] + sorted(set(values.values()) - {0})
    assert not nibbles or len(distinct) <= 16
    assert not bytes_ or (len(distinct) <= 256 and not nibbles)
    number = {value: index for index, value in enumerate(distinct)}
    data_blocks, middle_blocks, top, middle, data = {}, {}, [], [], []
    for top_start in range(0, limit, 1 << top_shift):
        block = []
        for start in range(top_start, top_start + (1 << top_shift), 1 << data_shift):
            entries = tuple(number[values.get(cp, 0)] for cp in range(start, start + (1 << data_shift)))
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
    assert max(top + middle) < 65536 and len(distinct) < 65536
    if nibbles:
        packed = bytes(data[i] | (data[i + 1] << 4 if i + 1 < len(data) else 0) for i in range(0, len(data), 2))
        data_bytes = packed + (b"\0" if len(packed) % 2 else b"")
    elif bytes_:
        data_bytes = bytes(data) + (b"\0" if len(data) % 2 else b"")
    else:
        data_bytes = struct.pack("<%dH" % len(data), *data)
    return (struct.pack("<8I", limit, top_shift, data_shift | (0x100 if nibbles else 0) | (0x200 if bytes_ else 0), len(distinct), len(top), len(middle), len(data), len(units))
            + struct.pack("<%dI" % len(distinct), *distinct) + struct.pack("<%dH" % len(top), *top)
            + struct.pack("<%dH" % len(middle), *middle) + data_bytes + struct.pack("<%dH" % len(units), *units))


def trie_value(blob, cp):
    """The value of a code point in the bytes of a trie (the lookup of the module Normalization, for a check)."""
    limit, top_shift, data_shift, nv, nt, nm, nd, nb = struct.unpack_from("<8I", blob)
    nibbles, eight, data_shift = data_shift & 0x100, data_shift & 0x200, data_shift & 0xFF
    if cp >= limit:
        return 0
    at = 32
    values_at, top_at = at, at + 4 * nv
    middle_at = top_at + 2 * nt
    data_at = middle_at + 2 * nm
    top = struct.unpack_from("<H", blob, top_at + 2 * (cp >> top_shift))[0]
    middle = struct.unpack_from("<H", blob, middle_at + 2 * ((top << (top_shift - data_shift)) + ((cp >> data_shift) & ((1 << (top_shift - data_shift)) - 1))))[0]
    entry = (middle << data_shift) + (cp & ((1 << data_shift) - 1))
    if nibbles:
        data = (blob[data_at + entry // 2] >> (4 * (entry & 1))) & 15
    elif eight:
        data = blob[data_at + entry]
    else:
        data = struct.unpack_from("<H", blob, data_at + 2 * entry)[0]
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

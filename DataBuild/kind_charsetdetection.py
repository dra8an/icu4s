"""The kind charsetdetection: the tables of ICU4C 80's charset detector (decision 137), read from its sources
(i18n/csrsbcs.cpp: the byte maps, the n-grams of each language, the unshaping map of IBM420; i18n/csrmbcs.cpp: the
common characters of the multi-byte charsets). ICU4C has them in its code, not in its data; here they are data, so that
the code of the module CharsetDetection stays small. Root only, key 0.

A value: u32 count of tables; for each: u8 length of the name, the name (ASCII), u8 element size (1, 2 or 4), u32
count of elements; then the elements of all tables (little endian), each table at an offset that is a multiple of 4.
An n-gram list with a language is the table "ngrams_<charset>:<language>" (as ICU4C's NGramsPlusLang).
"""
import os
import re
import struct

import tables

SOURCES = "experiments/02-icu4c-manifest/work/src/icu4c/source/i18n"


def parse_tables():
    """[(name, size, values)] of the arrays of the 2 source files, in their order."""
    result = []
    for file in ("csrsbcs.cpp", "csrmbcs.cpp"):
        text = open(os.path.join(SOURCES, file), encoding="utf-8").read()
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
        text = re.sub(r"//[^\n]*", "", text)
        for m in re.finditer(r"static const (uint8_t|uint16_t|int32_t|NGramsPlusLang) (\w+)\s*\[\]\s*=\s*\{(.*?)\};", text, re.S):
            kind, name, body = m.groups()
            if kind == "NGramsPlusLang":
                for item in re.finditer(r"\{\s*\{(.*?)\}\s*,\s*\"(\w+)\"\s*\}", body, re.S):
                    values = [int(v, 16) for v in re.findall(r"0x[0-9A-Fa-f]+", item.group(1))]
                    assert len(values) == 64, (name, item.group(2))
                    result.append(("%s:%s" % (name, item.group(2)), 4, values))
            else:
                values = [int(v, 16) for v in re.findall(r"0x[0-9A-Fa-f]+", body)]
                size = {"uint8_t": 1, "uint16_t": 2, "int32_t": 4}[kind]
                if name.startswith("ngrams_"):
                    assert len(values) == 64, name
                elif name.startswith(("charMap_", "unshapeMap_")):
                    assert len(values) == 256, name
                result.append((name, size, values))
    return result


def value_bytes():
    items = parse_tables()
    head = struct.pack("<I", len(items))
    for name, size, values in items:
        head += bytes([len(name)]) + name.encode("ascii") + bytes([size]) + struct.pack("<I", len(values))
    out = bytearray(head)
    for name, size, values in items:
        while len(out) % 4:
            out.append(0)
        out += struct.pack("<%d%s" % (len(values), {1: "B", 2: "H", 4: "I"}[size]), *values)
    return bytes(out), items


class CharsetDetection:
    kind = "charsetdetection"

    def read(self, locale, root):
        pass

    def finish(self, locales):
        value, items = value_bytes()
        table = tables.Table(self.kind)
        table.entries = {"und": {0: value}}
        print("charsetdetection: %d tables, %d bytes" % (len(items), len(value)))
        return table

"""The kinds segmentation/grapheme, segmentation/word, segmentation/sentence (and segmentation/line, step N5): the break
rules of ICU4C 80 as its rule compiler made them (the .brk files of the data build of ICU4C: build-full/data/out/build/
icudt80l/brkitr), and which rules each locale takes (data/brkitr/*.txt of ICU4C's sources: "boundaries").

A key is 16 bits: 0, the rules of the locale for this kind; in segmentation/line/styles, the style of LINE_STYLES (1
line_loose, 2 line_normal, 3 line_strict, 4 line_phrase, 5 line_loose_phrase, 6 line_normal_phrase, 7 line_strict_phrase). The rules are an entry of the locale that
takes them, and of no other locale (root has the rules of most locales; en-US-POSIX has its own word rules, el its own
sentence rules), so that the data tool's cut by locale gives an app only the rules of its locales. The values have a
length of 32 bits (tables.LARGE_VALUE_KINDS).

A value is the part of a .brk file that forward segmentation needs (RBBIDataHeader of ICU4C's rbbidata.h, without the
reverse table and the source of the rules): u32 the number of character categories, then for each of the forward table,
the trie, the status table: u32 offset (from the start of the value), u32 length; then the 3 parts, each at an offset
that is a multiple of 4. The forward table is ICU4C's RBBIStateTable, the trie its UCPTrie, the status table int32 values.
Decision 126.
"""
import os
import re
import struct

import cldr
import tables

KINDS = {"grapheme": "segmentation/grapheme", "word": "segmentation/word", "sentence": "segmentation/sentence", "line": "segmentation/line"}
# The styles of line breaking (ICU4C's "lb" and "lw" keywords), keys 1 to 7 of segmentation/line/styles; key 0 of
# segmentation/line is the default style ("line"). Apart, so that an app that uses only the default style does not get
# the others (about 32 KB each).
LINE_STYLES = ["line", "line_loose", "line_normal", "line_strict", "line_phrase", "line_loose_phrase", "line_normal_phrase", "line_strict_phrase"]


def boundaries(path):
    """The boundaries table of a brkitr resource file: {type: file name}."""
    text = open(path, encoding="utf-8").read()
    block = re.search(r"boundaries\s*\{(.*?)\n\s*\}", text, re.S)
    if not block:
        return {}
    return dict(re.findall(r"(\w+):process\(dependency\)\{\"([\w.]+)\"\}", block.group(1)))


def compact(path):
    """The part of a .brk file that forward segmentation needs (see above)."""
    data = open(path, "rb").read()
    header_size = struct.unpack_from("<H", data, 0)[0]
    assert data[2:4] == b"\xda\x27", path
    rbbi = data[header_size:]
    (magic,) = struct.unpack_from("<I", rbbi, 0)
    assert magic == 0xB1A0, path
    (length, categories, forward, forward_length, _, _, trie, trie_length, _, _, status, status_length) = struct.unpack_from("<12I", rbbi, 8)
    assert length <= len(rbbi)
    parts = [rbbi[forward:forward + forward_length], rbbi[trie:trie + trie_length], rbbi[status:status + status_length]]
    out = bytearray(struct.pack("<7I", categories, 0, 0, 0, 0, 0, 0))
    for index, part in enumerate(parts):
        while len(out) % 4:
            out.append(0)
        struct.pack_into("<2I", out, 4 + 8 * index, len(out), len(part))
        out.extend(part)
    return bytes(out)


class Segmentation:
    """The 3 kinds of segmentation, made at once: finish() gives segmentation/grapheme; the others are in self.others."""
    kind = "segmentation/grapheme"

    def __init__(self, sources, compiled):
        self.sources = sources
        self.compiled = compiled
        self.others = {}

    def read(self, locale, root):
        pass

    def finish(self, locales):
        result = {}
        per_locale = {}
        for name in sorted(os.listdir(self.sources)):
            if name.endswith(".txt"):
                found = boundaries(os.path.join(self.sources, name))
                if found:
                    per_locale[cldr.locale_of_file(name[:-4])] = found
        sizes = {}
        for kind_type, kind in KINDS.items():
            own = {}
            for locale, found in per_locale.items():
                if kind_type in found:
                    if locale not in locales.parents:
                        print("segmentation: %s is not a locale of the data, its rules are left out" % locale)
                        continue
                    own[locale] = {0: compact(os.path.join(self.compiled, found[kind_type]))}
            table = tables.Table(kind)
            table.entries = cldr.without_inherited(own, locales.parents)
            result[kind] = table
            sizes[kind] = {locale: len(values[0]) for locale, values in table.entries.items()}
        # The other styles of line breaking.
        own = {}
        for locale, found in per_locale.items():
            styles = {index: compact(os.path.join(self.compiled, found[name])) for index, name in enumerate(LINE_STYLES) if index and name in found}
            if styles and locale in locales.parents:
                own[locale] = styles
        table = tables.Table("segmentation/line/styles")
        table.entries = cldr.without_inherited(own, locales.parents)
        result["segmentation/line/styles"] = table
        sizes["segmentation/line/styles"] = {locale: sum(len(v) for v in values.values()) for locale, values in table.entries.items()}
        print("segmentation: %s" % sizes)
        self.others = {kind: table for kind, table in result.items() if kind != self.kind}
        return result[self.kind]


class SegmentationOther:
    """A kind of segmentation that Segmentation makes (finish it after that one)."""

    def __init__(self, segmentation, kind):
        self.segmentation = segmentation
        self.kind = kind

    def read(self, locale, root):
        pass

    def finish(self, locales):
        return self.segmentation.others[self.kind]

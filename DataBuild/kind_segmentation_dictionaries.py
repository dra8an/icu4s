"""The kind segmentation/dictionaries: ICU4C 80's dictionaries of word and line breaking for the scripts written without
spaces, and the character sets of its dictionary break engines (common/dictbe.cpp), from Scripts/get-icu-dictionaries.sh
(work/icu-dictionaries). Overnight T6, decision 204.

A dictionary is an entry of the locale of its language (th, lo, my, km), so that the data tool's cut by locale ships it
only to an app whose locales use the script; the segmenters look it up by that language, whatever the segmenter's own
locale (ICU4C chooses the engine by the script of the text). Without it, a run of the script is segmented by the rules
alone, as before.

    key 0   the dictionary: u32 the transform of ICU4C's DictionaryData (TRANSFORM_TYPE_OFFSET | the offset of the
            script's block: a code point is a byte of the trie as its distance from the offset), then the BytesTrie.
    key 1   the engine's sets, in this order: the word set (the characters the engine handles), the marks, the
            characters that can end a word, those that can begin one; each: u16 count, then count ranges (u32 first,
            u32 last).
    key 2   Chinese and Japanese (CjkBreakEngine; overnight T6 step 2): the UCharsTrie of ICU4C's cjdict, with the cost of
            each word as its value (its 16-bit units, little-endian). An entry of each language written in Han or kana
            (ja, zh, zh-Hant, yue, yue-Hans); the pack stores equal values once. Its key 1 has the word set only.

No section.
"""
import os
import struct

import tables

SCRIPTS = {"th": ("thaidict", "thai"), "lo": ("laodict", "lao"), "my": ("burmesedict", "burmese"), "km": ("khmerdict", "khmer")}
SETS = ["word", "mark", "end", "begin"]
CJ_LOCALES = ["ja", "zh", "zh-Hant", "yue", "yue-Hans"]


class SegmentationDictionaries:
    kind = "segmentation/dictionaries"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        sets = {}
        for line in open(os.path.join(self.folder, "sets.txt"), encoding="ascii"):
            script, name, *ranges = line.split()
            sets[(script, name)] = [tuple(int(part, 16) for part in item.split("-")) for item in ranges]
        table = tables.Table(self.kind)
        sizes = []
        for locale, (file, script) in SCRIPTS.items():
            data = open(os.path.join(self.folder, file + ".dict"), "rb").read()
            data = data[struct.unpack_from("<H", data, 0)[0]:]               # after ICU's data header
            indexes = struct.unpack_from("<8i", data, 0)
            assert indexes[4] == 0, (file, "a BytesTrie without values")    # TRIE_TYPE_BYTES
            dictionary = struct.pack("<I", indexes[5]) + data[indexes[0]:indexes[3]]
            packed = b""
            for name in SETS:
                ranges = sets[(script, name)]
                packed += struct.pack("<H", len(ranges)) + b"".join(struct.pack("<2I", first, last) for first, last in ranges)
            table.entries[locale] = {0: dictionary, 1: packed}
            sizes.append("%s %d" % (locale, len(dictionary) + len(packed)))
        data = open(os.path.join(self.folder, "cjdict.dict"), "rb").read()
        data = data[struct.unpack_from("<H", data, 0)[0]:]
        indexes = struct.unpack_from("<8i", data, 0)
        assert indexes[4] == 9 and indexes[5] == 0, ("cjdict", "a UCharsTrie with values, no transform")
        packed = b""
        for name in SETS:
            ranges = sets[("cj", name)]
            packed += struct.pack("<H", len(ranges)) + b"".join(struct.pack("<2I", first, last) for first, last in ranges)
        for locale in CJ_LOCALES:
            if locale in locales.parents:
                table.entries[locale] = {1: packed, 2: bytes(data[indexes[0]:indexes[3]])}
        sizes.append("cj %d (%s)" % (indexes[3] - indexes[0], " ".join(l for l in CJ_LOCALES if l in locales.parents)))
        print("segmentation/dictionaries: " + ", ".join(sizes) + " bytes")
        return table

"""The kind segmentation/sentence/abbreviations (overnight T7, decision 204): the abbreviations after which a sentence
does not end in ICU4C's sentence break iterator with the keyword ss=standard (FilteredBreakIteratorBuilder of
common/filteredbrk.cpp). The lists are ICU4C 80's data/brkitr/*.txt ("exceptions", "SentenceBreak"; CLDR's
segments/*.xml, suppressions), for de, en, es, fr, it, pt, ru; an entry of each of these locales, so that the cut by
locale ships an app only the lists of its locales, and a kind of its own, so that an app that does not ask for it does
not get it.

The builder's work is done here: SimpleFilteredBreakIteratorBuilder::build splits the list into the strings that are
matched backwards from a boundary (a whole abbreviation, "Mr.", or the part up to its first full stop when one follows,
"Ph." of "Ph.D.": a partial match) and the strings that are then matched forwards from the start of a partial match.
Key 0 (text, UTF-8): the strings matched backwards, each after a flag ("M" an exception, "P" a partial match, which
the forwards list decides), in the builder's order; then U+0000; then the strings matched forwards from the start of a
partial match. The strings of each list are separated by U+000A.
"""
import os
import re

import tables

LOCALES = ["de", "en", "es", "fr", "it", "pt", "ru"]


def read_list(path):
    """The SentenceBreak array of an ICU4C brkitr file, in its order, each string once (UStringSet)."""
    text = open(path, encoding="utf-8-sig").read()
    found = re.search(r"SentenceBreak:array\{(.*?)\}", text, re.S)
    if not found:
        return []
    strings = []
    for item in re.findall(r'"((?:[^"\\]|\\.)*)"', found.group(1)):
        item = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), item)
        if item not in strings:
            strings.append(item)
    return strings


def split(strings):
    """SimpleFilteredBreakIteratorBuilder::build: (backwards [(flag, string)], forwards [string]), in its order."""
    SUPPRESS = 1
    partials = [0] * len(strings)
    backward, forward = [], []
    for i, string in enumerate(strings):
        stop = string.find(".")
        if stop > -1 and stop + 1 != len(string):
            same_as = -1
            prefix = string[:stop + 1]
            for j, other in enumerate(strings):
                if j == i:
                    continue
                if other[:stop + 1] == prefix:
                    if partials[j] == 0:
                        partials[j] = SUPPRESS | 2
                    elif partials[j] & SUPPRESS:
                        same_as = j
            if same_as == -1 and partials[i] == 0:
                backward.append(("P", prefix))
                partials[i] = SUPPRESS | 2
    for i, string in enumerate(strings):
        if partials[i] == 0:
            backward.append(("M", string))
        else:
            forward.append(string)
    return backward, forward


class SentenceAbbreviations:
    kind = "segmentation/sentence/abbreviations"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        sizes = []
        for locale in LOCALES:
            strings = read_list(os.path.join(self.folder, locale + ".txt"))
            if not strings or locale not in locales.parents:
                continue
            backward, forward = split(strings)
            table.entries[locale] = {0: "\n".join(flag + string for flag, string in backward) + "\0" + "\n".join(forward)}
            sizes.append("%s %d" % (locale, len(strings)))
        print("segmentation/sentence/abbreviations: " + ", ".join(sizes) + " abbreviations")
        return table

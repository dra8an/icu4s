"""The kind numbers/compact: the patterns of compact notation ("1.2K", "1.2 thousand", "$1.2K").

From common/main of CLDR: numbers/decimalFormats/decimalFormatLength[@type="short" or "long"] and
numbers/currencyFormats/currencyFormatLength[@type="short"].

A key is 32 bits: numbering system (8 bits), group (8 bits), magnitude (8 bits), plural form (8 bits).

    group       0 decimal short, 1 decimal long, 2 currency short, 3 currency short for a currency sign that is letters
    magnitude   the power of 10 of the pattern: 3 for the pattern of 1000
    plural form 0 zero, 1 one, 2 two, 3 few, 4 many, 5 other; 6 and 7: the patterns for exactly 0 and exactly 1

    A value is the pattern: "0K", "00 thousand", "¤0M". The pattern "0" says "no compact form at this magnitude".

    In root: the group 128 + g of a system is where to look when no locale of the chain has a pattern of the
    group g: "latn/0" is the group 0 of the system "latn". These are the "same as" rules of root for a
    numbering system. Only the short groups have them, as in the data of ICU4C.

A pattern with the "inherit" mark of CLDR is not the same as no pattern. With no pattern for "one", a number
takes the pattern for "other" of the same group. With the mark, CLDR says where the pattern comes from: the
parents, then the "same as" rules of root (also "the long patterns are the short patterns"), and at the end of
that way the pattern for "other". So the long pattern for "one" of Konkani is its short pattern "0हज", and
not its long pattern for "other". The table has such a pattern as an entry, as the data of ICU4C has it:
up to the largest magnitude that the locale itself has a pattern for in the group. (The data of ICU4C 80
has no entry for a mark above that magnitude. So a very large number in the long form of Asturian has the
pattern of the largest magnitude, "millones", and not the short pattern that the mark stands for.)

No section.
"""
import re
import sys

import cldr
import tables

PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5, "0": 6, "1": 7}
GROUPS = {("decimal", "short"): 0, ("decimal", "long"): 1, ("currency", "short"): 2}


def key(system, group, magnitude=0, plural=0):
    return tables.NUMBERING_SYSTEMS[system] << 24 | group << 16 | magnitude << 8 | plural


class Compact:
    kind = "numbers/compact"

    def __init__(self):
        self.aliases = {}     # (system, group) -> (system, group): every "same as" rule of root
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        for kind in ("decimal", "currency"):
            for formats in root.findall("./numbers/%sFormats" % kind):
                system = formats.get("numberSystem")
                if formats.find("alias") is not None:
                    # Root: "the patterns of this system are those of latn".
                    match = re.fullmatch(r"\.\./%sFormats\[@numberSystem='(\w+)'\]" % kind, formats.find("alias").get("path"))
                    if locale != "und" or not match:
                        sys.exit("%s: an alias of compact patterns that the reader does not know" % locale)
                    for (a_kind, _), group in GROUPS.items():
                        if a_kind == kind:
                            for g in (group, 3) if group == 2 else (group,):
                                self.aliases[(system, g)] = (match.group(1), g)
                                if g != 1:
                                    entries[key(system, 128 + g)] = "%s/%d" % (match.group(1), g)
                    continue
                for length in formats.findall("%sFormatLength" % kind):
                    group = GROUPS.get((kind, length.get("type")))
                    if group is None:
                        continue
                    if length.find("alias") is not None:
                        # Root: "the long patterns are the short patterns".
                        match = re.fullmatch(r"\.\./%sFormatLength\[@type='(\w+)'\]" % kind, length.find("alias").get("path"))
                        if locale != "und" or not match or (kind, match.group(1)) not in GROUPS:
                            sys.exit("%s: an alias of compact patterns that the reader does not know" % locale)
                        self.aliases[(system, group)] = (system, GROUPS[(kind, match.group(1))])
                        continue
                    for form in length.findall("%sFormat" % kind):
                        if form.get("type") not in (None, "standard"):
                            sys.exit("%s: a compact pattern of the type %s" % (locale, form.get("type")))
                        for element in form.findall("pattern"):
                            a_group = group
                            if element.get("alt") == "alphaNextToNumber" and group == 2:
                                a_group = 3
                            elif element.get("alt"):
                                self.skipped["alt"] += 1
                                continue
                            inherited = element.text == cldr.INHERIT and element.get("draft") not in cldr.SKIPPED_DRAFTS
                            if not inherited and not cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                                continue
                            magnitude = len(element.get("type")) - 1
                            if not re.fullmatch(r"10+", element.get("type")) or element.get("count") not in PLURALS:
                                sys.exit("%s: a compact pattern for %s, %s" % (locale, element.get("type"), element.get("count")))
                            entries[key(system, a_group, magnitude, PLURALS[element.get("count")])] = element.text or ""

    def resolve(self, locales, origin, system, group, magnitude, plural, first=None):
        """What CLDR gives for a pattern, and the locale that has it: the locales from `first` (or `origin`) up;
        then the "same as" rule of root, from `origin` again; at the end of that way, the pattern for "other"."""
        for step in locales.chain(first or origin):
            value = self.own.get(step, {}).get(key(system, group, magnitude, plural))
            if value is not None and value != cldr.INHERIT:
                return value, step
        if (system, group) in self.aliases:
            return self.resolve(locales, origin, *self.aliases[(system, group)], magnitude, plural)
        if plural < 5:
            return self.resolve(locales, origin, system, group, magnitude, 5)
        return None, None

    def finish(self, locales):
        # The patterns with the "inherit" mark: the pattern that CLDR gives there.
        resolved = {}
        codes = {code: name for name, code in tables.NUMBERING_SYSTEMS.items()}
        for locale, entries in self.own.items():
            # The largest magnitude of each group for which the locale itself has a pattern.
            largest = {}
            for a_key, value in entries.items():
                if value != cldr.INHERIT and not a_key >> 16 & 0x80:
                    largest[a_key >> 16] = max(largest.get(a_key >> 16, 0), a_key >> 8 & 0xFF)
            for a_key, value in entries.items():
                if value == cldr.INHERIT:
                    system, group, magnitude, plural = codes[a_key >> 24], a_key >> 16 & 0xFF, a_key >> 8 & 0xFF, a_key & 0xFF
                    parent = locales.parents[locale]
                    value = self.resolve(locales, locale, system, group, magnitude, plural, first=parent)[0] if parent else None
                    # As in the data of ICU: no entry above the largest magnitude that the locale itself has a pattern for.
                    resolved[(locale, a_key)] = value if magnitude <= largest.get(a_key >> 16, 0) else None
        for (locale, a_key), value in resolved.items():
            if value is None:
                del self.own[locale][a_key]
            else:
                self.own[locale][a_key] = value
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("numbers/compact: %d patterns read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table

"""The kind numbers: the numbering systems of each locale, the digits of each system, the symbols and the
patterns of numbers."""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

OTHERS = {"native": 1, "traditional": 2, "finance": 3}
# The numbering systems that the library writes by hand (Sources/Core/Numbers.swift); the others written by rules get
# their rules as data.
BY_HAND = {"roman", "romanlow", "hebr", "jpanyear", "hanidays"}
# The element of each kind of pattern, and the names of its patterns (tables.NUMBER_PATTERNS, before a "-").
PATTERN_KINDS = {"decimal": ["decimal"], "percent": ["percent"], "scientific": ["scientific"], "currency": ["currency", "accounting"]}


class Numbers:
    kind = "numbers"

    def __init__(self, cldr_folder):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.digits = {}
        self.rules = {}
        root = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "numberingSystems.xml")).getroot()
        for element in root.findall("./numberingSystems/numberingSystem"):
            name = element.get("id")
            if name not in tables.NUMBERING_SYSTEMS:
                sys.exit("a numbering system with no code: %s. Add it at the end of NUMBERING_SYSTEMS in tables.py" % name)
            if element.get("type") == "numeric":
                self.digits[name] = element.get("digits")
            elif name not in BY_HAND:
                self.rules[name] = rule_text(cldr_folder, element.get("rules"))

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        for element in root.findall("./numbers/defaultNumberingSystem"):
            if cldr.usable(element, self.skipped):
                entries[tables.number_key(None, 0, 0)] = element.text
        for element in root.findall("./numbers/otherNumberingSystems/*"):
            if element.tag in OTHERS and cldr.usable(element, self.skipped):
                entries[tables.number_key(None, 0, OTHERS[element.tag])] = element.text
        for symbols in root.findall("./numbers/symbols"):
            system = symbols.get("numberSystem")
            if symbols.find("alias") is not None:
                # Only root has these, and each says "the symbols of latn". The reader has this rule.
                if locale != "und" or symbols.find("alias").get("path") != "../symbols[@numberSystem='latn']":
                    sys.exit("%s: an alias of number symbols that the reader does not know" % locale)
                continue
            for element in symbols:
                if element.tag in tables.NUMBER_SYMBOLS and cldr.usable(element, self.skipped):
                    entries[tables.number_key(system, 2, tables.NUMBER_SYMBOLS.index(element.tag))] = element.text or ""
        # The pattern of a range of numbers ("{0}–{1}"), for each numbering system. Root says "the patterns of latn"
        # for each other system; the reader has this rule, as for the symbols.
        for misc in root.findall("./numbers/miscPatterns"):
            system = misc.get("numberSystem")
            if misc.find("alias") is not None:
                if locale != "und" or misc.find("alias").get("path") != "../miscPatterns[@numberSystem='latn']":
                    sys.exit("%s: an alias of misc patterns that the reader does not know" % locale)
                continue
            for element in misc.findall("pattern"):
                if element.get("type") == "range" and cldr.usable(element, self.skipped):
                    entries[tables.number_key(system, tables.NUMBER_MISC_SET, 0)] = element.text or ""
        for element in root.findall("./numbers/minimumGroupingDigits"):
            if cldr.usable(element, self.skipped):
                entries[tables.number_key(None, 0, tables.MINIMUM_GROUPING_ITEM)] = element.text
        # The patterns. Each is at numbers/<kind>Formats[@numberSystem]/<kind>FormatLength (with no type)/<kind>Format/pattern.
        for kind in PATTERN_KINDS:
            for formats in root.findall("./numbers/%sFormats" % kind):
                system = formats.get("numberSystem")
                if formats.find("alias") is not None:
                    self.alias(locale, formats.find("alias"), kind, system, [name for name in tables.NUMBER_PATTERNS if name.split("-")[0] in PATTERN_KINDS[kind]])
                    continue
                for length in formats.findall("%sFormatLength" % kind):
                    if length.get("type") is not None:
                        continue                      # the compact patterns: another kind
                    for form in length.findall("%sFormat" % kind):
                        name = "accounting" if form.get("type") == "accounting" else PATTERN_KINDS[kind][0]
                        if form.find("alias") is not None:
                            self.alias(locale, form.find("alias"), kind, system, [n for n in tables.NUMBER_PATTERNS if n.split("-")[0] == name])
                            continue
                        for element in form.findall("pattern"):
                            if element.get("count") is not None or element.get("type") is not None:
                                continue
                            item = name + ("-" + element.get("alt") if element.get("alt") else "")
                            if item in tables.NUMBER_PATTERNS and cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                                entries[tables.number_key(system, 3, tables.NUMBER_PATTERNS.index(item))] = element.text or ""
        if locale == "und":
            for name, digits in self.digits.items():
                entries[tables.number_key(name, 1, 0)] = digits

    def alias(self, locale, alias, kind, system, names):
        """A "same as" rule of root, for some patterns of a system: an entry of the set 4 for each."""
        if locale != "und":
            sys.exit("%s: an alias of number patterns outside of root" % locale)
        path = alias.get("path")
        to_system = re.fullmatch(r"\.\./%sFormats\[@numberSystem='(\w+)'\]" % kind, path)
        to_standard = path == "../currencyFormat[@type='standard']"
        if not to_system and not to_standard:
            sys.exit("an alias of number patterns that the reader does not know: %s" % path)
        for name in names:
            target = "%s/%d" % (to_system.group(1), tables.NUMBER_PATTERNS.index(name)) if to_system else \
                "%s/%d" % (system, tables.NUMBER_PATTERNS.index(name.replace("accounting", "currency")))
            self.own["und"][tables.number_key(system, 4, tables.NUMBER_PATTERNS.index(name))] = target

    def finish(self, locales):
        for locale, entries in self.own.items():
            for key, name in entries.items():
                if key >> 24 == 0 and key & 0xFFFF < tables.MINIMUM_GROUPING_ITEM and name not in tables.NUMBERING_SYSTEMS:
                    sys.exit("%s names a numbering system with no code: %s" % (locale, name))
        for name, text in self.rules.items():
            self.own["und"][tables.number_key(name, tables.NUMBER_RULES_SET, 0)] = text
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("numbers: %d systems with digits, %d values read (numbering systems and symbols), skipped: %s" % (
            len(self.digits), sum(len(v) for v in self.own.values()) - len(self.digits), self.skipped))
        return table


def rule_sets(cldr_folder, locale, grouping):
    """The rule sets of a grouping of CLDR's rbnf file of a locale ("NumberingSystemRules" of root,
    "SpelloutRules" of zh): their names in order, and the rules of each as one text ("-x: −>>;0: 0;...")."""
    path = os.path.join(cldr_folder, "rbnf", locale + ".xml")
    root = ElementTree.parse(path).getroot()
    for element in root.findall("./rbnf/rulesetGrouping"):
        if element.get("type") != grouping:
            continue
        names, rules, current = [], {}, None
        for line in element.find("rbnfRules").text.split("\n"):
            line = line.strip()
            if not line or line.startswith("//"):
                continue
            if re.fullmatch(r"%%?[\w-]+:", line):
                current = line[:-1]
                names.append(current)
                rules[current] = ""
            else:
                rules[current] += line
        return names, rules
    sys.exit("%s has no rule grouping %s" % (path, grouping))


def rule_text(cldr_folder, name):
    """The rules of a numbering system: "zh/SpelloutRules/spellout-cardinal" or "armenian-upper" (in root's
    NumberingSystemRules). The named rule set first, then those that it calls, in the order of the file."""
    parts = name.split("/")
    locale, grouping, wanted = (parts[0], parts[1], parts[2]) if len(parts) == 3 else ("root", "NumberingSystemRules", parts[0])
    names, rules = rule_sets(cldr_folder, locale, grouping)
    first = "%" + wanted
    reached, todo = {first}, [first]
    while todo:
        for called in re.findall(r"(%%?[\w-]+)", rules[todo.pop()]):
            if called not in reached:
                if called not in rules:
                    sys.exit("%s: the rule set %s calls %s, which is not in the file" % (name, wanted, called))
                reached.add(called)
                todo.append(called)
    order = [first] + [n for n in names if n in reached and n != first]
    return "".join("%s:%s" % (n, rules[n]) for n in order)


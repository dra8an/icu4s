"""The kind names/person (overnight T9, decision 207): CLDR's personNames, for PersonNameFormatter (as ICU4J's
PersonNameFormatterImpl reads them from its resource bundles, each value with fallback along the chain of locales).

A key is 16 bits (text values):
    0   nameOrderLocales givenFirst (locale identifiers separated by spaces)
    1   nameOrderLocales surnameFirst
    2   parameterDefault formality          3   parameterDefault length
    4   nativeSpaceReplacement              5   foreignSpaceReplacement
    6   initialPattern initial              7   initialPattern initialSequence
    16 + 54 * alt + 18 * order + 6 * length + 2 * usage + formality: a name pattern; alt 0 the pattern, 1 alt="1" (each
        inherits on its own, as in CLDR: ca's medium alt="1" is its long one through root's alias); order givenFirst 0,
        surnameFirst 1, sorting 2; length long 0, medium 1, short 2; usage referring 0, addressing 1, monogram 2;
        formality formal 0, informal 1. ICU4J reads them as one array: alt 0, then alt 1.
    200 + 18 * order + 6 * length + 2 * usage + formality, in root only: root's alias of the patterns (source="locale"),
        the index of the patterns to look up instead, again from the first locale of the chain (as ICU's resource
        aliases resolve: be's medium pattern is be's long one, not root's).
In root only, what ICU4J takes from likely subtags and UScript:
    300 the likely script of a language when it is not Latn ("Cyrl ru uk ...", a line per script), and of a language
        and a region when it differs from the language's ("Hant zh_TW ...")
    301 the likely language of a script ("Arab ar", a line per script: CLDR's und_Xxxx)
    302 the codes of the scripts in the order of ICU4C's numbers (4 letters each; Script of the module
        UnicodeProperties is that number)
Only the values that differ from the parent's are entries (cldr.without_inherited).
"""
import os
import re
import xml.etree.ElementTree as ElementTree

import cldr
import tables

ORDERS = ["givenFirst", "surnameFirst", "sorting"]
LENGTHS = ["long", "medium", "short"]
USAGES = ["referring", "addressing", "monogram"]
FORMALITIES = ["formal", "informal"]
SIMPLE = {("nameOrderLocales", "givenFirst"): 0, ("nameOrderLocales", "surnameFirst"): 1,
          ("parameterDefault", "formality"): 2, ("parameterDefault", "length"): 3,
          ("initialPattern", "initial"): 6, ("initialPattern", "initialSequence"): 7}


ALTS = 2


def pattern_key(order, length, usage, formality):
    """The index of the patterns of these options (0 to 53)."""
    return 18 * ORDERS.index(order) + 6 * LENGTHS.index(length) + 2 * USAGES.index(usage) + FORMALITIES.index(formality)


class PersonNames:
    kind = "names/person"

    def __init__(self, cldr_folder, properties_export):
        self.cldr_folder = cldr_folder
        self.properties_export = properties_export
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "unknown": 0}

    def read(self, locale, root):
        names = root.find("./personNames")
        if names is None:
            return
        values = self.own.setdefault(locale, {})
        aliases = {}
        for element in names:
            if element.tag == "nameOrderLocales":
                values[SIMPLE[("nameOrderLocales", element.get("order"))]] = " ".join((element.text or "").split())
            elif element.tag in ("parameterDefault", "initialPattern"):
                attribute = "parameter" if element.tag == "parameterDefault" else "type"
                if cldr.usable(element, self.skipped):
                    values[SIMPLE[(element.tag, element.get(attribute))]] = element.text or ""
            elif element.tag in ("nativeSpaceReplacement", "foreignSpaceReplacement"):
                values[4 if element.tag == "nativeSpaceReplacement" else 5] = element.text or ""
            elif element.tag == "personName":
                key = pattern_key(element.get("order"), element.get("length"), element.get("usage"), element.get("formality"))
                alias = element.find("alias")
                if alias is not None:
                    found = dict(re.findall(r"@(\w+)='([^']+)'", alias.get("path")))
                    aliases[key] = pattern_key(found["order"], found["length"], found["usage"], found["formality"])
                    continue
                for pattern in element.findall("namePattern"):
                    if pattern.get("draft") in cldr.SKIPPED_DRAFTS:
                        self.skipped["draft"] += 1
                        continue
                    alt = int(pattern.get("alt") or 0)
                    assert alt < ALTS, (locale, alt)
                    values[16 + 54 * alt + key] = pattern.text
            else:
                self.skipped["unknown"] += 1
        for key, target in aliases.items():
            values[200 + key] = str(target)

    def likely(self):
        """Keys 300 and 301 of root, from CLDR's likelySubtags."""
        root = ElementTree.parse(os.path.join(self.cldr_folder, "supplemental", "likelySubtags.xml")).getroot()
        pairs = {element.get("from"): element.get("to") for element in root.findall("./likelySubtags/likelySubtag")}
        language_script, by_script, of_script = {}, {}, {}
        for source, target in pairs.items():
            parts = source.split("_")
            script = target.split("_")[1]
            if len(parts) == 1 and parts[0] != "und":
                language_script[parts[0]] = script
            elif len(parts) == 2 and parts[0] == "und" and len(parts[1]) == 4:
                of_script[parts[1]] = target.split("_")[0]
        for source, target in pairs.items():
            parts = source.split("_")
            script = target.split("_")[1]
            if len(parts) == 1 and parts[0] != "und" and script != "Latn":
                by_script.setdefault(script, []).append(parts[0])
            elif len(parts) == 2 and parts[0] != "und" and len(parts[1]) != 4 and script != language_script.get(parts[0], "Latn"):
                by_script.setdefault(script, []).append(source)
        scripts = "\n".join(script + " " + " ".join(sorted(items)) for script, items in sorted(by_script.items()))
        languages = "\n".join("%s %s" % (script, language) for script, language in sorted(of_script.items()))
        return scripts, languages

    def script_codes(self):
        """Key 302 of root: the 4-letter code of each Script value, by ICU4C's number."""
        codes = {}
        for line in open(self.properties_export, encoding="utf-8"):
            fields = line.rstrip("\n").split("\t")
            if fields[0] == "value" and fields[1] == "4106":
                codes[int(fields[2])] = fields[3].split("|")[0]
        return "".join(codes.get(n, "Zzzz") for n in range(max(codes) + 1))

    def finish(self, locales):
        table = tables.Table(self.kind)
        own = {locale: values for locale, values in self.own.items() if locale in locales.parents}
        root = own.setdefault("und", {})
        root[300], root[301] = self.likely()
        root[302] = self.script_codes()
        table.entries = cldr.without_inherited(own, locales.parents)
        print("names/person: %d locales, skipped: %s" % (len(own), self.skipped))
        return table

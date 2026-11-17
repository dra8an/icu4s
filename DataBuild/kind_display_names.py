"""The kinds names/languages, names/scripts and names/locales: the display names of languages, of scripts, and of
the other parts of a locale identifier. From common/main of CLDR (localeDisplayNames, contextTransforms).
(The names of regions are the kind names/regions: kind_regions.py.)

names/languages. A key is 32 bits: form (4 bits), then a number of 28 bits made from the code of the language as
CLDR writes it ("de", "en_GB", "zh_Hans": tables.name_number28()). The forms are tables.NAME_FORMS: 0 the name,
1 "short", 2 "long", 3 "variant", 4 "menu", 5 "core", 6 "extension" (the last 2 are CLDR's attribute "menu").
Form 14, in names/languages and names/scripts: the context transforms (see transform_key).
In root, form 15: an old code of a language ("iw") and the code that takes its place ("he"; it can have 2 parts:
"sr_Latn" for "sh"), from the language aliases of CLDR (supplementalMetadata.xml). ICU4C looks for the name of the
new code when the old one has no name.

names/scripts. A key is 32 bits: form (4 bits), then the 4 letters of the script as a number in base 26.

names/locales. A key is 32 bits: group (4 bits), then an item of 28 bits.
    group 0     the name of a variant: the item is a number made from the variant in capital letters ("POSIX")
    group 1     the name of a key ("calendar"): the item is a number made from the key
    group 2     the name of a value of a key: the item is a number made from "key/value" ("calendar/gregorian")
    group 3, 4  the same in the forms "short" and "variant"
    group 5     the patterns of a locale name: item 0 the name with its parts "{0} ({1})", 1 what is between
                2 parts "{0}, {1}", 2 a key with its value "{0}: {1}"
    group 6     the context transforms of CLDR for names: item = 2 * usage + place, with the usages languages (0),
                script, territory, variant, key, keyValue, and the places uiListOrMenu (0) and stand-alone (1).
                The text is the transform: "titlecase-firstword".

No section.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

USAGES = ["languages", "script", "territory", "variant", "key", "keyValue"]
PLACES = ["uiListOrMenu", "stand-alone"]


def transform_key(usage, place):
    """The kind and the key of a context transform: whether a name gets a capital letter in a menu (place 0) or
    alone (place 1). It is in the kind of the names that it is for, so that an app with a list of languages has
    all that the list needs in names/languages."""
    if usage == "languages":
        return "names/languages", 14 << 28 | place
    if usage == "script":
        return "names/scripts", 14 << 28 | place
    if usage == "territory":
        return "names/regions", 15 << 11 | place
    return "names/locales", 6 << 28 | 2 * USAGES.index(usage) + place


def read_transforms(root, kind, names, skipped):
    """The context transforms of a locale file that belong to a kind, into `names`."""
    for usage in root.findall("./contextTransforms/contextTransformUsage"):
        if usage.get("type") in USAGES:
            for element in usage.findall("contextTransform"):
                if element.get("type") in PLACES:
                    its_kind, a_key = transform_key(usage.get("type"), PLACES.index(element.get("type")))
                    if its_kind == kind and cldr.usable(element, skipped):
                        names[a_key] = element.text or ""


def form_of(element, locale, what):
    """The form of a name: CLDR's attribute "alt", or "menu" for a language. None for a form that the data does not take."""
    name = element.get("alt") or element.get("menu")
    if name is None:
        return 0
    if name not in tables.NAME_FORMS:
        return None
    return tables.NAME_FORMS.index(name)


def drop_same_forms(own, locales, shift, forms=(1, 2, 3, 4, 7, 8, 9, 10, 11)):
    """A name in a form of CLDR's attribute "alt" ("short") is not in the data of ICU4C when no parent has the
    form and the name is the same as the plain name which the locale has, of its own or from a parent.
    (In CLDR's terms: the value is the one that would be inherited, sideways.) `shift`: where the form is in a key."""

    def value(locale, a_key, above=False):
        for index, step in enumerate(locales.chain(locale)):
            if not (above and index == 0) and a_key in own.get(step, {}):
                return own[step][a_key]
        return None

    for locale in sorted(locales.parents, key=lambda one: len(list(locales.chain(one)))):
        entries = own.get(locale, {})
        for a_key in [a_key for a_key in entries if a_key >> shift in forms]:
            if value(locale, a_key, above=True) is None and entries[a_key] == value(locale, a_key & ((1 << shift) - 1)):
                del entries[a_key]


class Names:
    """What the 3 kinds share."""

    def __init__(self):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "bad code": 0, "form": 0}
        self.names = {}

    def number(self, name):
        number = tables.name_number28(name)
        if self.names.setdefault(number, name) != name:
            sys.exit("%s: %s and %s have the same number" % (self.kind, name, self.names[number]))
        return number

    def finish(self, locales):
        drop_same_forms(self.own, locales, 28)
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("%s: %d names read, skipped: %s" % (self.kind, sum(len(v) for v in self.own.values()), self.skipped))
        return table


class Languages(Names):
    kind = "names/languages"

    def __init__(self, cldr_folder):
        super().__init__()
        metadata = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalMetadata.xml")).getroot()
        self.aliases = {}
        for alias in metadata.iter("languageAlias"):
            # Only an old code that is one language subtag: ICU4C looks for a new code only then.
            # Or an old code with "i" or "x" before it, which ICU4C reads as one language: "i-klingon".
            if re.fullmatch(r"[a-z]{2,8}|[ix]_[a-z0-9]+", alias.get("type")) and " " not in alias.get("replacement"):
                self.aliases[15 << 28 | self.number(alias.get("type").replace("_", "-"))] = alias.get("replacement")

    def finish(self, locales):
        self.own.setdefault("und", {}).update(self.aliases)
        return super().finish(locales)

    def read(self, locale, root):
        names = self.own.setdefault(locale, {})
        for element in root.findall("./localeDisplayNames/languages/language"):
            form = form_of(element, locale, "language")
            if form is None:
                self.skipped["form"] += 1
            elif cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                names[form << 28 | self.number(element.get("type"))] = element.text or ""
        read_transforms(root, self.kind, names, self.skipped)


class Scripts(Names):
    kind = "names/scripts"

    def read(self, locale, root):
        names = self.own.setdefault(locale, {})
        for element in root.findall("./localeDisplayNames/scripts/script"):
            code, form = element.get("type"), form_of(element, locale, "script")
            if form is None:
                self.skipped["form"] += 1
            elif not re.fullmatch(r"[A-Z][a-z]{3}", code):
                self.skipped["bad code"] += 1
            elif cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                names[form << 28 | tables.script_key(code)] = element.text or ""
        read_transforms(root, self.kind, names, self.skipped)


class LocaleNames(Names):
    kind = "names/locales"

    def __init__(self, cldr_folder):
        """In root, from CLDR's folder bcp47: group 7, the key of a Unicode extension ("ca") and the key that the
        names have ("calendar"); group 8, a key and a value of an extension ("ca/gregory") and the value that the
        names have ("gregorian"). Only where the 2 are not the same. As ICU4C's keyTypeData.
        From CLDR's aliases (supplementalMetadata.xml, the reason "overlong"): group 9, a language of 3 letters
        and its code of 2 letters ("eng", "en"); group 10, the same for a region ("USA", "US"). ICU4C has 2 lists
        for that in its code (uloc.cpp), which are not the same in every code: see known-differences.md."""
        super().__init__()
        self.extension_names = {}
        folder = os.path.join(cldr_folder, "bcp47")
        for name in sorted(os.listdir(folder)):
            if not name.endswith(".xml"):
                continue
            for key in ElementTree.parse(os.path.join(folder, name)).getroot().iter("key"):
                if key.get("extension", "u") != "u":
                    continue
                if key.get("alias"):
                    self.extension_names[7 << 28 | self.number(key.get("name"))] = key.get("alias").split()[0]
                for a_type in key.findall("type"):
                    if a_type.get("alias"):
                        self.extension_names[8 << 28 | self.number(key.get("name") + "/" + a_type.get("name"))] = a_type.get("alias").split()[0]
        metadata = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalMetadata.xml")).getroot()
        for group, tag, old, new in ((9, "languageAlias", r"[a-z]{3}", r"[a-z]{2}"), (10, "territoryAlias", r"[A-Z]{3}", r"[A-Z]{2}")):
            for alias in metadata.iter(tag):
                if alias.get("reason") == "overlong" and re.fullmatch(old, alias.get("type")) and re.fullmatch(new, alias.get("replacement")):
                    self.extension_names[group << 28 | self.number(alias.get("type"))] = alias.get("replacement")

    def finish(self, locales):
        self.own.setdefault("und", {}).update(self.extension_names)
        return super().finish(locales)

    def read(self, locale, root):
        names = self.own.setdefault(locale, {})
        for element in root.findall("./localeDisplayNames/variants/variant"):
            if element.get("alt"):
                self.skipped["form"] += 1
            elif cldr.usable(element, self.skipped):
                names[self.number(element.get("type").upper())] = element.text or ""
        for element in root.findall("./localeDisplayNames/keys/key"):
            if cldr.usable(element, self.skipped):
                names[1 << 28 | self.number(element.get("type"))] = element.text or ""
        for element in root.findall("./localeDisplayNames/types/type"):
            group = {None: 2, "short": 3, "variant": 4}.get(element.get("alt"))
            if element.get("scope") or group is None:
                # A name with CLDR's attribute "scope" ("gregorianisch" beside "Gregorianischer Kalender") is in the data
                # of ICU4C (as "calendar%core"), but its display names do not use it: it is not in the table.
                self.skipped["form"] += 1
            elif cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                names[group << 28 | self.number(element.get("key") + "/" + element.get("type"))] = element.text or ""
        for item, tag in enumerate(("localePattern", "localeSeparator", "localeKeyTypePattern")):
            for element in root.findall("./localeDisplayNames/localeDisplayPattern/" + tag):
                if cldr.usable(element, self.skipped):
                    names[5 << 28 | item] = element.text or ""
        read_transforms(root, self.kind, names, self.skipped)

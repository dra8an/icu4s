"""Compares the kind units of the pack with the unit data of ICU4C (icu4c/source/data/unit/*.txt):
for each locale and each key, the value that the locale and its parents give.

    python3 units_icu_data.py <Data/full.pack> <icu4c/source/data/unit> [--show n]
"""
import collections
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import cldr  # noqa: E402
import tables  # noqa: E402

PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5}
WIDTHS = {"units": 0, "unitsShort": 1, "unitsNarrow": 2}
COMPOUND = {"per": 1, "times": 2, "power2": 3, "power3": 4}
NAME, PER, GENDER, IDENTIFIER, SAME_AS = 6, 7, 8, 9, 10


def parse(text):
    """A resource bundle source of ICU as nested dictionaries; a text for a string; a list for an array."""
    position = 0

    def skip():
        nonlocal position
        while position < len(text):
            if text[position].isspace() or text[position] == ",":
                position += 1
            elif text.startswith("//", position):
                position = text.index("\n", position)
            elif text.startswith("/*", position):
                position = text.index("*/", position) + 2
            else:
                break

    def string():
        nonlocal position
        out = []
        position += 1
        while text[position] != '"':
            if text[position] == "\\":
                following = text[position + 1]
                if following == "u":
                    out.append(chr(int(text[position + 2:position + 6], 16)))
                    position += 6
                elif following == "U":
                    out.append(chr(int(text[position + 2:position + 10], 16)))
                    position += 10
                else:
                    out.append(following)
                    position += 2
            else:
                out.append(text[position])
                position += 1
        position += 1
        return "".join(out)

    def block():
        """After "{": a string (or strings to join), or a table. A key can be in quotes."""
        nonlocal position
        skip()
        table, strings = {}, []
        while text[position] != "}":
            if text[position] == '"':
                value = string()
                skip()
                if text[position] == "{":
                    position += 1
                    table[value] = block()
                    skip()
                else:
                    strings.append(value)
                continue
            start = position
            while text[position] not in "{}" and not text[position].isspace():
                position += 1
            name = text[start:position]
            skip()
            if text[position] != "{":
                table[name] = None      # a bare value, as a number in an array
                continue
            position += 1
            table[name] = block()
            skip()
        position += 1
        return "".join(strings) if strings and not table else table

    skip()
    start = position
    while text[position] != "{":
        position += 1
    name = text[start:position].strip()
    position += 1
    return name, block()


def keys_of(tree, unit_numbers, unknown):
    """The entries of one file of ICU as keys of the kind units."""
    out = {}
    for top, content in tree.items():
        base = top.split(":")[0]
        if base not in WIDTHS:
            unknown[top] += 1
            continue
        width = WIDTHS[base]
        if not isinstance(content, dict):
            continue        # the alias of root: the long and the narrow patterns are the short ones
        for category, units in content.items():
            if category == "compound":
                for name, value in units.items():
                    if name in COMPOUND and name.startswith("power"):
                        for plural, genders in value.items():
                            for gender, cases in genders.items():
                                for case, pattern in cases.items():
                                    out[tables.unit_key(COMPOUND[name], width, PLURALS[plural],
                                                        0 if case == "_" else 1 + tables.UNIT_CASES_INDEX[case],
                                                        0 if gender == "_" else 1 + tables.UNIT_GENDERS_INDEX[gender])] = pattern
                    elif name in COMPOUND:
                        out[tables.unit_key(COMPOUND[name], width)] = value
                    elif name in tables.UNIT_PREFIXES:
                        out[tables.unit_key(8 + tables.UNIT_PREFIXES.index(name), width)] = value
                    else:
                        unknown["compound/" + name] += 1
                continue
            if category in ("coordinate",) or not isinstance(units, dict):
                unknown[category] += 1
                continue
            for unit, forms in units.items():
                name = unit.split(":")[0]
                number = tables.unit_number(name)
                unit_numbers.setdefault(number, category + "-" + name)
                if unit.endswith(":alias"):
                    out[tables.unit_key(number, width, SAME_AS)] = "-".join(forms.split("/")[-2:])
                    continue
                for form, value in forms.items():
                    if form == "case":
                        for case, patterns in value.items():
                            for plural, pattern in patterns.items():
                                out[tables.unit_key(number, width, PLURALS[plural], 1 + tables.UNIT_CASES_INDEX[case])] = pattern
                    elif form in PLURALS:
                        out[tables.unit_key(number, width, PLURALS[form])] = value
                    elif form in ("dnam", "per", "gender"):
                        out[tables.unit_key(number, width, {"dnam": NAME, "per": PER, "gender": GENDER}[form])] = value
                    else:
                        unknown["unit/" + form] += 1
    return out


def describe(key, names):
    unit, width, case, gender, form = key >> 16, key >> 14 & 3, key >> 9 & 31, key >> 6 & 7, key & 63
    return "%s width %d case %d gender %d form %d" % (names.get(unit, unit), width, case, gender, form)


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    full = tables.read_pack(sys.argv[1])
    ours = full.tables["units"].entries
    parents = full.locales.parents
    theirs, unknown, names = {}, collections.Counter(), {}
    for name in sorted(os.listdir(sys.argv[2])):
        if not name.endswith(".txt"):
            continue
        locale = cldr.locale_of_file(name[:-4])
        if locale not in parents:
            continue
        _, tree = parse(open(os.path.join(sys.argv[2], name), encoding="utf-8").read())
        if not isinstance(tree, dict):
            print("a file that is not a table:", name, repr(tree)[:60])
            continue
        theirs[locale] = keys_of(tree, names, unknown)

    def resolved(entries, locale, cache):
        if locale not in cache:
            parent = parents[locale]
            base = dict(resolved(entries, parent, cache)) if parent else {}
            base.update(entries.get(locale, {}))
            cache[locale] = base
        return cache[locale]

    ours_cache, theirs_cache = {}, {}
    compared = different = 0
    by_locale, by_form, examples = collections.Counter(), collections.Counter(), []
    for locale in sorted(parents):
        # Not in the unit files of ICU4C: the names of the units, the simple units, the old names, the rules for compound units.
        a = {key: value for key, value in resolved(ours, locale, ours_cache).items() if key & 63 not in (IDENTIFIER, 11, 12) and key >> 16 != 5}
        b = resolved(theirs, locale, theirs_cache)
        for key in set(a) | set(b):
            compared += 1
            if a.get(key) != b.get(key):
                different += 1
                by_locale[locale] += 1
                by_form["only ours" if key not in b else "only ICU4C" if key not in a else "another text"] += 1
                if len(examples) < show:
                    examples.append("    %s %s: ours %r, ICU4C %r" % (locale, describe(key, names), a.get(key), b.get(key)))
    print("the unit data of ICU4C: %d files. Parts that are not compared: %s" % (len(theirs), dict(unknown)))
    print("compared: %d values (locales: %d). The same: %d. Different: %d %s" % (compared, len(parents), compared - different, different, dict(by_form)))
    if by_locale:
        print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(30))))
    for line in examples:
        print(line)


main()

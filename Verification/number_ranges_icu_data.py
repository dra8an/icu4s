"""Compares the data of number ranges with ICU4C's: the pattern of a range ("{0}–{1}", set 5 of the kind numbers) for
each locale and each of its numbering systems, as ICU4C's NumberRangeFormatter finds it in the locale files (the
system's miscPatterns through the parents, then latn's, then "{0}–{1}"); and the plural ranges (key 2 of the kind
plurals) with misc/pluralRanges.txt, found by the language of the identifier.

    python3 number_ranges_icu_data.py <Data/full.pack> <icu4c/source/data>
"""
import os
import re
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import tables  # noqa: E402

FORMS = ["zero", "one", "two", "few", "many", "other"]


def main():
    full = tables.read_pack(sys.argv[1])
    locales = full.locales
    numbers, plurals = full.tables["numbers"], full.tables["plurals"]
    # ICU4C: NumberElements/<system>/miscPatterns/range of each locale file.
    ranges = {}
    folder = os.path.join(sys.argv[2], "locales")
    for name in os.listdir(folder):
        text = open(os.path.join(folder, name), encoding="utf-8").read()
        locale = name[:-4].replace("_", "-")
        locale = "und" if locale == "root" else locale
        for system, body in re.findall(r"\n        (\w+)\{\n((?:            .*\n)+?)        \}", text):
            block = re.search(r"miscPatterns\{\n(.*?)\n            \}", body, re.S)
            found = block and re.search(r"\brange\{\"([^\"]*)\"\}", block.group(1))
            if found:
                ranges[(locale, system)] = found.group(1)

    def text(value):
        return value.decode("utf-8") if isinstance(value, bytes) else value

    def theirs(locale, system):
        for wanted in (system, "latn"):
            for step in locales.chain(locale):
                if (step, wanted) in ranges:
                    return ranges[(step, wanted)]
        return "{0}–{1}"

    def ours(locale, system):
        for wanted in (system, "latn"):
            found = numbers.lookup(locales, locale, tables.number_key(wanted, tables.NUMBER_MISC_SET, 0))[0]
            if found is not None:
                return text(found)
        return "{0}–{1}"

    compared = different = 0
    for locale in sorted(locales.parents):
        default = text(numbers.lookup(locales, locale, tables.number_key(None, 0, 0))[0] or b"latn")
        for system in sorted({default, "latn"}):
            compared += 1
            if ours(locale, system) != theirs(locale, system):
                different += 1
                if different <= 10:
                    print("    %s %s: ours %r, ICU4C %r" % (locale, system, ours(locale, system), theirs(locale, system)))
    print("range patterns compared: %d (locales: %d). The same: %d. Different: %d" % (compared, len(locales.parents), compared - different, different))

    data = open(os.path.join(sys.argv[2], "misc", "pluralRanges.txt"), encoding="utf-8").read()
    sets = dict(re.findall(r"\n        (\w+)\{\"(set\d+)\"\}", data))
    rules = {}
    for name, body in re.findall(r"\n        (set\d+)\{\n(.*?)\n        \}", data, re.S):
        rules[name] = "".join("%d%d%d" % tuple(FORMS.index(form) for form in triple)
                              for triple in re.findall(r"\{\s*\"(\w+)\",\s*\"(\w+)\",\s*\"(\w+)\",?\s*\}", body))
    compared = different = 0
    for locale in sorted(locales.parents):
        language = locale.split("-")[0]
        expected = rules.get(sets.get(language), "")
        got = text(plurals.lookup(locales, locale, 2)[0] or b"")
        compared += 1
        if got != expected:
            different += 1
            if different <= 10:
                print("    %s: ours %r, ICU4C %r" % (locale, got, expected))
    print("plural ranges compared: %d locales. The same: %d. Different: %d" % (compared, compared - different, different))


main()

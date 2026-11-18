"""Compares the kind dates/intervals of the pack with the intervalFormats of ICU4C's locale files
(icu4c/source/data/locales/*.txt): for each locale, calendar and interval pattern, the value that the full lookup
gives (the locale and its parents, then root's alias to another calendar, from the first locale again).

    python3 date_intervals_icu_data.py <Data/full.pack> <icu4c/source/data/locales> [--show n]
"""
import collections
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cldr  # noqa: E402
from icu_resource import parse  # noqa: E402
import kind_date_intervals as kind  # noqa: E402
import tables  # noqa: E402


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    full = tables.read_pack(sys.argv[1])
    table = full.tables["dates/intervals"]
    locales = full.locales
    parents = locales.parents
    index = {skeleton: i for i, skeleton in enumerate(table.strings)}
    theirs, aliases = {}, {}
    for name in sorted(os.listdir(sys.argv[2])):
        if not name.endswith(".txt"):
            continue
        locale = cldr.locale_of_file(name[:-4])
        if locale not in parents:
            continue
        _, tree = parse(open(os.path.join(sys.argv[2], name), encoding="utf-8").read())
        if not isinstance(tree, dict) or not isinstance(tree.get("calendar"), dict):
            continue
        for calendar, content in tree["calendar"].items():
            if calendar not in tables.CALENDARS or not isinstance(content, dict):
                continue
            for key, value in content.items():
                if key == "intervalFormats:alias" and locale == "und":
                    aliases[calendar] = value.split("/")[3]
                elif key == "intervalFormats" and isinstance(value, dict):
                    out = theirs.setdefault(locale, {})
                    for skeleton, patterns in value.items():
                        if skeleton == "fallback":
                            out[(calendar, "fallback")] = patterns
                        elif isinstance(patterns, dict):
                            for letter, text in patterns.items():
                                out[(calendar, skeleton, letter)] = text

    def icu(locale, item):
        calendar = item[0]
        for _ in range(4):
            for step in locales.chain(locale):
                found = theirs.get(step, {}).get((calendar,) + item[1:])
                if found is not None:
                    return found
            if calendar not in aliases:
                return None
            calendar = aliases[calendar]
        return None

    def ours(locale, item):
        if item[1] == "fallback":
            key = tables.calendar_key(item[0], kind.FALLBACK, 0)
        elif item[1] in index and item[2] in kind.LETTERS:
            key = tables.calendar_key(item[0], kind.ITEMS, index[item[1]] << 5 | kind.LETTERS.index(item[2]))
        else:
            return None
        return table.lookup(locales, locale, key)[0]

    items = set()
    for entries in theirs.values():
        items.update(entries)
    calendars = sorted({item[0] for item in items} | set(aliases))
    items = {(calendar,) + item[1:] for item in items for calendar in calendars}
    compared = different = 0
    by_locale, examples = collections.Counter(), []
    for locale in sorted(parents):
        for item in sorted(items):
            a, b = ours(locale, item), icu(locale, item)
            if a is None and b is None:
                continue
            compared += 1
            if a != b:
                different += 1
                by_locale[locale] += 1
                if len(examples) < show:
                    examples.append("    %s %s: ours %r, ICU4C %r" % (locale, " ".join(item), a, b))
    print("the intervalFormats of ICU4C: %d files; aliases of root: %s" % (len(theirs), aliases))
    print("compared: %d values (locales: %d). The same: %d. Different: %d" % (compared, len(parents), compared - different, different))
    if by_locale:
        print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(30))))
    for line in examples:
        print(line)


main()

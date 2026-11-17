"""Compares the kinds of display names of the pack (names/languages, names/scripts, names/regions, names/locales)
with the data of ICU4C (icu4c/source/data/lang/*.txt, region/*.txt, and the context transforms of locales/*.txt):
for each locale and each key, the value that the locale and its parents give.

    python3 names_icu_data.py <Data/full.pack> <icu4c/source/data> [--show n]
"""
import collections
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cldr  # noqa: E402
import kind_display_names  # noqa: E402
import tables  # noqa: E402
from icu_resource import parse  # noqa: E402

USAGES = kind_display_names.USAGES
# The keys of the context transforms, for each kind.
TRANSFORMS = {kind: set() for kind in ("names/languages", "names/scripts", "names/regions", "names/locales")}
for a_usage in USAGES:
    for a_place in (0, 1):
        a_kind, a_key = kind_display_names.transform_key(a_usage, a_place)
        TRANSFORMS[a_kind].add(a_key)


def form_of(table_name):
    """"Languages%short" is the form "short" of "Languages"."""
    base, _, form = table_name.partition("%")
    return base, (tables.NAME_FORMS.index(form) if form in tables.NAME_FORMS else None)


def read_lang(tree, out, unknown):
    for name, content in tree.items():
        base, form = form_of(name)
        if not isinstance(content, dict) or form is None:
            unknown[name] += 1
        elif base == "Languages":
            for code, text in content.items():
                out["names/languages"][form << 28 | tables.name_number28(code)] = text
        elif base == "Scripts":
            for code, text in content.items():
                out["names/scripts"][form << 28 | tables.script_key(code)] = text
        elif base == "Variants" and form == 0:
            for code, text in content.items():
                out["names/locales"][tables.name_number28(code.upper())] = text
        elif base == "Keys" and form == 0:
            for code, text in content.items():
                out["names/locales"][1 << 28 | tables.name_number28(code)] = text
        elif base == "Types" and form in (0, 1, 3):
            group = {0: 2, 1: 3, 3: 4}[form]
            for key, types in content.items():
                if "%" in key:
                    unknown["Types/" + key.partition("%")[2]] += 1      # "calendar%core": ICU4C's display names do not use it
                    continue
                for code, text in types.items():
                    out["names/locales"][group << 28 | tables.name_number28(key + "/" + code)] = text
        elif base == "localeDisplayPattern":
            for item, part in enumerate(("pattern", "separator", "keyTypePattern")):
                if part in content:
                    out["names/locales"][5 << 28 | item] = content[part]
        else:
            unknown[name] += 1


def read_region(tree, out, unknown):
    for name, content in tree.items():
        base, form = form_of(name)
        if base == "Countries" and form is not None and isinstance(content, dict):
            # ICU4C has a short name for 2 regions that is the same as the plain name: known, see known-differences.md.
            for code, text in content.items():
                out["names/regions"][form << 11 | tables.region_key(code)] = text
        else:
            unknown[name] += 1


def read_transforms(text, out):
    block = re.search(r"\n    contextTransforms\{(.*?)\n    \}", text, re.S)
    if block:
        for usage, menu, alone in re.findall(r"([\w-]+):intvector\{\s*(\d+),\s*(\d+),?\s*\}", block.group(1)):
            if usage in USAGES:
                # ICU4C has 2 flags for each usage. A locale that turns a transform of its parent off has 0 there.
                for place, flag in ((0, menu), (1, alone)):
                    kind, key = kind_display_names.transform_key(usage, place)
                    out[kind][key] = "titlecase-firstword" if flag == "1" else "no-change"


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    full = tables.read_pack(sys.argv[1])
    parents = full.locales.parents
    kinds = ["names/languages", "names/scripts", "names/regions", "names/locales"]
    theirs = {locale: {kind: {} for kind in kinds} for locale in parents}
    unknown = collections.Counter()
    for folder, reader in (("lang", read_lang), ("region", read_region)):
        for name in sorted(os.listdir(os.path.join(sys.argv[2], folder))):
            locale = cldr.locale_of_file(name[:-4])
            if name.endswith(".txt") and locale in parents:
                _, tree = parse(open(os.path.join(sys.argv[2], folder, name), encoding="utf-8").read())
                if isinstance(tree, dict):
                    reader(tree, theirs[locale], unknown)
    for name in sorted(os.listdir(os.path.join(sys.argv[2], "locales"))):
        locale = cldr.locale_of_file(name[:-4])
        if name.endswith(".txt") and locale in parents:
            read_transforms(open(os.path.join(sys.argv[2], "locales", name), encoding="utf-8").read(), theirs[locale])
    print("the name data of ICU4C. Parts that are not compared: %s" % dict(unknown))
    for kind in kinds:
        ours = full.tables[kind].entries
        caches = ({}, {})

        def resolved(entries_of, locale, cache):
            if locale not in cache:
                parent = parents[locale]
                base = dict(resolved(entries_of, parent, cache)) if parent else {}
                base.update(entries_of(locale))
                cache[locale] = base
            return cache[locale]

        same = 0
        counts, by_locale, examples = collections.Counter(), collections.Counter(), []
        for locale in sorted(parents):
            # Not in the name files of ICU4C: the old codes of languages (form 15 of names/languages).
            a = {key: text for key, text in resolved(lambda one: ours.get(one, {}), locale, caches[0]).items()
                 if not (kind == "names/languages" and key >> 28 == 15) and not (kind == "names/locales" and key >> 28 in (7, 8, 9, 10))}
            b = resolved(lambda one: theirs[one][kind], locale, caches[1])
            for key in set(a) | set(b):
                # No transform is the same as the transform "no-change".
                if a.get(key) == b.get(key) or (key in TRANSFORMS[kind] and {a.get(key), b.get(key)} == {None, "no-change"}):
                    same += 1
                else:
                    counts["only ours" if key not in b else "only ICU4C" if key not in a else "another text"] += 1
                    by_locale[locale] += 1
                    if len(examples) < show:
                        examples.append("    %s %s %#x: ours %r, ICU4C %r" % (locale, kind, key, a.get(key), b.get(key)))
        different = sum(counts.values())
        print("%s: compared %d values. The same: %d. Different: %d %s" % (kind, same + different, same, different, dict(counts) if counts else ""))
        if by_locale:
            print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(20))))
        for line in examples:
            print(line)


main()

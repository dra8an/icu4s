"""Compares the kind dates/relative of the pack with the `fields` resources of ICU4C's locale files
(icu4c/source/data/locales/*.txt): for each locale and each key, the value that the locale and its parents give.

    python3 relative_dates_icu_data.py <Data/full.pack> <icu4c/source/data/locales> [--show n]
"""
import collections
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cldr  # noqa: E402
from icu_resource import parse  # noqa: E402
import kind_relative_dates as kind  # noqa: E402
import tables  # noqa: E402


def keys_of(fields, unknown):
    """The entries of the fields resource of one file of ICU as keys of the kind."""
    out = {}
    for top, content in fields.items():
        if top.endswith(":alias"):
            continue        # root: narrow is short, short is long
        name, _, width_name = top.partition("-")
        if name not in kind.FIELDS or width_name not in kind.WIDTHS or not isinstance(content, dict):
            unknown[top] += 1
            continue
        width = kind.WIDTHS[width_name]
        for part, value in content.items():
            if part == "dn":
                out[kind.key(name, width, kind.NAME)] = value
            elif part == "relative":
                for offset, text in value.items():
                    out[kind.key(name, width, kind.RELATIVE_ZERO + int(offset))] = text
            elif part == "relativeTime":
                for direction, forms in value.items():
                    base = kind.FUTURE if direction == "future" else kind.PAST
                    for plural, text in forms.items():
                        out[kind.key(name, width, base + kind.PLURALS[plural])] = text
            elif part == "relativePeriod":
                out[kind.key(name, width, kind.PERIOD)] = value
            else:
                unknown[part] += 1
    return out


def describe(key):
    return "%s width %d item %d" % (kind.FIELDS[(key >> 16) - 1], key >> 8 & 255, key & 255)


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    full = tables.read_pack(sys.argv[1])
    ours = full.tables["dates/relative"].entries
    parents = full.locales.parents
    theirs, unknown = {}, collections.Counter()
    for name in sorted(os.listdir(sys.argv[2])):
        if not name.endswith(".txt"):
            continue
        locale = cldr.locale_of_file(name[:-4])
        if locale not in parents:
            continue
        _, tree = parse(open(os.path.join(sys.argv[2], name), encoding="utf-8").read())
        if isinstance(tree, dict) and isinstance(tree.get("fields"), dict):
            theirs[locale] = keys_of(tree["fields"], unknown)

    def resolved(entries, locale, cache):
        if locale not in cache:
            parent = parents[locale]
            base = dict(resolved(entries, parent, cache)) if parent else {}
            base.update(entries.get(locale, {}))
            cache[locale] = base
        return cache[locale]
    ours_cache, theirs_cache = {}, {}

    def effective(chain, key):
        """A value as ICU4C finds it: the locale chain, then root's width aliases (narrow is short, short is
        long); a plural form that no width has is the form "other", from the width asked for."""
        field, width, item = key >> 16, key >> 8 & 255, key & 255
        for w in range(width, -1, -1):
            value = chain.get(field << 16 | w << 8 | item)
            if value is not None:
                return value
        # A plural form that no width has: the form "other", from the width asked for
        # (RelativeDateTimeCacheData::getRelativeDateTimeUnitFormatter).
        base = kind.FUTURE if kind.FUTURE <= item < kind.FUTURE + 6 else kind.PAST if kind.PAST <= item < kind.PAST + 6 else None
        if base is not None and item != base + kind.PLURALS["other"]:
            return effective(chain, field << 16 | width << 8 | base + kind.PLURALS["other"])
        return None
    compared = different = 0
    by_locale, by_form, examples = collections.Counter(), collections.Counter(), []
    for locale in sorted(parents):
        chain_a, chain_b = resolved(ours, locale, ours_cache), resolved(theirs, locale, theirs_cache)
        # The names of the weekdays are not in ICU4C's fields (it takes them from its date names).
        chain_a = {key: value for key, value in chain_a.items() if key & 255 not in (kind.WEEKDAY_NAME, kind.DATE_TIME)}
        keys = set(chain_a) | set(chain_b)
        a = {key: effective(chain_a, key) for key in keys}
        b = {key: effective(chain_b, key) for key in keys}
        for key in keys:
            compared += 1
            if a.get(key) != b.get(key):
                different += 1
                by_locale[locale] += 1
                by_form["only ours" if key not in b else "only ICU4C" if key not in a else "another text"] += 1
                if len(examples) < show:
                    examples.append("    %s %s: ours %r, ICU4C %r" % (locale, describe(key), a.get(key), b.get(key)))
    print("the fields of ICU4C: %d files. Parts that are not compared: %s" % (len(theirs), dict(unknown)))
    print("compared: %d values (locales: %d). The same: %d. Different: %d %s" % (compared, len(parents), compared - different, different, dict(by_form)))
    if by_locale:
        print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(30))))
    for line in examples:
        print(line)


main()

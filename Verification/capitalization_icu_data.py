"""Compares the capitalization value of the kind dates/names (calendar 0, set 0, item 5) with the contextTransforms of
ICU4C's locale files (icu4c/source/data/locales/*.txt): which locales have a table, and for each usage type that the
date formats read, the 2 flags (a list or menu, alone).

    python3 capitalization_icu_data.py <Data/full.pack> <icu4c/source/data/locales>
"""
import os
import re
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import tables  # noqa: E402


def main():
    full = tables.read_pack(sys.argv[1])
    ours = {locale: entries[tables.CAPITALIZATION_KEY] for locale, entries in full.tables["dates/names"].entries.items()
            if tables.CAPITALIZATION_KEY in entries}
    ours = {locale: text.decode("utf-8") if isinstance(text, bytes) else text for locale, text in ours.items()}
    relative = {locale: entries[tables.RELATIVE_CAPITALIZATION_KEY] for locale, entries in full.tables["dates/names"].entries.items()
                if tables.RELATIVE_CAPITALIZATION_KEY in entries}
    relative = {locale: text.decode("utf-8") if isinstance(text, bytes) else text for locale, text in relative.items()}
    theirs, theirs_relative = {}, {}
    for name in os.listdir(sys.argv[2]):
        text = open(os.path.join(sys.argv[2], name), encoding="utf-8").read()
        if "contextTransforms{" not in text:
            continue
        block = text[text.index("contextTransforms{"):]
        block = block[:block.index("\n    }")]
        flags = {usage: int(a) | int(b) << 1 for usage, a, b in re.findall(r"([\w-]+):intvector\{\s*(\d),\s*(\d),?\s*\}", block)}
        locale = name[:-4].replace("_", "-")
        locale = "und" if locale == "root" else locale
        theirs[locale] = "".join(str(flags.get(usage, 0)) for usage in tables.CAPITALIZATION_USAGES)
        if "relative" in flags:
            theirs_relative[locale] = str(flags["relative"])
    compared = different = 0
    for locale in sorted(set(ours) | set(theirs)):
        compared += 1
        if ours.get(locale) != theirs.get(locale):
            different += 1
            print("    %s: ours %s, ICU4C %s" % (locale, ours.get(locale), theirs.get(locale)))
    print("locales with a table: %d. The same: %d. Different: %d" % (compared, compared - different, different))
    compared = different = 0
    for locale in sorted(set(relative) | set(theirs_relative)):
        compared += 1
        if relative.get(locale) != theirs_relative.get(locale):
            different += 1
            print("    relative %s: ours %s, ICU4C %s" % (locale, relative.get(locale), theirs_relative.get(locale)))
    print("locales with the usage relative: %d. The same: %d. Different: %d" % (compared, compared - different, different))


main()

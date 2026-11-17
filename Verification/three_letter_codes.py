"""Compares the codes of 3 letters that the pack has (the kind names/locales, groups 9 and 10 of root: "eng" is
"en", "USA" is "US"; from CLDR's aliases) with the 2 lists in ICU4C's code (common/uloc.cpp: LANGUAGES_3 and
COUNTRIES_3), which ICU4C uses when it reads a locale identifier.

    python3 three_letter_codes.py <Data/full.pack> <icu4c/source/common/uloc.cpp>
"""
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import tables  # noqa: E402


def icu_list(source, short, long):
    """A code of 3 letters and its code of 2 letters: the first place of the code in the list counts."""
    def array(name):
        body = re.search(r"constexpr const char\* %s\[\] = \{(.*?)\n\};" % name, source, re.S).group(1)
        body = re.sub(r"//.*", "", re.sub(r"/\*.*?\*/", "", body, flags=re.S))
        return [a for a, b in re.findall(r'"([^"]*)"|(\bnullptr\b)', body)]
    out = {}
    for two, three in zip(array(short), array(long)):
        if not three:
            break
        out.setdefault(three, two)
    return {three: two for three, two in out.items() if three != two}


def main():
    full = tables.read_pack(sys.argv[1])
    root = full.tables["names/locales"].entries["und"]
    source = open(sys.argv[2], encoding="utf-8").read()
    for group, name, lists in ((9, "languages", ("LANGUAGES", "LANGUAGES_3")), (10, "regions", ("COUNTRIES", "COUNTRIES_3"))):
        theirs = icu_list(source, *lists)
        codes = set(theirs)
        # A code of the pack is found by its number: every code of 3 letters is tried.
        letters = "abcdefghijklmnopqrstuvwxyz" if group == 9 else "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        ours = {}
        for a in letters:
            for b in letters:
                for c in letters:
                    key = group << 28 | tables.name_number28(a + b + c)
                    if key in root:
                        ours[a + b + c] = root[key]
        codes |= set(ours)
        different = sorted(code for code in codes if ours.get(code) != theirs.get(code))
        print("codes of 3 letters, %s: ICU4C %d, the pack %d. The same: %d. Different: %d" % (
            name, len(theirs), len(ours), len(codes) - len(different), len(different)))
        if different:
            print("    only ICU4C: %s" % " ".join("%s=%s" % (code, theirs[code]) for code in different if code not in ours))
            print("    only the pack: %s" % " ".join("%s=%s" % (code, ours[code]) for code in different if code not in theirs))
            print("    another code: %s" % " ".join("%s=%s/%s" % (code, ours[code], theirs[code]) for code in different if code in ours and code in theirs))


main()

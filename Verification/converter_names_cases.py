"""Writes the names for the comparison of converter names with ICU4C (Verification/oracle/icu_converter_names.cpp
and "icu4s-verify converter-names"): every name of ICU4C's list (convrtrs.txt), and forms of them that ICU4C
takes as the same or not (other case, other punctuation, zeros before a number, "x-" before it), and names that
no converter has.

    python3 converter_names_cases.py <convrtrs.txt> > names.txt
"""
import os
import random
import re
import sys


def main():
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261118)
    names = []
    for line in open(sys.argv[1], encoding="utf-8"):
        line = line.split("#")[0]
        if not line.strip() or line.strip().startswith("{"):
            continue
        names += re.findall(r"[^\s{}]+", re.sub(r"\{[^}]*\}", " ", line))
    out = ["*standards", "*all", "", "no-such-converter", "x-", "x-utf-8", "X-UTF-8", "x-x-utf-8", "utf-8,version=1", "a" * 59, "a" * 60, "utf8" + "-" * 60,
           "UTR22", "IANA", "*", "-", "0", "00", "8", "utf-08", "utf-008", "utf-80", "ibm-0850", "ibm-850-0", "IBM 850", "ibm\t850"]
    for name in dict.fromkeys(names):
        out.append(name)
        variants = [name.upper(), name.lower(), name.replace("-", "_"), name.replace("-", ""), "x-" + name, re.sub(r"(\d+)", r"0\1", name),
                    re.sub(r"[-_]", " ", name), name + "-", name[:-1]]
        out += [variants[i] for i in sorted(rng.sample(range(len(variants)), 3))]
    # Opening a converter by a name, with options.
    options = ["", ",version=1", ",version=2", ",version=3", ",version=", ",version=x", ",locale=ja", ",locale=de", ",swaplfnl", ",nosuch",
               ",nosuch,version=1", ",locale=ja,version=1"]
    opened = ["*open " + name for name in dict.fromkeys(names)]
    opened += ["*open " + name + option for name in ["UTF-8", "utf-16", "UTF-16BE", "UTF-16LE", "UTF-32", "UTF-7", "SCSU", "scsu", "BOCU-1",
                                                     "UnicodeBig", "windows-1252", "ibm-1047", "ibm-1047-s390", "gb18030"] for option in options]
    out += opened + ["*open ", "*open x-utf-8", "*open no-such", "*open " + "a" * 59, "*open " + "a" * 60]
    # Names that are not in the list but are ICU4C's names of algorithmic converters, compared as names are.
    out += ["*open " + n for n in ["iscii", "ISCII", "iscii,version=3", "utf16platformendian", "UTF32_OppositeEndian", "lmbcs1", "LMBCS-16",
                                   "lmbcs7", "hz", "iso2022", "iso2022,locale=ja", "x11compoundtext", "u-t-f-8", "usascii", "imap mailbox name",
                                   "bocu1", "cesu8", "scsu", "utf7", "iso_8859_1", "utf16,version=1"]]
    print("\n".join(dict.fromkeys(out)))


main()

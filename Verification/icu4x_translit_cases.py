"""Writes Tests/Golden/icu4x-translit-fixtures.tsv: CLDR's transliteration test cases that ICU4X carries
(components/experimental/tests/transliterate/data/fixtures), each with the ICU identifier of its -t- locale.
A line: identifier, input, expected. ICU4C 80 gives the same 1,919 texts (checked 2026-11-25).

    python3 -I -B Verification/icu4x_translit_cases.py [<icu4x folder>] > Tests/Golden/icu4x-translit-fixtures.tsv
"""
import os, sys

IDS = {"de-t-de-d0-ascii": "de-ASCII", "el-Latn-t-el-m0-bgn": "Greek-Latin/BGN", "und-Arab-t-und-beng": "Bengali-Arabic",
       "und-t-d0-publish": "Any-Publishing", "und-t-s0-publish": "Publishing-Any", "und-t-und-latn-d0-ascii": "Latin-ASCII"}
root = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Projects/dra8an/icu4x")
folder = os.path.join(root, "components/experimental/tests/transliterate/data/fixtures")
for name, identifier in IDS.items():
    for line in open(os.path.join(folder, name + ".txt"), encoding="utf-8").read().splitlines():
        if line and not line.startswith("#"):
            source, expected = line.split("\t", 1)
            print("\t".join([identifier, source, expected]))

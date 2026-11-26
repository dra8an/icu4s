"""Writes the cases for the comparison of ucnv_convert with ICU4C (Verification/oracle/icu_convert_between.cpp and
"icu4s-verify convert-between"): inputs of the getNextUChar cases, each to two target charsets, with a fixed seed.

    python3 convert_between_cases.py <next-uchar cases> > cases.txt
"""
import os
import random
import sys

rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 7)
lines = [line.rstrip("\n").split("\t") for line in open(sys.argv[1], encoding="utf-8")]
targets = ["UTF-8", "UTF-16LE", "ibm-1252_P100-2000", "ibm-943_P15A-2003", "ISO_2022,locale=ja,version=0", "gb18030-2022", "ibm-930_P120-1999",
           "US-ASCII", "SCSU", "HZ"]
for fields in rng.sample(lines, min(6000, len(lines))):
    for target in rng.sample(targets, 2):
        print("%s\t%s\t%s" % (target, fields[0], fields[2]))

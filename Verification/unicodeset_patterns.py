"""The patterns of the comparison of UnicodeSet with ICU4C (Scripts/verify-icu4c.sh unicodeset): the hand-written list
Verification/unicodeset-patterns.txt, then a pattern for every name of every property (binary: "[:name:]", "\\P{name}",
"[:name=No:]"), every value of every enumerated property ("[:prop=value:]", "\\p{prop=value}"), every general category
mask, and every script as Script and as Script_Extensions, from work/icu-properties/properties.txt.

    python3 -I -B Verification/unicodeset_patterns.py > work/verify/unicodeset-patterns.txt
"""
import sys

print(open("Verification/unicodeset-patterns.txt", encoding="utf-8").read(), end="")
binary, ints = {}, {}
values = {}
for line in open("work/icu-properties/properties.txt", encoding="utf-8"):
    f = line.rstrip("\n").split("\t")
    if f[0] == "binary":
        binary[int(f[1])] = [n for n in f[2].split("|") if n]
    elif f[0] in ("int", "mask"):
        ints[int(f[1])] = [n for n in f[2].split("|") if n]
    elif f[0] == "value":
        values.setdefault(int(f[1]), []).append([n for n in f[3].split("|") if n])
for number, names in binary.items():
    for name in names:
        print("[:%s:]" % name)
    print("\\P{%s}" % names[-1])
    print("[:%s=No:]" % names[0])
for number, names in ints.items():
    for value_names in values.get(number, []):
        for value in value_names:
            print("[:%s=%s:]" % (names[0], value))
        if value_names:
            print("\\p{%s=%s}" % (names[-1], value_names[-1]))
for value_names in values.get(0x2000, []):
    for value in value_names:
        print("[:%s:]" % value)
for value_names in values.get(0x100A, []):
    if value_names:
        print("[:%s:]" % value_names[0])
        print("[:scx=%s:]" % value_names[-1])

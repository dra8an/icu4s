"""CLDR's person name tests (common/testData/personNameTest of CLDR 49, the release of the data) as one compact file for
the tests of the module PersonNames (overnight T9). For each name a line
    N TAB <file locale> TAB <fields: key=value, separated by U+001F>
then for each expected result of it a line
    R TAB <expected> TAB <parameters>
where each parameter is 4 letters: the order (g givenFirst, s surnameFirst, o sorting), the length (l long, m medium,
s short), the usage (r referring, a addressing, m monogram), the formality (f formal, i informal).

    git -C <cldr> archive release-49 common/testData/personNameTest | tar -x -C <folder>
    python3 -I -B person_name_cases.py <folder>/common/testData/personNameTest > ../Tests/Golden/person-names.tsv
"""
import os
import sys

folder = sys.argv[1]
for name in sorted(os.listdir(folder)):
    if not name.endswith(".txt") or name.startswith("_"):
        continue
    locale = name[:-4]
    fields, expected, parameters = [], None, []

    printed = [False]
    CODES = {"givenFirst": "g", "surnameFirst": "s", "sorting": "o", "long": "l", "medium": "m", "short": "s",
             "referring": "r", "addressing": "a", "monogram": "m", "formal": "f", "informal": "i"}

    def flush():
        if expected is not None and parameters:
            if not printed[0]:
                print("N\t%s\t%s" % (locale, "\x1f".join(fields)))
                printed[0] = True
            print("R\t%s\t%s" % (expected, "".join(parameters)))

    for line in open(os.path.join(folder, name), encoding="utf-8"):
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            continue
        parts = [part.strip() for part in line.split(";")]
        if parts[0] == "name":
            fields.append("%s=%s" % (parts[1], parts[2]))
        elif parts[0] == "expectedResult":
            flush()
            expected, parameters = parts[1], []
        elif parts[0] == "parameters":
            parameters.append("".join(CODES[part] for part in parts[1:5]))
        elif parts[0] == "endName":
            flush()
            fields, expected, parameters = [], None, []
            printed[0] = False
    flush()

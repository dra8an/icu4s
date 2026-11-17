"""The data tables of ICU4C's date format test (icu4c/source/test/intltest/dtfmttst.cpp), as lines.

    python3 dtfmttst_tables.py <dtfmttst.cpp>

The tests that give their cases to the helpers `expect` and `expectFormat`: a table of patterns, dates and
expected texts. Each line of the output is one case that formats a date: the test, the locale, the pattern
that the date is written in, the pattern of the case, the date, the expected text.
The half of a case that parses a text is not taken.
"""
import re
import sys


def c_strings(body):
    """The items of a C array of strings: a text for each literal (2 literals side by side are one), None for nullptr."""
    items = []
    for token in re.finditer(r'((?:"(?:[^"\\]|\\.)*"\s*)+)|\b(nullptr|NULL)\b', re.sub(r"//[^\n]*", "", body)):
        if token.group(2):
            items.append(None)
            continue
        text = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', token.group(1)))
        text = re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)) if m.group(1) not in "ux" else m.group(0), text)
        # The test itself turns "\uXXXX" in a text into the character.
        text = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), text)
        items.append(text)
    return items


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    functions = re.split(r"^void DateFormatTest::(\w+)\(", source, flags=re.M)
    for name, body in zip(functions[1::2], functions[2::2]):
        arrays = {match.group(1): c_strings(match.group(2))
                  for match in re.finditer(r"const char\s*\*\s*(\w+)\[\]\s*=\s*\{(.*?)\n\s*\};", body, re.S)}
        locales = dict(re.findall(r'Locale (\w+)\("([^"]*)"\);', body))
        for call in re.finditer(r"^\s*(expect|expectFormat)\((\w+),[^,]+,\s*(.*?)\);", body, re.M):
            helper, array, locale = call.groups()
            match = re.fullmatch(r'Locale\("(\w*)"(?:,\s*"(\w*)")?(?:,\s*"(\w*)")?\)', locale)
            if match:
                locale = "_".join(part for part in match.groups() if part)
            elif locale in locales:
                locale = locales[locale]
            else:
                sys.exit("%s: a locale that the script does not read: %s" % (name, locale))
            data = arrays[array]
            reference, at, pattern = data[0], 1, None
            while at < len(data):
                pattern = data[at] if data[at] is not None else pattern
                if helper == "expectFormat":
                    date, text, at = data[at + 1], data[at + 2], at + 3
                else:
                    control = data[at + 1]
                    if control == "fp":
                        date, text, at = data[at + 2], data[at + 3], at + 5
                    elif control == "pf":
                        date, text, at = data[at + 3], data[at + 4], at + 5
                    elif control == "F":
                        date, text, at = data[at + 2], data[at + 3], at + 4
                    else:
                        sys.exit("%s: a control that the script does not know: %s" % (name, control))
                print("\t".join([name, locale, reference, pattern, date, text]))


main()

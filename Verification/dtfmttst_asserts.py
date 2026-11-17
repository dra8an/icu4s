"""The cases of some tests of ICU4C's date format test (dtfmttst.cpp) that are a list of statements:

    sdf.applyPattern(UnicodeString("hh:mm:ss bbb"));
    assertEquals("hh:mm:ss bbb | 00:00:00", "12:00:00 AM", sdf.format(k000000, out.remove()));

    python3 dtfmttst_asserts.py <dtfmttst.cpp> <test> ...

Each line of the output: the test, the locale, the pattern, the milliseconds, the expected text.
The zone of these tests is GMT. The locale is "en_US", the locale of ICU4C's tests, until a statement gives another.
"""
import re
import sys

LOCALES = {"Locale::getGermany()": "de_DE", "Locale::getGerman()": "de", "Locale::getEnglish()": "en"}


def text_of(literal):
    """The text of a C string in the source, or of UnicodeString("...").unescape()."""
    unescape = ".unescape()" in literal
    body = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', literal))
    body = re.sub(r"\\(.)", lambda m: m.group(0) if m.group(1) in "ux" else m.group(1), body)
    if unescape or 'u"' in literal:
        body = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), body)
    return body


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    functions = re.split(r"^void DateFormatTest::(\w+)\(", source, flags=re.M)
    bodies = dict(zip(functions[1::2], functions[2::2]))
    for name in sys.argv[2:]:
        body = re.sub(r"^\s*//.*$", "", bodies[name], flags=re.M)
        constants = {m.group(1): m.group(2) for m in re.finditer(r"UDate (k\w+) = (\d+)\.0;", body)}
        locale, pattern = "en_US", None
        for statement in re.finditer(r"[^;{}]+;", body):
            text = " ".join(statement.group(0).split())
            made = re.search(r'(?:SimpleDateFormat sdf\(|sdf = SimpleDateFormat\()UnicodeString\(("(?:[^"\\]|\\.)*")?\), (?:(.+), )?errorCode\)', text)
            if made:
                if made.group(1):
                    pattern = text_of(made.group(1))
                given = made.group(2)
                if given is None:
                    locale = "en_US"
                elif given in LOCALES:
                    locale = LOCALES[given]
                else:
                    locale = re.fullmatch(r'Locale\("([^"]*)"\)', given).group(1) or "root"
                continue
            applied = re.search(r'sdf\.applyPattern\(UnicodeString\(("(?:[^"\\]|\\.)*")\)\)', text)
            if applied:
                pattern = text_of(applied.group(1))
                continue
            check = re.search(r'assertEquals\("(?:[^"\\]|\\.)*", (.+), sdf\.format\((k\w+), out\.remove\(\)\)\)', text)
            if check:
                print("\t".join([name, locale, pattern, constants[check.group(2)], text_of(check.group(1))]))
            elif "assertEquals" in text:
                sys.exit("%s: a check that the script does not read: %s" % (name, text))


main()

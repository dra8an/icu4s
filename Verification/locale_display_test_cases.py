"""Takes the cases of ICU4C's display name tests out of their C and C++ files, for their port to Swift
(Tests/LibraryTests/ICU4CLocaleDisplayNamesTests.swift): the tables of intltest/loctest.cpp (TestDisplayNames),
cintltst/cloctst.c (TestDisplayNames, TestDisplayNameBrackets, TestDisplayKeywords, TestDisplayKeywordValues,
TestDisplayName) and intltest/locnmtst.cpp (TestUldnDisplayContext).

    python3 locale_display_test_cases.py <icu4c/source/test> > Tests/Golden/locale-display-tests.tsv

A line: the test, the display locale, the function, its argument, the expected text. The functions:
uname, ulanguage, uscript, ucountry, uvariant (uloc_getDisplayName and its parts), ukeyword, "uvalue <keyword>",
region and locale (LocaleDisplayNames), "locale <dialect> <capitalization> <length>" (with settings),
"same <old identifier>" (the old identifier has the names of the argument).
"""
import os
import re
import sys


def unescape(text):
    """The text of a C string that the tests give to u_unescape: "\\\\u00E9" is one character."""
    text = re.sub(r"\\\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), text)
    return re.sub(r"\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), text)


def without_comments(text):
    return re.sub(r"//[^\n]*", "", re.sub(r"/\*.*?\*/", "", text, flags=re.S))


def block(source, start):
    """The text between the braces that follow `start`."""
    at = source.index(start)
    open_at = source.index("{", at + len(start) - 1 if start.endswith("{") else at)
    depth, index = 0, open_at
    while True:
        if source[index] == '"':
            index = re.compile(r'"(?:[^"\\]|\\.)*"').match(source, index).end()
            continue
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return source[open_at + 1:index]
        index += 1


def rows(text):
    """The rows of a table of C strings; strings side by side are one string."""
    result, depth, index, row, last_was_string = [], 0, 0, None, False
    text = without_comments(text)
    while index < len(text):
        character = text[index]
        if character == '"':
            match = re.compile(r'"((?:[^"\\]|\\.)*)"').match(text, index)
            if last_was_string:
                row[-1] += match.group(1)
            else:
                row.append(match.group(1))
            last_was_string = True
            index = match.end()
            continue
        if character == "{":
            depth += 1
            row = []
        elif character == "}":
            depth -= 1
            result.append(row)
        elif character == ",":
            last_was_string = False
        elif not character.isspace():
            last_was_string = False
        index += 1
    return result


def characters(text):
    """ "{0x0057, 0x00e4, 0x0000}" as a text."""
    codes = [int(code, 16) for code in re.findall(r"0x([0-9a-fA-F]+)", text)]
    return "".join(chr(code) for code in codes if code)


def main():
    folder = sys.argv[1]
    out = []

    def add(test, display, function, argument, expected):
        out.append("\t".join([test, display, function, argument, expected]))

    # loctest.cpp and cloctst.c: a table with a column for each locale. Row 4: the identifier. From row 8: for
    # English, French, Catalan and Greek, the names of the language, the script, the region, the variant, the locale.
    # A name that is empty in a language is the English one.
    for name, path, table in (("loctest.cpp TestDisplayNames", "intltest/loctest.cpp", "rawData[33][8] = {"),
                              ("cloctst.c TestDisplayNames", "cintltst/cloctst.c", "rawData2[LOCALE_INFO_SIZE][LOCALE_SIZE] = {")):
        source = open(os.path.join(folder, path), encoding="utf-8").read()
        data = rows(block(source, table))
        for display, first in (("en_US", 8), ("fr_FR", 13), ("ca_ES", 18), ("el_GR", 23)):
            for column, identifier in enumerate(data[4]):
                for offset, function in enumerate(("ulanguage", "uscript", "ucountry", "uvariant", "uname")):
                    row = data[first + offset]
                    expected = row[column] if column < len(row) else ""
                    add(name, display, function, identifier, unescape(expected or data[8 + offset][column]))

    source = open(os.path.join(folder, "cintltst/cloctst.c"), encoding="utf-8").read()
    # TestDisplayNames: a locale with 2 keywords in 4 locales, and a pattern that is not the default one.
    body = source[source.index("static void TestDisplayNames(void)"):source.index("static void TestGetDisplayScriptPreFlighting21160")]
    identifier = re.search(r'aLocale = "([^"]+)"', body).group(1)
    displays = rows("{" + block(body, "testL[] = {") + "}")[0]
    expected = rows("{" + block(body, "expect[] = {") + "}")[0]
    for display, text in zip(displays, expected):
        add("cloctst.c TestDisplayNames", display, "uname", identifier, unescape(text))
    chars = re.search(r"expectedChars =\s*((?:\"[^\"]*\"\s*)+);", body).group(1)
    add("cloctst.c TestDisplayNames", re.search(r'displayLocale="([^"]+)"', body).group(1), "uname", re.search(r'locale="([^"]+)"', body).group(1),
        unescape("".join(re.findall(r'"([^"]*)"', chars))))

    # TestDisplayNameBrackets: the name of a region with brackets, alone and in the name of a locale.
    for display, region, identifier, region_name, locale_name in [row for row in rows(block(source, "displayNameBracketsItems[] = {")) if len(row) == 5]:
        add("cloctst.c TestDisplayNameBrackets", display, "ucountry", identifier, unescape(region_name))
        add("cloctst.c TestDisplayNameBrackets", display, "uname", identifier, unescape(locale_name))
        add("cloctst.c TestDisplayNameBrackets", display, "region", region, unescape(region_name))
        add("cloctst.c TestDisplayNameBrackets", display, "locale", identifier, unescape(locale_name))

    # TestDisplayKeywords, TestDisplayKeywordValues: an identifier with one keyword, a display locale, the name.
    for test, function in (("TestDisplayKeywords", "ukeyword"), ("TestDisplayKeywordValues", "uvalue")):
        body = source[source.index("static void %s(void)" % test):]
        cases = block(body, "testCases[] = {")
        for identifier, display, text in re.findall(r'\{\s*"([^"]+)",\s*"([^"]+)",\s*\{([^}]*)\}', without_comments(cases)):
            keyword = identifier.partition("@")[2].partition("=")[0]
            if function == "ukeyword":
                add("cloctst.c " + test, display, function, keyword, characters(text))
            else:
                add("cloctst.c " + test, display, "uvalue " + keyword, identifier, characters(text))
    # TestDisplayKeywordValues: 3 keywords, in the order of the keywords.
    body = source[source.index("static void TestDisplayKeywordValues(void)"):source.index("static void TestGetBaseName(void)")]
    identifier = re.search(r'const char\* localeID = "([^"]+)"', body).group(1)
    display = re.search(r'const char\* displayLocale = "([^"]+)"', body).group(1)
    texts = re.findall(r"\{((?:\s*0x[0-9a-fA-F]+,?)+)\s*\}", block(body, "expected[][50] = {"))
    keywords = sorted(pair.partition("=")[0] for pair in identifier.partition("@")[2].split(";"))
    for keyword, text in zip(keywords, texts):
        add("cloctst.c TestDisplayKeywordValues", display, "uvalue " + keyword, identifier, characters(text))

    # TestDisplayName: an old identifier has the names of the new one.
    for old, new in rows(block(source, "LOCALE_ALIAS[][2] = {")):
        add("cloctst.c TestDisplayName", "*", "same " + old, new, "")

    # locnmtst.cpp, TestUldnDisplayContext: a display locale, 3 settings, an identifier, the name.
    source = open(os.path.join(folder, "intltest/locnmtst.cpp"), encoding="utf-8").read()
    identifiers = dict(re.findall(r'static char (\w+)\[\]\s*= "([^"]+)";', source))
    texts = {name: characters(text) for name, text in re.findall(r"static char16_t (\w+)\[\]\s*= \{([^}]*)\}", source)}
    for display, dialect, capitalization, length, identifier, text in re.findall(
            r'\{ "(\w+)", UDISPCTX_(\w+),\s*UDISPCTX_CAPITALIZATION_FOR_(\w+),\s*UDISPCTX_LENGTH_(\w+),\s*(\w+),\s*(\w+) \}', block(source, "ctxtItems[] = {")):
        add("locnmtst.cpp TestUldnDisplayContext", display, "locale %s %s %s" % (dialect, capitalization, length), identifiers[identifier], texts[text])
    print("\n".join(out))


main()

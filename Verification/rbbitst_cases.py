"""Takes the test texts of ICU4C's test/testdata/rbbitst.txt (run by ICU4C's RBBITest::TestExtended) for the module
Segmentation (Tests/Golden/rbbitst-cases.tsv), as ICU4C's parser reads them: <char>, <word>, <sent>, <line> sections,
<locale x>, <data> blocks with "•", "<>" or "<nnn>" at a boundary, ICU's escapes (\\uhhhh, \\Uhhhhhhhh, \\x{h}, \\xhh,
\\N{name}, \\t and so on, "\\" at the end of a line continues it).

    python3 -I -B Verification/rbbitst_cases.py <icu4c/source> > Tests/Golden/rbbitst-cases.tsv

Each line: the kind (char, word, sent, line), the locale as ICU4C names it, the text as code points in hexadecimal, the
boundaries as offset/status in UTF-16 units (status 0 for "•" and "<>"). Left out: the blocks after <rules> (custom rules)
and <badrules>, <title> and <lineML>.
"""
import os
import re
import sys
import unicodedata

text = open(os.path.join(sys.argv[1], "test", "testdata", "rbbitst.txt"), encoding="utf-8").read()
SIMPLE = {"a": 7, "b": 8, "t": 9, "n": 10, "v": 11, "f": 12, "r": 13, "e": 27}


def utf16_length(code_points):
    return sum(2 if c > 0xFFFF else 1 for c in code_points)


kind, locale, custom = None, "en", False
pending_locale = "en"
i = 0
out = []
while i < len(text):
    if text.startswith("#", i) and (i == 0 or text[i - 1] == "\n"):
        i = text.index("\n", i) + 1 if "\n" in text[i:] else len(text)
        continue
    m = re.match(r"<(char|word|sent|line|title|lineML)>", text[i:])
    if m:
        kind, locale, custom = m.group(1), pending_locale, False
        i += m.end()
        continue
    m = re.match(r"<locale\s+([^>]*)>", text[i:])
    if m:
        pending_locale = m.group(1).strip()
        i += m.end()
        continue
    if text.startswith("<rules>", i) or text.startswith("<badrules>", i):
        custom = True
        end = text.index("</rules>", i) if text.startswith("<rules>", i) else text.index("</badrules>", i)
        i = end + len("</rules>" if text.startswith("<rules>", i) else "</badrules>")
        continue
    if text.startswith("<data>", i):
        i += len("<data>")
        cps, breaks = [], {}
        while not text.startswith("</data>", i):
            c = text[i]
            if c == "•":
                breaks[utf16_length(cps)] = 0
                i += 1
            elif text.startswith("<>", i):
                breaks[utf16_length(cps)] = 0
                i += 2
            elif c == "<":
                end = text.index(">", i)
                value = int("".join(ch for ch in text[i + 1:end] if ch.isdigit()) or "0")
                breaks[utf16_length(cps)] = value
                i = end + 1
            elif text.startswith("\\N{", i):
                end = text.index("}", i)
                cps.append(ord(unicodedata.lookup(text[i + 3:end])))
                i = end + 1
            elif c == "\\":
                n = text[i + 1]
                if n in "\r\n":
                    i += 2 + (1 if text[i + 1:i + 3] == "\r\n" else 0)
                elif n == "u":
                    cps.append(int(text[i + 2:i + 6], 16)); i += 6
                elif n == "U":
                    cps.append(int(text[i + 2:i + 10], 16)); i += 10
                elif n == "x" and text[i + 2] == "{":
                    end = text.index("}", i); cps.append(int(text[i + 3:end], 16)); i = end + 1
                elif n == "x":
                    m = re.match(r"[0-9a-fA-F]{1,2}", text[i + 2:]); cps.append(int(m.group(0), 16)); i += 2 + m.end()
                elif n in SIMPLE:
                    cps.append(SIMPLE[n]); i += 2
                else:
                    cps.append(ord(n)); i += 2
            else:
                cps.append(ord(c))
                i += 1
        i += len("</data>")
        if kind in ("char", "word", "sent", "line") and not custom:
            out.append("\t".join([kind, locale, " ".join("%X" % c for c in cps), " ".join("%d/%d" % (k, v) for k, v in sorted(breaks.items()))]))
        continue
    i += 1
print("\n".join(out))

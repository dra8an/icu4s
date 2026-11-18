"""Takes the round-trip cases out of ICU4C's nucnvtst.c: the calls of its helpers TestConv(in, length, "converter",
lang, bytes, length) and TestToAndFromUChars(in, limit, cnv), with the arrays that they name and the converter that
the function opened before a TestToAndFromUChars.

    python3 c_roundtrip_cases.py <icu4c/source> > Tests/Golden/c-roundtrip-cases.tsv

A line, with tabs: the function, "conv" or "uchars", the converter, the UTF-16 input in hex, and for "conv" the bytes
that must convert to the input (empty for none). A call in a loop over text that the test makes is reported on
standard error and left out.
"""
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c_test_cases import strip_generic, values  # noqa: E402


def main():
    path = os.path.join(sys.argv[1], "test/cintltst/nucnvtst.c")
    text = strip_generic(open(path, encoding="utf-8", errors="replace").read())
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    # Every function, with or without parameters (the helpers' own code is then theirs, and left out).
    functions = [(m.start(), m.group(1)) for m in re.finditer(r"\n(?:static\s+)?void\s*\n?\s*(\w+)\s*\([^;{]*\)\s*\{", text)]
    for call in re.finditer(r"\b(TestConv|TestToAndFromUChars)\s*\((.*?)\)\s*;", text, flags=re.S):
        start = max((p for p, _ in functions if p < call.start()), default=None)
        if start is None:
            continue
        function = [f for p, f in functions if p == start][0]
        if function in ("TestConv", "TestToAndFromUChars"):
            continue
        body = text[start:call.start()]
        # The arguments, split at the commas that are not in a string.
        args = [a.strip() for a in re.findall(r'(?:"[^"]*"|[^,])+', call.group(2))]

        def array(expression):
            name = re.sub(r"\([^)]*\*\s*\)", "", expression).strip()
            found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*;" % re.escape(name), body, flags=re.S))
            return values(found[-1].group(1))
        try:
            if call.group(1) == "TestConv":
                if not args[2].startswith('"'):
                    raise ValueError("a converter that the test makes")
                units = array(args[0])
                expected = [] if args[4] == "NULL" else array(args[4])
                line = [function, "conv", args[2].strip('"'), "".join("%04x" % (u & 0xffff) for u in units), "".join("%02x" % (b & 0xff) for b in expected)]
            else:
                opened = list(re.finditer(r'(?:my_)?ucnv_open\s*\(\s*"([^"]+)"', body))
                units = array(args[0])
                line = [function, "uchars", opened[-1].group(1), "".join("%04x" % (u & 0xffff) for u in units), ""]
            print("\t".join(line))
        except (IndexError, ValueError, AttributeError) as error:
            print("%s: not taken: %s(%s) (%s)" % (function, call.group(1), " ".join(" ".join(args).split())[:80], error), file=sys.stderr)


def loops(text):
    """The functions that make their own round trip of a text `in` (ucnv_fromUnicode, ucnv_toUnicode, and a comparison
    with the text) and call no helper for it: one "uchars" case each."""
    for m in re.finditer(r"\n(?:static\s+)?void\s*\n?\s*(\w+)\s*\(\s*void\s*\)\s*\{", text):
        end = text.find("\n}\n", m.end())
        body = text[m.end():end]
        if "TestToAndFromUChars(" in body or "TestConv(" in body:
            continue
        found = re.search(r"static const uint16_t in\[\]\s*=\s*\{(.*?)\}\s*;", body, flags=re.S)
        opened = re.findall(r'ucnv_open\s*\(\s*"([^"]+)"', body)
        if found and opened and "ucnv_fromUnicode" in body and "ucnv_toUnicode" in body and "*test!=*uSource" in body:
            units = values(found.group(1))
            print("\t".join([m.group(1), "uchars", opened[0], "".join("%04x" % (u & 0xffff) for u in units), ""]))


main()
loops(re.sub(r"/\*.*?\*/", "", strip_generic(open(os.path.join(sys.argv[1], "test/cintltst/nucnvtst.c"), encoding="utf-8", errors="replace").read()), flags=re.S))

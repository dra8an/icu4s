"""Takes the conversion cases out of ICU4C's C tests (test/cintltst): each call of their helpers
testConvertFromU(source, length, expected, length, "codepage", offsets, useFallback) and testConvertToU(...), with the
C arrays that the call names, found before it in its function.

    python3 c_test_cases.py <icu4c/source> <file.c>... > Tests/Golden/c-test-cases.tsv

A line, with tabs: the file and function, "fromUnicode" or "toUnicode", the codepage ("@name": a converter of ICU4C's
test data), the input in hex (UTF-16 code units of 4 digits, or bytes), the expected output in hex, the expected
offsets (commas; empty for none), and 1 to use fallbacks.
Code in "#ifdef U_ENABLE_GENERIC_ISO_2022" is left out, as ICU4C builds without it.
"""
import os
import re
import sys


def strip_generic(text):
    out, skipping, depth = [], False, 0
    for line in text.split("\n"):
        stripped = line.strip()
        if skipping:
            if stripped.startswith("#if"):
                depth += 1
            elif stripped.startswith("#endif"):
                if depth == 0:
                    skipping = False
                else:
                    depth -= 1
            elif stripped.startswith("#else") and depth == 0:
                skipping = False
            continue
        if stripped.startswith("#if") and "U_ENABLE_GENERIC_ISO_2022" in stripped and not stripped.startswith("#ifndef") \
                and "!defined(U_ENABLE_GENERIC_ISO_2022)" not in stripped.replace(" ", ""):
            skipping, depth = True, 0
            continue
        out.append(line)
    return "\n".join(out)


def values(literal):
    literal = re.sub(r"/\*.*?\*/", "", literal, flags=re.S)
    literal = re.sub(r"#if 0.*?#endif", "", literal, flags=re.S)
    # A little-endian platform: the #else part of U_IS_BIG_ENDIAN.
    literal = re.sub(r"#if U_IS_BIG_ENDIAN.*?#else(.*?)#endif", r"\1", literal, flags=re.S)
    literal = re.sub(r"U16_LEAD\(([^)]*)\)", lambda m: str(0xD7C0 + (int(m.group(1), 0) >> 10)), literal)
    literal = re.sub(r"U16_TRAIL\(([^)]*)\)", lambda m: str(0xDC00 | (int(m.group(1), 0) & 0x3FF)), literal)
    literal = re.sub(r"//[^\n]*", "", literal)
    items = []
    for item in literal.split(","):
        item = item.strip()
        if not item:
            continue
        if item.startswith("'"):
            items.append(ord(item[1:-1]))
        else:
            items.append(int(item.rstrip("uUlL"), 0))
    return items


class Call:
    """A call found by balanced_calls: group(1) is the pattern's group, group(2) the text of the arguments."""

    def __init__(self, m, arguments):
        self.m, self.arguments = m, arguments

    def start(self):
        return self.m.start()

    def group(self, n):
        return self.arguments if n == 2 else self.m.group(n)


def balanced_calls(text, pattern):
    """The calls whose start matches `pattern` (up to and with the open parenthesis), with their arguments up to the
    matching close parenthesis."""
    for m in re.finditer(pattern, text):
        depth, i = 1, m.end()
        while i < len(text) and depth:
            depth += {"(": 1, ")": -1}.get(text[i], 0)
            i += 1
        yield Call(m, text[m.end():i - 1])


def main():
    source = sys.argv[1]
    for name in sys.argv[2:]:
        path = os.path.join(source, "test/cintltst", name)
        text = strip_generic(open(path, encoding="utf-8", errors="replace").read())
        functions = [(m.start(), m.group(1)) for m in re.finditer(r"\n(?:static\s+)?(?:void|UBool|ETestConvertResult|int)\s+(\w+)\s*\(", text)]
        for call in balanced_calls(text, r"\btestConvert(FromU|ToU)(?:nicode)?\s*\("):
            args = [a.strip() for a in call.group(2).split(",")]
            if len(args) != 7:
                continue
            # ncnvfbts.c's helpers: (..., codepage, fallback, offsets); the others: (..., codepage, offsets, fallback).
            if args[5] in ("true", "false", "TRUE", "FALSE"):
                args[5], args[6] = args[6], args[5]
            codepages = [args[4].strip('"')] if args[4].startswith('"') else None
            start = max((p for p, _ in functions if p < call.start()), default=0)
            function = [f for p, f in functions if p == start][0] if start else "?"
            body = text[start:call.start()]

            def array(name):
                found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*;" % re.escape(name), body, flags=re.S))
                if not found:
                    # Arrays of the file, before all functions.
                    found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*;" % re.escape(name), text[:call.start()], flags=re.S))
                return values(found[-1].group(1))
            kind = "fromUnicode" if call.group(1) == "FromU" else "toUnicode"
            if codepages is None:
                # A codepage from a list of names, in a loop: "nativeCodePage[i]".
                m = re.fullmatch(r"(\w+)\[\w+\]", args[4])
                found = re.findall(r"\b%s\s*\[\s*\]\s*=\s*\{(.*?)\}\s*;" % re.escape(m.group(1)), body, flags=re.S) if m else []
                if not found:
                    print("%s:%s: not taken: codepage %s" % (name, function, args[4]), file=sys.stderr)
                    continue
                codepages = re.findall(r'"([^"]+)"', re.sub(r"/\*.*?\*/", "", found[-1], flags=re.S))
            try:
                inputs, expected = array(args[0]), array(args[2])
                offsets = [] if args[5] in ("NULL", "0", "nullptr") else array(args[5])
            except (IndexError, ValueError) as error:
                print("%s:%s: not taken: %s (%s)" % (name, function, " ".join(" ".join(args).split())[:120], error), file=sys.stderr)
                continue
            width_in, width_out = (4, 2) if kind == "fromUnicode" else (2, 4)
            for codepage in codepages:
              print("\t".join([name + ":" + function, kind, codepage,
                             "".join("%0*x" % (width_in, v & (0xffff if width_in == 4 else 0xff)) for v in inputs),
                             "".join("%0*x" % (width_out, v & (0xffff if width_out == 4 else 0xff)) for v in expected),
                             ",".join(str(o) for o in offsets[:len(expected)]),
                             "1" if args[6] in ("true", "TRUE", "1") else "0"]))


if __name__ == "__main__":
    main()

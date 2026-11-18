"""Takes the cases out of ICU4C's ncnvtst.c: each call of its helpers convertFromU / convertToU (source, length,
expected, length, "codepage", offsets, doFlush, expected status) and testConvertFromU / testConvertToU (source, length,
expected, length, "codepage", callback, offsets, testReset), with the arrays that they name.

    python3 c_ncnvtst_cases.py <icu4c/source> > Tests/Golden/c-ncnvtst-cases.tsv

A line, with tabs: the function, "single" (convertFromU/ToU) or "sizes" (testConvertFromU/ToU), "fromUnicode" or
"toUnicode", the codepage, the input in hex, the expected output in hex, the expected offsets, and for "single" the
flush flag (1/0) and the expected status ("" for none), for "sizes" the callback (as conversion.txt writes it) and "".
"""
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c_test_cases import strip_generic, values, balanced_calls  # noqa: E402
from c_callback_cases import CALLBACKS, ERRORS  # noqa: E402


def main():
    path = os.path.join(sys.argv[1], "test/cintltst/ncnvtst.c")
    text = re.sub(r"/\*.*?\*/", "", strip_generic(open(path, encoding="utf-8", errors="replace").read()), flags=re.S)
    functions = [(m.start(), m.group(1)) for m in re.finditer(r"\n(?:static\s+)?(?:void|UBool)\s*\n?\s*(\w+)\s*\([^;{]*\)\s*\{", text)]
    for call in balanced_calls(text, r"\b(convertFromU|convertToU|testConvertFromU|testConvertToU)\s*\("):
        start = max((p for p, _ in functions if p < call.start()), default=0)
        function = [f for p, f in functions if p == start][0] if start else "?"
        if function in ("convertFromU", "convertToU", "testConvertFromU", "testConvertToU"):
            continue
        body = text[start:call.start()]
        args = [a.strip() for a in re.findall(r'(?:"(?:[^"\\]|\\.)*"|\([^()]*\)|[^,])+', call.group(2))]

        def array(name):
            name = re.sub(r"\([^)]*\*\s*\)", "", name).strip()
            for scope in (body, text[:call.start()]):
                found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*[;,]" % re.escape(name), scope, flags=re.S))
                if found:
                    return values(found[-1].group(1))
            raise ValueError("no array " + name)
        try:
            helper = call.group(1)
            kind = "fromUnicode" if "FromU" in helper else "toUnicode"
            if not args[4].startswith('"'):
                raise ValueError("codepage " + args[4])
            inputs, expected = array(args[0]), array(args[2])

            def length(expression, values_):
                expression = expression.strip()
                return len(values_) if expression.startswith(("UPRV_LENGTHOF", "sizeof")) else int(expression, 0)
            inputs, expected = inputs[:length(args[1], inputs)], expected[:length(args[3], expected)]
            if helper.startswith("test"):
                offsets = [] if args[6] in ("NULL", "0") else array(args[6])
                last = [CALLBACKS[args[5].rsplit("_", 1)[1]], ""]
                kind_name = "sizes"
            else:
                offsets = [] if args[5] in ("NULL", "0") else array(args[5])
                last = ["1" if args[6] in ("true", "TRUE", "1") else "0", ERRORS[args[7]]]
                kind_name = "single"
            wi, wo = (4, 2) if kind == "fromUnicode" else (2, 4)
            print("\t".join([function, kind_name, kind, args[4].strip('"'),
                             "".join("%0*x" % (wi, v & (0xffff if wi == 4 else 0xff)) for v in inputs),
                             "".join("%0*x" % (wo, v & (0xffff if wo == 4 else 0xff)) for v in expected),
                             ",".join(str(o) for o in offsets[:len(expected)])] + last))
        except (IndexError, ValueError, KeyError) as e:
            print("%s: not taken: %s (%s)" % (function, " ".join(" ".join(args).split())[:110], e), file=sys.stderr)


main()

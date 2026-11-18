"""Takes the ucnv_getNextUChar cases out of ICU4C's nucnvtst.c: each call of its helpers
TestNextUChar(cnv, source, limit, results, message) and TestNextUCharError(cnv, source, limit, expected, message),
with the converter that the function opened before it, and the arrays that the call names.

    python3 c_next_uchar_cases.py <icu4c/source> > Tests/Golden/c-next-uchar-cases.tsv

A line, with tabs: the function, "results" or "error", the converter ("@name": one of ICU4C's test data), 1 (or 0)
if the function set fallbacks before the call and the callback as conversion.txt writes it, the input bytes in hex, then for "results" the expected pairs (bytes read,
code point in hex; -1 bytes: not checked) with commas, and for "error" the expected error.
A call whose arguments the script cannot work out is reported on standard error and left out.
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
    # Code in comments is not run: the calls there are left out (the arrays lose their comments anyway).
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    functions = [(m.start(), m.group(1)) for m in re.finditer(r"\n(?:static\s+)?void\s+(\w+)\s*\(\s*void\s*\)", text)]
    for call in re.finditer(r"\bTestNextUChar(Error)?\s*\(\s*cnv\s*,(.*?)\)\s*;", text, flags=re.S):
        start = max((p for p, _ in functions if p < call.start()), default=None)
        if start is None:
            continue
        function = [f for p, f in functions if p == start][0]
        body = text[start:call.start()]
        args = [a.strip() for a in call.group(2).split(",")]
        try:
            opened = list(re.finditer(r'(?:my_)?ucnv_open\s*\(\s*"([^"]+)"', body))
            converter = opened[-1].group(1)
            fallback = "1" if "ucnv_setFallback(cnv" in body[opened[-1].start():].replace(" ", "") else "0"
            callbacks = re.findall(r"ucnv_setToUCallBack\s*\(\s*cnv\s*,\s*UCNV_TO_U_CALLBACK_(\w+)", body[opened[-1].start():])
            callback = {"SKIP": "0", "STOP": ".", "SUBSTITUTE": "?"}[callbacks[-1]] if callbacks else "?"

            def array(name):
                found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*;" % re.escape(name), body, flags=re.S))
                return values(found[-1].group(1))

            def pointer(expression):
                """An expression of the source or the limit: (array name, offset), or (array, None) for its end."""
                expression = re.sub(r"\(\s*const\s+char\s*\*\s*\)", "", expression).replace(" ", "")
                while expression.startswith("(") and expression.endswith(")"):
                    expression = expression[1:-1]
                m = re.fullmatch(r"(\w+)(?:\+(.+))?", expression)
                name, plus = m.group(1), m.group(2)
                # Its last value before the call: a declaration or an assignment.
                declared = re.findall(r"(?<![\w.>])%s\s*=(?!=)\s*([^,;]+)" % re.escape(name), body)
                if declared:
                    base_name, base_offset = pointer(declared[-1])
                else:
                    base_name, base_offset = name, 0
                if plus is None:
                    return base_name, base_offset
                if plus.startswith("sizeof("):
                    return base_name, None
                return base_name, (base_offset or 0) + int(plus, 0)

            source_name, source_offset = pointer(args[0])
            limit_name, limit_offset = pointer(args[1])
            assert source_name == limit_name, "two arrays"
            data = array(source_name)
            data = data[source_offset:len(data) if limit_offset is None else limit_offset]
            line = [function, "error" if call.group(1) else "results", converter, fallback + callback, "".join("%02x" % (v & 0xff) for v in data)]
            if call.group(1):
                line.append(args[2])
            else:
                pairs = array(args[2])
                line.append(",".join("%d:%x" % (pairs[i], pairs[i + 1] & 0x1fffff) for i in range(0, len(pairs) - 1, 2)))
            print("\t".join(line))
        except (IndexError, ValueError, AttributeError, AssertionError, TypeError) as error:
            print("%s: not taken: %s (%s)" % (function, " ".join(" ".join(args).split())[:100], error), file=sys.stderr)


main()

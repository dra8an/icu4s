"""Takes the cases out of ICU4C's nccbtst.c (the tests of the callbacks): each call of its helpers
testConvertFromUnicode / testConvertToUnicode (source, length, expected, length, "codepage", callback, offsets,
substitution bytes, length) and their forms WithContext (..., context, expected error), with the arrays they name.

    python3 c_callback_cases.py <icu4c/source> > Tests/Golden/c-callback-cases.tsv

A line, with tabs: the function, "fromUnicode" or "toUnicode", the codepage, the callback as conversion.txt writes it
("?" substitute, "0" skip, "." stop, "&" escape, with a letter for the escape style, and "i" for stop on illegal),
the substitution bytes in hex (empty: the converter's), the input in hex, the expected output in hex, the expected
offsets (empty for none), the expected error ("" for none).
"""
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c_test_cases import strip_generic, values  # noqa: E402

CALLBACKS = {"SUBSTITUTE": "?", "SKIP": "0", "STOP": ".", "ESCAPE": "&"}
CONTEXTS = {"NULL": "", "UCNV_ESCAPE_JAVA": "J", "UCNV_ESCAPE_C": "C", "UCNV_ESCAPE_XML_DEC": "D", "UCNV_ESCAPE_XML_HEX": "X",
            "UCNV_ESCAPE_UNICODE": "U", "UCNV_ESCAPE_CSS2": "S", "UCNV_SUB_STOP_ON_ILLEGAL": "i", "UCNV_SKIP_STOP_ON_ILLEGAL": "i"}
ERRORS = {"U_ZERO_ERROR": "", "U_ILLEGAL_CHAR_FOUND": "illegal", "U_INVALID_CHAR_FOUND": "invalid", "U_TRUNCATED_CHAR_FOUND": "truncated",
          "U_ILLEGAL_ESCAPE_SEQUENCE": "illesc", "U_UNSUPPORTED_ESCAPE_SEQUENCE": "unsuppesc",
          # The warning that ucnv_open leaves for an alias of more than one converter, which a helper keeps.
          "U_AMBIGUOUS_ALIAS_WARNING": "ambiguous"}


def c_string(literal):
    """The bytes of a C string literal with \\x escapes."""
    out = bytearray()
    for part in re.findall(r'"((?:[^"\\\\]|\\\\.)*)"', literal):
        i = 0
        while i < len(part):
            if part[i] == "\\\\" and part[i + 1] == "x":
                m = re.match(r"[0-9a-fA-F]{1,2}", part[i + 2:])
                out.append(int(m.group(0), 16))
                i += 2 + len(m.group(0))
            elif part[i] == "\\\\":
                out.append({"0": 0, "n": 10, "r": 13, "t": 9}.get(part[i + 1], ord(part[i + 1])))
                i += 2
            else:
                out.append(ord(part[i]))
                i += 1
    return bytes(out)


def main():
    path = os.path.join(sys.argv[1], "test/cintltst/nccbtst.c")
    text = re.sub(r"/\*.*?\*/", "", strip_generic(open(path, encoding="utf-8", errors="replace").read()), flags=re.S)
    functions = [(m.start(), m.group(1)) for m in re.finditer(r"\n(?:static\s+)?(?:void|UBool)\s*\n?\s*(\w+)\s*\([^;{]*\)\s*\{", text)]
    for call in re.finditer(r"\btestConvert(FromUnicode|ToUnicode)(WithContext)?\s*\((.*?)\)\s*\)", text, flags=re.S):
        start = max((p for p, _ in functions if p < call.start()), default=0)
        function = [f for p, f in functions if p == start][0] if start else "?"
        if function.startswith("testConvert"):
            continue
        body = text[start:call.start()]
        args = [a.strip() for a in re.findall(r'(?:"(?:[^"\\]|\\.)*"|\([^()]*\)|[^,])+', call.group(3))]

        def array(name):
            name = re.sub(r"\([^)]*\*\s*\)", "", name).strip()
            for scope in (body, text[:call.start()]):
                # Also in a list of declarations: "in1[]={ ... }, in2[]={ ... };".
                found = list(re.finditer(r"\b%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*[;,]" % re.escape(name), scope, flags=re.S))
                if found:
                    return values(found[-1].group(1))
            raise ValueError("no array " + name)
        try:
            kind = "fromUnicode" if call.group(1) == "FromUnicode" else "toUnicode"
            callback = CALLBACKS[args[5].rsplit("_", 1)[1]]
            # A context that is a string: its letter ("i" stop on illegal; an escape style, or another letter: ICU4C's).
            context = (CONTEXTS[args[9]] if args[9] in CONTEXTS else args[9].strip('"')) if call.group(2) else ""
            error = ERRORS[args[10]] if call.group(2) else ""
            # The substitution bytes: a string literal or an array.
            if args[7] in ("NULL", "0"):
                sub = b""
            elif args[7].startswith('"'):
                sub = c_string(args[7])[:int(args[8], 0)]
            else:
                sub = bytes(v & 0xff for v in array(args[7]))[:int(args[8], 0)]
            inputs, expected = array(args[0]), array(args[2])
            offsets = [] if args[6] in ("NULL", "0") else array(args[6])[:len(expected)]
            wi, wo = (4, 2) if kind == "fromUnicode" else (2, 4)
            print("\t".join([function, kind, args[4].strip('"'), callback + context, sub.hex(),
                             "".join("%0*x" % (wi, v & (0xffff if wi == 4 else 0xff)) for v in inputs[:int(eval_length(args[1], inputs))]),
                             "".join("%0*x" % (wo, v & (0xffff if wo == 4 else 0xff)) for v in expected[:int(eval_length(args[3], expected))]),
                             ",".join(str(o) for o in offsets), error]))
        except (IndexError, ValueError, KeyError) as e:
            print("%s: not taken: %s (%s)" % (function, " ".join(" ".join(args).split())[:120], e), file=sys.stderr)


def eval_length(expression, array):
    """A length argument: UPRV_LENGTHOF(x) or sizeof(x) is the whole array; a number is itself."""
    expression = expression.strip()
    if expression.startswith(("UPRV_LENGTHOF", "sizeof")):
        return len(array)
    return int(expression, 0)


if __name__ == "__main__":
    main()

"""The patterns of ICU4C's UnicodeSet tests, for the comparison of UnicodeSet's parser with ICU4C 80's (decision 162):
every string literal of test/intltest/usettest.cpp that looks like a pattern (TestParseErrors, TestPropertySet, ...),
one on each line, and 4 nested patterns around ICU4C's limit of 100 levels (TestDeepPattern). Literals with lone
surrogates are left out: no UTF-8 line holds them.

    python3 -I -B Verification/unicodeset_test_patterns.py <icu4c/source>/test/intltest/usettest.cpp
"""
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
out, seen = [], set()
def cdecode(s):
    # C++ escapes of an ordinary literal: \\ \" \' \n \t \uXXXX \UXXXXXXXX \xHH \0.
    r, i = [], 0
    while i < len(s):
        c = s[i]
        if c != "\\": r.append(c); i += 1; continue
        n = s[i+1]
        if n in "\\\"'?": r.append(n); i += 2
        elif n == "n": r.append("\n"); i += 2
        elif n == "t": r.append("\t"); i += 2
        elif n == "u": r.append(chr(int(s[i+2:i+6], 16))); i += 6
        elif n == "U": r.append(chr(int(s[i+2:i+10], 16))); i += 10
        elif n == "x":
            m = re.match(r"[0-9a-fA-F]+", s[i+2:]); r.append(chr(int(m.group(0), 16))); i += 2 + len(m.group(0))
        elif n in "01234567":
            m = re.match(r"[0-7]{1,3}", s[i+1:]); r.append(chr(int(m.group(0), 8))); i += 1 + len(m.group(0))
        else: raise ValueError(s)
    return "".join(r)
for m in re.finditer(r'(?:u8|u|U|L)?R"\((.*?)\)"|(?:u8|u|U|L)?"((?:[^"\\\n]|\\.)*)"', text):
    try:
        s = m.group(1) if m.group(1) is not None else cdecode(m.group(2))
    except Exception:
        continue
    t = s.strip()
    if not t or "\n" in s or "\r" in s: continue
    if not (t.startswith("[") or t.startswith("\\p") or t.startswith("\\P") or t.startswith("\\N") or t.startswith("a-z")): continue
    if len(s) > 2000: continue
    if any(0xD800 <= ord(ch) <= 0xDFFF for ch in s): continue   # lone surrogates: no UTF-8 line, no Swift String
    if s not in seen:
        seen.add(s); out.append(s)
# TestDeepPattern: 20,000 levels; and around the limit of 100.
for depth in (100, 101, 102, 20000):
    out.append("[" * depth + "]" * depth)
print("\n".join(out))

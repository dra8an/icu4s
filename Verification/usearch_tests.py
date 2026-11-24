# Writes Tests/Golden/usearch-tests.json: ICU4C 80's tests of string search (test/cintltst/usrchdat.inc, run by usrchtst.c
# with assertEqual: every match by usearch_next, then back by usearch_previous) for the module CollationSearch
# (decision 169). Kept: the tables that assertEqual runs (BASIC, STRENGTH, VARIABLE with alternate shifted, NORMEXACT,
# NONOVERLAP, COMPOSITEBOUNDARIES, SUPPLEMENTARY, INDICPREFIXMATCH), entries with the standard element comparison, the
# character break iterator and the collators en_US or fr_FR. Left out: "de" and "es" (usrchtst.c builds them from rules:
# icu4s has no rule builder), the word break iterator, the other element comparisons (not public in icu4s), texts with
# a lone surrogate (a Swift String cannot hold one).
# Offsets and lengths are in UTF-16 units, as in ICU4C. Run: python3 -I -B Verification/usearch_tests.py <icu4c source>
import json, re, sys

source = sys.argv[1] if len(sys.argv) > 1 else "experiments/02-icu4c-manifest/work/src/icu4c/source"
text = open(source + "/test/cintltst/usrchdat.inc", encoding="utf-8").read()
text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
# The preprocessor: "#if GRAPHEME_BOUNDARIES" (1) keeps its first branch, "#if 0" drops its branch.
kept, stack = [], []
for line in text.split("\n"):
    stripped = line.strip()
    if stripped.startswith("#if GRAPHEME_BOUNDARIES"): stack.append(True); continue
    if stripped.startswith("#if 0"): stack.append(False); continue
    if stripped.startswith("#if") or stripped.startswith("#ifndef"): stack.append(None); continue
    if stripped.startswith("#else"):
        if stack[-1] is not None: stack[-1] = not stack[-1]
        continue
    if stripped.startswith("#endif"): stack.pop(); continue
    if all(state is not False for state in stack): kept.append(line)
text = "\n".join(kept)
# The texts of #define (PECHE_WITH_ACCENTS), joined lines and all.
defines = {m.group(1): "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2)))
           for m in re.finditer(r'#define\s+(\w+)\s+((?:"(?:[^"\\]|\\.)*"\s*(?:\\\n\s*)?)+)', text)}

def tokens(s):
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)"|([A-Za-z_][A-Za-z0-9_]*)|(-?\d+)|([{},])', s):
        if m.group(1) is not None: yield ("str", m.group(1))
        elif m.group(2): yield ("id", m.group(2))
        elif m.group(3): yield ("num", int(m.group(3)))
        else: yield ("p", m.group(4))

def parse(toks, i):
    # A brace group: a list of values (adjacent strings concatenated).
    assert toks[i] == ("p", "{"); i += 1
    items, current = [], None
    while toks[i] != ("p", "}"):
        t = toks[i]
        if t == ("p", "{"):
            current, i = parse(toks, i)
            continue
        if t == ("p", ","):
            items.append(current); current = None
        elif t[0] == "str":
            current = (current or "") + t[1]
        elif t[0] == "id" and t[1] in defines:
            current = (current or "") + defines[t[1]]
        else:
            current = t[1]
        i += 1
    if current is not None: items.append(current)
    return items, i + 1

def unescape(s):
    # The C string first (\\u0300 in the source is \u0300 in the string), then ICU4C's u_unescape.
    s = s.replace("\\\\", "\\")
    s = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), s)
    s = re.sub(r"\\U([0-9A-Fa-f]{8})", lambda m: chr(int(m.group(1), 16)), s)
    return s

def utf16_surrogates(s):
    # ICU4C's u_unescape joins 𐀀 pairs into one code point.
    b = s.encode("utf-16-le", "surrogatepass")
    try:
        return b.decode("utf-16-le")
    except UnicodeDecodeError:
        return None  # a lone surrogate: a Swift String cannot hold one

tables = ["BASIC", "STRENGTH", "VARIABLE", "NORMEXACT", "NONOVERLAP", "COMPOSITEBOUNDARIES", "SUPPLEMENTARY", "INDICPREFIXMATCH"]
out = []
for name in tables:
    start = text.index("static const SearchData %s[] = " % name) + len("static const SearchData %s[] = " % name)
    toks = list(tokens(text[start:start + 20000]))
    group, _ = parse(toks, 0)
    for number, entry in enumerate(group):
        t, pattern, collator, strength, compare, breaker, offsets, sizes = entry
        if t == "NULL": break
        if compare != "USEARCH_STANDARD_ELEMENT_COMPARISON" or breaker != "NULL" or collator not in ("NULL", "fr"):
            continue
        offsets = offsets if isinstance(offsets, list) else [offsets]
        sizes = sizes if isinstance(sizes, list) else [sizes]
        if utf16_surrogates(unescape(t)) is None or utf16_surrogates(unescape(pattern)) is None:
            continue
        matches = [[o, sizes[k]] for k, o in enumerate(offsets) if o >= 0]
        out.append({"table": name, "number": number, "text": utf16_surrogates(unescape(t)), "pattern": utf16_surrogates(unescape(pattern)),
                    "locale": "fr-FR" if collator == "fr" else "en-US", "strength": strength.replace("UCOL_", "").lower(),
                    "shifted": name == "VARIABLE", "matches": matches})
json.dump(out, open("Tests/Golden/usearch-tests.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(out), "tests")

# Writes Tests/Golden/usettest-property-set.json: the DATA table of ICU4C 80's UnicodeSetTest::TestPropertySet
# (test/intltest/usettest.cpp): a pattern, the characters it contains, the characters it does not (overnight D9). Left
# out: the patterns with \N{...} (character names: not in icu4s yet) and the entries with a lone surrogate (a Swift String
# cannot hold one). Run: python3 -I -B Verification/usettest_cases.py <icu4c source>
import json, re, sys

source = sys.argv[1] if len(sys.argv) > 1 else "experiments/02-icu4c-manifest/work/src/icu4c/source"
text = open(source + "/test/intltest/usettest.cpp", encoding="utf-8").read()
body = text[text.index("void UnicodeSetTest::TestPropertySet() {"):]
body = body[body.index("DATA[] = {") + len("DATA[] = {"):body.index("};")]
body = re.sub(r"//[^\n]*", "", body)
body = "\n".join(line for line in body.split("\n") if not line.strip().startswith("#"))
strings = [m.group(1) for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', body)]
assert len(strings) % 3 == 0, len(strings)

def c_string(s):
    # The C string: \\ is one backslash, \" a quote.
    return re.sub(r'\\(.)', lambda m: m.group(1), s)

def chars(s):
    # CharsToUnicodeString: \uXXXX and \UXXXXXXXX escapes.
    out = re.sub(r"\\U([0-9A-Fa-f]{8})", lambda m: chr(int(m.group(1), 16)), s)
    out = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), out)
    return out

cases = []
for i in range(0, len(strings), 3):
    pattern = c_string(strings[i])
    inside, outside = chars(c_string(strings[i + 1])), chars(c_string(strings[i + 2]))
    if "\\N{" in pattern or "name=" in pattern:
        continue
    if any(0xD800 <= ord(c) <= 0xDFFF for c in inside + outside) or re.search(r"\\u[dD][89a-fA-F]", pattern):
        continue
    cases.append({"pattern": pattern, "in": inside, "out": outside})
json.dump(cases, open("Tests/Golden/usettest-property-set.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(cases), "of", len(strings) // 3)

"""The inputs of the comparison of IDNA with ICU4C (Scripts/verify-icu4c.sh idna): every source string of Unicode's
IdnaTestV2.txt of ICU4C 80 (its escapes \\uXXXX and \\x{...} read), as hexadecimal code points, one on each line; strings
with a lone surrogate are left out (a Swift String cannot hold one).

    python3 -I -B Verification/idna_inputs.py <IdnaTestV2.txt> > work/verify/idna-inputs.txt
"""
import re
import sys

seen = set()
for line in open(sys.argv[1], encoding="utf-8"):
    data = line.split("#", 1)[0]
    if not data.strip():
        continue
    source = data.split(";")[0].strip()
    text = re.sub(r"\\x\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), source)
    text = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), text)
    if any(0xD800 <= ord(c) <= 0xDFFF for c in text) or text in seen:
        continue
    seen.add(text)
    print(" ".join("%X" % ord(c) for c in text) if text else "")

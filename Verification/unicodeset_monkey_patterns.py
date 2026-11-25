# Random UnicodeSet patterns for the comparison with ICU4C: nested sets of characters (letters, escapes, characters
# outside the first plane, characters that need a backslash), ranges, strings in braces, properties in every form
# ([:L:], [:^Lu:], \p{...}, \P{...}, \N{...}, values with "="), set operations (&, -, and the union by sequence),
# negation and spaces; some patterns are not valid, and both must reject them. One on each line. Seeded.
# Usage: python3 -I -B Verification/unicodeset_monkey_patterns.py <count> > Verification/unicodeset-monkey-patterns.txt
import os
import random, sys

CHARS = ["a", "b", "z", "A", "Z", "0", "9", "é", "ß", "Σ", "σ", "ς", "ﬀ", "İ", "ı", "あ", "漢", "😀", "\\u0041", "\\x{1F600}", "\\U0001F600",
         "\\-", "\\[", "\\]", "\\^", "\\&", "\\\\", "\\{", "\\$", "\\ ", "\\n", "\\t", "\\u00E9", "'x'", "''", "-", "&", "$"]
PROPERTIES = ["L", "Lu", "Ll", "N", "Nd", "P", "S", "Z", "Cc", "Greek", "Latin", "Han", "Hira", "Cyrillic", "Arabic", "Common",
              "Alphabetic", "White_Space", "Emoji", "ASCII", "Any", "Assigned", "gc=Lu", "sc=Grek", "scx=Grek", "Script=Latin",
              "Block=Basic_Latin", "blk=Greek", "ccc=230", "Numeric_Value=5", "nv=1/2", "Line_Break=ID", "ea=W", "age=6.0",
              "Hangul_Syllable_Type=LV", "Bidi_Class=R", "Lowercase", "Ideographic", "XID_Start", "Default_Ignorable_Code_Point",
              "Name=LATIN SMALL LETTER A", "na=DIGIT ONE", "Nonexistent", "gc=Xx"]

def prop(rng):
    p = rng.choice(PROPERTIES)
    form = rng.randint(0, 4)
    if form == 0: return "[:" + p + ":]"
    if form == 1: return "[:^" + p + ":]"
    if form == 2: return "\\p{" + p + "}"
    if form == 3: return "\\P{" + p + "}"
    return "\\N{" + rng.choice(["LATIN SMALL LETTER A", "GREEK CAPITAL LETTER SIGMA", "GRINNING FACE", "NO SUCH NAME"]) + "}"

def item(rng, depth):
    r = rng.random()
    if r < 0.3: return rng.choice(CHARS)
    if r < 0.5: return rng.choice(CHARS[:18]) + "-" + rng.choice(CHARS[:18])
    if r < 0.6: return "{" + "".join(rng.choice(["a", "b", "é", "ﬀ", "😀", ""]) for _ in range(rng.randint(0, 3))) + "}"
    if r < 0.8: return prop(rng)
    if depth < 3: return expression(rng, depth + 1)
    return rng.choice(CHARS)

def expression(rng, depth=0):
    parts = [item(rng, depth) for _ in range(rng.randint(1, 4))]
    text = ""
    for k, part in enumerate(parts):
        if k and part.startswith(("[", "\\p", "\\P")) and rng.random() < 0.4:
            text += rng.choice(["&", "-", " & ", " - "])
        elif k and rng.random() < 0.2:
            text += " "
        text += part
    return "[" + ("^" if rng.random() < 0.2 else "") + text + "]"

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        pattern = expression(rng) if rng.random() < 0.9 else prop(rng)
        if pattern not in seen:
            seen.add(pattern)
            print(pattern)

main()

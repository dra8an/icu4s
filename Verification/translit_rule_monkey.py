"""Writes random transliteration rule sets, one on each line, for the rule monkey of Scripts/verify-icu4c.sh translit:
each rule set is parsed by Transliterator(rules:) and by ICU4C's Transliterator::createFromRules, and run on the texts
of Verification/translit-rule-monkey-texts.txt. The pieces are those of ICU's rule syntax: variables, sets and
properties, the three arrows, contexts, the cursor, quantifiers, segments and back references, anchors, a global
filter and :: identifiers; a part of the rule sets is corrupted on purpose (a character dropped, doubled or replaced).

    python3 -I -B Verification/translit_rule_monkey.py <count> > Verification/translit-rule-monkey.txt
"""
import os
import random
import sys

count = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
# Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed list uses the
# default).
rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
# MONKEY_EXTENDED=1 adds pieces the committed list does not have (2026-11-26): the dot, the end anchor, functions
# (&Any-Upper($1)), cursor offsets (@@), and IDs with a reverse part. Without it the output is the same as before.
EXTENDED = os.environ.get("MONKEY_EXTENDED") == "1"

LETTERS = list("abcxyz") + ["é", "ß", "α", "ı", "İ", "ŉ", "ǅ"]
SETS = ["[a-c]", "[^a]", "[:L:]", "[:^Lu:]", "[[a-z]-[aeiou]]", "\\p{Greek}", "[[a-z]&[aeiou]]", "[abc]", "[:Mn:]",
        "[\\u0061-\\u0063]", "[{ab}c]", "[:Latin:]", "[^[:L:]]"]
IDS = ["NFD", "NFC", "Lower", "Upper", "Null", "Remove", "Any-Latin", "Latin-Greek", "Title", "[:Mn:] Remove", "Hex-Any",
       "Any-Hex", "NFKD"]


def literal():
    k = rng.random()
    if k < 0.6:
        return "".join(rng.choice(LETTERS) for _ in range(rng.randint(1, 3)))
    if k < 0.75:
        return "'" + rng.choice(["a b", "x", "'", "#", "{", ">"]) + "'"
    if k < 0.9:
        return "\\u%04X" % rng.choice([0x61, 0x62, 0xE9, 0x3B1, 0x301, 0x20])
    return rng.choice(["\\x{1F600}", "\\'", "\\\\", "\\ "])


def pattern(variables):
    parts = []
    for _ in range(rng.randint(1, 3)):
        k = rng.random()
        if k < 0.45:
            piece = literal()
        elif k < 0.75:
            piece = rng.choice(SETS)
        elif k < 0.85 and variables:
            piece = rng.choice(variables)
        else:
            piece = "(" + literal() + ")"
        if EXTENDED and rng.random() < 0.08:
            piece = "."
        if rng.random() < 0.25:
            piece += rng.choice(["+", "*", "?"])
        parts.append(piece)
    return " ".join(parts)


def output(segments):
    k = rng.random()
    if k < 0.15:
        return ""
    text = literal()
    if segments and rng.random() < 0.3:
        text += " $" + str(rng.randint(1, segments))
    if EXTENDED and rng.random() < 0.15:
        inner = (" $" + str(rng.randint(1, segments))) if segments and rng.random() < 0.6 else " " + literal()
        text += " &" + rng.choice(["Any-Upper", "Any-Lower", "Any-Title", "Latin-Greek", "Any-Hex", "Null", "[a-c] Any-Upper"]) + "(" + inner + " )"
    if EXTENDED and rng.random() < 0.1:
        text = rng.choice(["@@ |", "@@@|", "| @@", "|@@@"]) + " " + text if rng.random() < 0.5 else text + " " + rng.choice(["| @@", "|@@@", "@|"])
    if rng.random() < 0.2:
        text = rng.choice(["|", "| @", "@ |"]) + " " + text if rng.random() < 0.5 else text + " |"
    return text


def rule(variables):
    left = pattern(variables)
    segments = left.count("(") - left.count("'('")
    if rng.random() < 0.3:
        left = (pattern(variables) + " { " if rng.random() < 0.6 else "^ ") + left + (" } " + pattern(variables) if rng.random() < 0.6 else "")
    if EXTENDED and rng.random() < 0.1:
        left += " $"
    arrow = rng.choice([">", ">", ">", "<", "<>", "→", "↔"])
    right = output(segments) if arrow != "<" else pattern(variables)
    if arrow in ("<>", "↔"):
        right = literal()
    return left + " " + arrow + " " + right + ";"


def rule_set():
    lines, variables = [], []
    if rng.random() < 0.2:
        lines.append(":: " + rng.choice(SETS) + " ;")
    for _ in range(rng.randint(0, 2)):
        name = "$" + rng.choice(["v", "w", "set", "x1"])
        lines.append(name + " = " + pattern(variables) + ";")
        variables.append(name)
    for _ in range(rng.randint(1, 5)):
        if rng.random() < 0.15:
            if EXTENDED and rng.random() < 0.4:
                lines.append(":: " + rng.choice(["Any-Upper (Any-Lower)", "(Lower)", "Latin-Greek (Greek-Latin)", "[a-c] Upper ([x-z] Lower)", "Null (Any-Hex)", "NFD (NFC)"]) + " ;")
                continue
            lines.append(":: " + rng.choice(IDS) + " ;")
        else:
            lines.append(rule(variables))
    if rng.random() < 0.1:
        lines.append(":: (" + rng.choice(SETS) + ") ;")
    text = " ".join(lines)
    if rng.random() < 0.15:
        # Corrupt it: drop, double or replace one character.
        at = rng.randrange(len(text))
        k = rng.random()
        text = text[:at] + text[at + 1:] if k < 0.33 else text[:at] + text[at] + text[at:] if k < 0.66 else text[:at] + rng.choice("{}()[]$;>|'\\") + text[at + 1:]
    return text.replace("\n", " ")


print("\n".join(rule_set() for _ in range(count)))

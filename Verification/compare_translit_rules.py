"""Compares the rule monkey's outputs (icu4s-verify translit-rules and icu_translit rules): for each rule set, whether
both refuse it, one does, or they give other texts; the known differences (known-differences.md, "Transliteration
rules") are counted apart: a quantifier after a character above U+FFFF, an ante context that ends with one, Hex-Any
after a surrogate pair, and a cursor before the replaced text ("@ |").

    python3 -I -B Verification/compare_translit_rules.py <ours> <icu4c> <rules> [--show N]
"""
import collections
import re
import sys

# A character above U+FFFF (the monkey's U+1F600, in its three spellings) with a quantifier right after it.
# The same character as the last of an ante context (right before "{"), which ICU4C never matches.
EMOJI_BEFORE_KEY = re.compile(r"(\\x\{1F600\}|\\U0001F600|\U0001F600)\s*\{")
QUANTIFIED_EMOJI = re.compile(r"(\\x\{1F600\}|\\U0001F600|\U0001F600)\s*[*+?]")


def load(path):
    out = collections.defaultdict(dict)
    for line in open(path, encoding="utf-8", errors="replace").read().split("\n"):
        if line:
            rule, text, result = line.split("\t", 2)
            out[int(rule)][int(text)] = result
    return out


def main():
    ours, icu = load(sys.argv[1]), load(sys.argv[2])
    rules = open(sys.argv[3], encoding="utf-8").read().split("\n")
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 6
    kinds, examples = collections.Counter(), []
    for number in sorted(set(ours) | set(icu)):
        a, b = ours.get(number, {}), icu.get(number, {})
        if 0 in a and 0 in b:
            kinds["both refuse"] += 1
            continue
        if (0 in a) != (0 in b):
            kind = "only icu4s refuses" if 0 in a else "only ICU4C refuses"
        elif any(a.get(i) != b[i] for i in b):
            kind = "other texts"
        else:
            kinds["the same"] += 1
            continue
        rule = rules[number - 1]
        # Only a quantifier right after the character (a variable that holds it, quantified, is ICU4C's correct case): a
        # looser test hid a real difference on 2026-11-26 (a refused rule set with the character in a post context).
        if QUANTIFIED_EMOJI.search(rule):
            kind += " (known: a quantifier after a character above U+FFFF)"
        elif EMOJI_BEFORE_KEY.search(rule):
            kind += " (known: an ante context ending above U+FFFF)"
        elif "Hex-Any" in rule:
            kind += " (known: Hex-Any after a surrogate pair)"
        elif "@" in rule:
            kind += " (known: a cursor before the replaced text)"
        kinds[kind] += 1
        if "known" not in kind and len(examples) < show:
            examples.append("    %d %r" % (number, rule[:200]))
    print("rule sets: %d. %s" % (sum(kinds.values()), ", ".join("%s: %d" % item for item in sorted(kinds.items()))))
    for line in examples:
        print(line)


main()

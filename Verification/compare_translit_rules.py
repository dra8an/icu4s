"""Compares the rule monkey's outputs (icu4s-verify translit-rules and icu_translit rules): for each rule set, whether
both refuse it, one does, or they give other texts; the known differences (known-differences.md, "Transliteration
rules") are counted apart: a quantifier after a character above U+FFFF, Hex-Any after a surrogate pair, and a cursor
before the replaced text ("@ |").

    python3 -I -B Verification/compare_translit_rules.py <ours> <icu4c> <rules> [--show N]
"""
import collections
import sys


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
        if "\\x{1F600}" in rule or "\\U0001F600" in rule or "😀" in rule:
            kind += " (known: a quantifier after a character above U+FFFF)"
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

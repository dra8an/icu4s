"""Compares the rule monkey's outputs (icu4s-verify translit-rules and icu_translit rules): for each rule set, whether
both refuse it, one does, or they give other texts; the known differences (known-differences.md, "Transliteration
rules") are counted apart: a quantifier after a character above U+FFFF, an ante context with one before the key or a set, Hex-Any
after a surrogate pair, and a cursor before the replaced text ("@ |").

    python3 -I -B Verification/compare_translit_rules.py <ours> <icu4c> <rules> [--show N]
"""
import collections
import re
import sys

# A character above U+FFFF (the monkey's U+1F600, in its three spellings) with a quantifier right after it (a context
# mark between them does not change what ICU4C quantifies: the last code unit).
# The same character in an ante context with only sets, segments' parentheses, quantifiers and items or groups that may
# match nothing (with * or ?) between it and "{" (with the character optional, ICU4C can match where the library does
# not): ICU4C's reverse match of a set or of the key stops on the character's leading surrogate and
# then compares its trailing one, so the context never matches.
EMOJI = re.compile(r"\\x\{1F600\}|\\U0001F600|\U0001F600")
# An escaped character with a quantifier ("\\'?") may match nothing too (2026-11-29, seed 90).
SKIPPABLE = re.compile(r"\([^()]*\)[*?]|\s+|[()]|[*+?]|\\p\{\w+\}|(\\u[0-9A-Fa-f]{4}|\\[^u\s]|'[^']*'|[^\s{}()\[\];'])[*?]")


def top_level_index(text, characters):
    """The index of the first of `characters` outside sets "[...]", quotes and escapes, or None."""
    depth, quoted, escaped = 0, False, False
    for i, c in enumerate(text):
        if escaped:
            escaped = False
        elif c == "\\":
            escaped = True
        elif c == "'":
            quoted = not quoted
        elif quoted:
            pass
        elif c == "[":
            depth += 1
        elif c == "]" and depth > 0:
            depth -= 1
        elif depth == 0 and c in characters:
            return i
    return None


def without_sets(text):
    """The text with its sets "[...]" (also nested) and "." (any character, a set too; not quoted or escaped) taken
    out (2026-11-28, seed 77: `.* 😀 . { . > ŉ;` is the ante context class with the set "." after the character)."""
    out, depth, quoted, previous = [], 0, False, ""
    for c in text:
        if c == "'" and depth == 0:
            quoted = not quoted
            out.append(c)
        elif quoted:
            out.append(c)
        elif c == "[":
            depth += 1
        elif c == "]" and depth > 0:
            depth -= 1
        elif depth == 0 and not (c == "." and previous != "\\"):
            out.append(c)
        previous = c
    return "".join(out)


def emoji_in_ante_context(rules):
    variables = {}
    for rule in rules.split(";"):
        # Variables written out, longest name first (their definitions in the order of the rules).
        for name in sorted(variables, key=len, reverse=True):
            rule = rule.replace(name, variables[name])
        definition = re.match(r"\s*(\$\w+)\s*=(.*)", rule)
        if definition:
            variables[definition.group(1)] = definition.group(2)
            continue
        # The escapes first, whose braces are not the context's: the character itself, and a property as a set.
        rule = re.sub(r"\\[pP]\{[^}]*\}", "[P]", EMOJI.sub("\U0001F600", rule))
        # The operator and the context mark outside sets, quotes and escapes (2026-11-28, seed 80: a quoted '>' and the
        # "{" of the set [{ab}c] were taken for them).
        operator = top_level_index(rule, "<>\u2190\u2192\u2194")
        left = rule if operator is None else rule[:operator]
        mark = top_level_index(left, "{")
        if mark is None:
            continue
        ante = left[:mark]
        for m in EMOJI.finditer(ante):
            rest = without_sets(ante[m.end():])
            if not SKIPPABLE.sub("", rest):
                return True
    return False


QUANTIFIED_EMOJI = re.compile(r"(\\x\{1F600\}|\\U0001F600|\U0001F600)[\s{}]*[*+?]")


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
        elif emoji_in_ante_context(rule):
            kind += " (known: an ante context with a character above U+FFFF)"
        elif "Hex-Any" in rule:
            kind += " (known: Hex-Any after a surrogate pair)"
        elif "@" in rule:
            kind += " (known: a cursor before the replaced text)"
        elif "|" in rule and kind == "other texts" and [i for i in b if a.get(i) != b[i]] == [1]:
            # ICU4C's StringReplacer takes its complex path on the first replacement of each rule, which puts a cursor
            # inside the output before the straight text (ICU4C bug #31): only the first text of a rule set differs.
            kind += " (known: a cursor inside the output, at ICU4C's first replacement)"
        kinds[kind] += 1
        if "known" not in kind and len(examples) < show:
            examples.append("    %d %r" % (number, rule[:200]))
    print("rule sets: %d. %s" % (sum(kinds.values()), ", ".join("%s: %d" % item for item in sorted(kinds.items()))))
    for line in examples:
        print(line)


main()

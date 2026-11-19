"""Compares the rules of the numbering systems written by rules (numbers, set 6 in root) with ICU4C's data:
misc/numberingSystems.txt names the rule set of each system, and rbnf/<locale>.txt has the rules. The rule sets
that the named one calls are found the same way as in the data build.

    python3 rule_numbers_icu_data.py <Data/full.pack> <icu4c/source/data>
"""
import os
import re
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import tables  # noqa: E402


def icu_rule_sets(data, locale, grouping):
    text = open(os.path.join(data, "rbnf", locale + ".txt"), encoding="utf-8").read()
    start = text.index(grouping + "{")
    body = text[start:text.index("\n        }", start)]
    strings = re.findall(r'"((?:[^"\\]|\\.)*)"', body)
    joined = "".join(re.sub(r"\\U([0-9A-Fa-f]{8})|\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1) or m.group(2), 16)), s).replace('\\"', '"').replace("\\\\", "\\") for s in strings)
    names, rules, current = [], {}, None
    for part in re.split(r"(%%?[\w-]+:)", joined):
        if re.fullmatch(r"%%?[\w-]+:", part):
            current = part[:-1]
            names.append(current)
            rules[current] = ""
        elif current:
            rules[current] += part
    return names, rules


def main():
    pack = tables.read_pack(sys.argv[1])
    own = pack.tables["numbers"].entries["und"]
    data = sys.argv[2]
    systems = open(os.path.join(data, "misc", "numberingSystems.txt"), encoding="utf-8").read()
    compared = different = 0
    for name, body in re.findall(r"\n        (\w+)\{(.*?)\n        \}", systems, re.S):
        if "algorithmic:int{1}" not in body:
            continue
        ours = own.get(tables.number_key(name, tables.NUMBER_RULES_SET, 0))
        if ours is None:
            continue    # written by hand
        ours = ours.decode("utf-8") if isinstance(ours, bytes) else ours
        desc = re.search(r'desc\{"([^"]*)"\}', body).group(1)
        parts = desc.split("/")
        locale, grouping, wanted = (parts[0], parts[1], parts[2]) if len(parts) == 3 else ("root", "NumberingSystemRules", parts[0])
        names, rules = icu_rule_sets(data, locale, grouping)
        reached, todo = {wanted}, [wanted]
        while todo:
            for called in re.findall(r"(%%?[\w-]+)", rules[todo.pop()]):
                if called not in reached:
                    reached.add(called)
                    todo.append(called)
        order = [wanted] + [n for n in names if n in reached and n != wanted]
        theirs = "".join("%s:%s" % (n, rules[n]) for n in order)
        compared += 1
        # ICU4C's files have the same rules; spaces after ":" and ";" may differ.
        squeeze = lambda t: re.sub(r"(?<=[:;])\s+", "", t)
        if squeeze(ours) != squeeze(theirs):
            different += 1
            a, b = squeeze(ours), squeeze(theirs)
            at = next((i for i in range(min(len(a), len(b))) if a[i] != b[i]), min(len(a), len(b)))
            print("    %s: ours %r, ICU4C %r" % (name, a[max(0, at - 20):at + 40], b[max(0, at - 20):at + 40]))
    print("compared: %d numbering systems. The same: %d. Different: %d" % (compared, compared - different, different))


main()

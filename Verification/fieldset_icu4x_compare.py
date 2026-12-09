"""The field sets of decision 108 against ICU4X's DateTimeFormatter (overnight T28, question 31): the pattern that each
side chooses for a field set in a locale. icu4s takes ICU4X's rules for the skeleton of a field set and ICU4C's
patterns (its data and pattern generator); ICU4X has CLDR's data of its own. So the patterns are compared on 4 levels:

  same pattern      the same text
  same skeleton     the same fields with the same widths, without the literal text, the order of the fields and the
                    stand-alone forms (L as M, c as E), and with the widths 1 to 3 of E, G, a, b, B, z, v as one: what
                    the rules of the field set decide
  same fields       the same fields, other widths (a width that the data of each side chooses)
  other fields      other fields: a difference of the rules, or of the data's choice of a field (an era, a day period)

The patterns that differ in skeleton are then sorted by what differs (2026-12-07, overnight T28; none is a difference
of the field set's rules, which give the same skeleton letters): the numeric widths of M, d and y of the short patterns
(the data of each side), the hour cycle or day period (the data's hour cycles: "h a" against "HH"), the width of the era
(icu4s asks for an abbreviated era as ICU4X; ICU4C's pattern generator keeps the width of the locale's pattern,
"GGGGG"; ICU4X sets the abbreviated width), the width of the minutes (ICU4X's patterns "H:m" of a weekday and a time),
and other.

The field sets with a zone (2026-12-09, the user's review of T28) are compared the same way, and their texts too: the
instant in the zone (2025-01-05 14:07:09.25 UTC), where the zone's name or offset is the data's of each side. A text
that differs only in the zone's part is counted as "zone name" (and by kind: ICU4X's fallback for a specific name, the
form of an offset, the names of the data) (the rest of the text the same, each side's zone text
alone, the 6th column, taken out), "pattern" when the patterns differ (counted above), else "other".

    fieldset_icu4x_compare.py <icu4s patterns> <ICU4X patterns> [--show n]
"""
import collections
import re
import sys

ALIASES = {"L": "M", "c": "E", "e": "E", "k": "H", "K": "h"}
# Letters whose widths 1 to 3 are one form (abbreviated): E, EE and EEE are the same weekday.
ABBREVIATED = set("EGabBzv")


def fields(pattern):
    """The fields of a pattern: letter -> width, without quoted text."""
    out, i, quoted = collections.OrderedDict(), 0, False
    while i < len(pattern):
        c = pattern[i]
        if c == "'":
            quoted = not quoted
            i += 1
            continue
        if quoted or not ("a" <= c <= "z" or "A" <= c <= "Z"):
            i += 1
            continue
        j = i
        while j < len(pattern) and pattern[j] == c:
            j += 1
        letter = ALIASES.get(c, c)
        width = 3 if letter in ABBREVIATED and j - i <= 3 else j - i
        out[letter] = max(out.get(letter, 0), width)
        i = j
    return dict(out)


def zone_kind(ours, theirs):
    """What differs in a zone's text: ICU4X's fallback for a specific name that the locale does not have (root's region
    format "{0} (+0)" / "{0} (+1)"; ICU4C writes the offset), the form of an offset (the hour format, marks), or the
    names of the data."""
    if re.search(r" \(\+[01]\)$", theirs):
        return "ICU4X specific-name fallback"
    if re.search(r"\d", ours) and re.search(r"\d", theirs):
        return "offset form"
    return "names in the data"


def without_zone(text, zone):
    """The text without its zone's part (the last occurrence of the zone's text alone), None when it is not there."""
    i = text.rfind(zone)
    return None if i < 0 or not zone else text[:i] + text[i + len(zone):]


def level(ours, theirs):
    if ours == theirs:
        return "same pattern"
    a, b = fields(ours), fields(theirs)
    if a == b:
        return "same skeleton"
    if set(a) == set(b):
        return "same fields"
    return "other fields"


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 15
    ours = [line.split("\t") for line in open(sys.argv[1], encoding="utf-8").read().splitlines()]
    theirs = [line.split("\t") for line in open(sys.argv[2], encoding="utf-8").read().splitlines()]
    counts = collections.Counter()
    by_kind = collections.defaultdict(collections.Counter)
    examples = collections.defaultdict(list)
    skipped = 0
    for a, b in zip(ours, theirs):
        assert a[:3] == b[:3], (a, b)
        if a[3] == "ERROR" or b[3] == "ERROR":
            skipped += 1
            continue
        found = level(a[3], b[3])
        counts[found] += 1
        by_kind[a[2].split(" ")[0]][found] += 1
        if found in ("other fields", "same fields") and len(examples[(a[2], found)]) < 3:
            examples[(a[2], found)].append("%s %s: icu4s %s | ICU4X %s" % (a[0], a[1], a[3], b[3]))
    total = sum(counts.values())
    print("compared: %d patterns (%d not made, left out). %s" % (
        total, skipped, ". ".join("%s: %d (%.1f%%)" % (k, counts[k], 100.0 * counts[k] / max(total, 1))
                                  for k in ["same pattern", "same skeleton", "same fields", "other fields"])))
    for kind in sorted(by_kind):
        c = by_kind[kind]
        print("  %-6s %s" % (kind, "  ".join("%s %d" % (k, c[k]) for k in ["same pattern", "same skeleton", "same fields", "other fields"] if c[k])))
    kinds, first = collections.Counter(), {}
    for a, b in zip(ours, theirs):
        if a[3] == "ERROR" or b[3] == "ERROR" or a[3] == b[3]:
            continue
        fa, fb = fields(a[3]), fields(b[3])
        if fa == fb:
            continue
        differing = sorted(letter for letter in set(fa) | set(fb) if fa.get(letter) != fb.get(letter))
        if set(differing) & set("hHaBb"):
            found = "hour cycle or day period"
        elif differing == ["G"]:
            found = "era width"
        elif set(differing) <= set("Mdy") and all(fa.get(letter) and fb.get(letter) for letter in differing):
            found = "numeric widths of M, d, y"
        elif differing == ["m"]:
            found = "minute width"
        else:
            found = "other (" + ",".join(differing) + ")"
        kinds[found] += 1
        first.setdefault(found, "%s [%s]: icu4s %s | ICU4X %s" % (a[0], a[2], a[3], b[3]))
    print("  not the same skeleton, by what differs:")
    for found, n in kinds.most_common():
        print("    %-26s %6d  e.g. %s" % (found, n, first[found]))
    zoned = [(a, b) for a, b in zip(ours, theirs) if len(a) > 4 and len(b) > 4 and "ERROR" not in (a[4], b[4])]
    texts, zone_kinds, zone_first = collections.Counter(), collections.Counter(), {}
    for a, b in zoned:
        if a[4] == b[4]:
            texts["same text"] += 1
            continue
        rest_a, rest_b = without_zone(a[4], a[5]), without_zone(b[4], b[5])
        if rest_a is not None and rest_a == rest_b:
            found = "zone name"
            zone_kinds[("  " + zone_kind(a[5], b[5]), "")] += 1
        elif a[3] != b[3]:
            found = "pattern"
        else:
            found = "other"
        texts[found] += 1
        style = a[2].split(" ")[-1]
        zone_kinds[(found, style)] += 1
        zone_first.setdefault((found, style), "%s: icu4s %s | ICU4X %s" % (a[0], a[4], b[4]))
    print("  zoned texts: %d. %s" % (len(zoned), ". ".join("%s: %d" % (k, texts[k]) for k in ["same text", "zone name", "pattern", "other"])))
    for (found, style), n in sorted(zone_kinds.items(), key=lambda item: -item[1]):
        if found.startswith("  "):
            continue
        print("    %-10s %-42s %5d  e.g. %s" % (found, style, n, zone_first[(found, style)]))
    print("  the zone texts that differ, by kind: %s" % ", ".join(
        "%s %d" % (found.strip(), n) for (found, _), n in sorted(zone_kinds.items(), key=lambda item: -item[1]) if found.startswith("  ")))
    shown = 0
    for (spec, found), lines in sorted(examples.items(), key=lambda item: item[0][1], reverse=True):
        if shown >= show:
            break
        for line in lines[:1]:
            print("  %s [%s] %s" % (found, spec, line))
            shown += 1


if __name__ == "__main__":
    main()

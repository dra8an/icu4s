# Compares icu4s's collation search with ICU4C's usearch (decision 169). One difference is known and counted apart: ICU4C's
# last match (usearch_searchBackwards) of a pattern at the very end of the text ends after the first grapheme cluster
# of the match's last CE, so it cuts a contraction (cs "Ch" -> "C", da "aa" -> "a"); icu4s ends it after the
# contraction, as the forward search does (Docs/ICU4C-bugs). Each line: locale, options, case, first, last, all.
import sys

ours = open(sys.argv[1], encoding="utf-8").read().split("\n")
theirs = open(sys.argv[2], encoding="utf-8").read().split("\n")
same = known = 0
wrong = []
for a, b in zip(ours, theirs):
    if a == b:
        same += 1
        continue
    x, y = a.split("\t"), b.split("\t")
    if len(x) == 6 and len(y) == 6 and x[:4] == y[:4] and x[5] == y[5] and x[4] != "none" and y[4] != "none":
        (s1, e1), (s2, e2) = map(int, x[4].split("-")), map(int, y[4].split("-"))
        # The same start, ICU4C's end shorter, and icu4s's last is the last of all matches (the forward search's).
        if s1 == s2 and e2 < e1 and x[5].split(",")[-1] == x[4]:
            known += 1
            continue
    wrong.append((a, b))
if len(ours) != len(theirs):
    wrong.append(("lines: %d" % len(ours), "lines: %d" % len(theirs)))
print("compared: %d. The same: %d. Known (ICU4C's last match cuts a contraction at the end of the text): %d. Different: %d"
      % (min(len(ours), len(theirs)) - 1, same - 1, known, len(wrong)))
for a, b in wrong[:10]:
    print("  icu4s: " + a + "\n  ICU4C: " + b)

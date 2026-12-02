"""Texts for the comparison of sentences with no break after abbreviations (ICU4C's ss=standard; overnight T7): each
abbreviation of ICU4C's lists (data/brkitr/*.txt, SentenceBreak) in 6 places (inside a sentence, at its start, at the end
of the text, glued to the word before, before two spaces, before a line break), and the part of each up to its first
full stop on its own ("Ph. D." for "Ph.D.").

    python3 -I -B sentence_abbreviation_texts.py <icu4c/source/data/brkitr> > sentence-abbreviation-texts.txt
"""
import os
import re
import sys

folder = sys.argv[1]
texts = []
for locale in ["de", "en", "es", "fr", "it", "pt", "ru"]:
    data = open(os.path.join(folder, locale + ".txt"), encoding="utf-8-sig").read()
    found = re.search(r"SentenceBreak:array\{(.*?)\}", data, re.S)
    for item in re.findall(r'"((?:[^"\\]|\\.)*)"', found.group(1)):
        a = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), item)
        texts += ["Wir sehen %s Weber heute. Gut." % a, "%s Kurz gesagt. Ja." % a, "Am Ende %s" % a, "Wort%s Nächste Zeile." % a,
                  "Hier %s  Zwei Leerzeichen." % a, "Zeile %s\\nNeue Zeile." % a]
        stop = a.find(".")
        if -1 < stop < len(a) - 1:
            texts += ["Ein %s Dann weiter. Ende." % (a[:stop + 1] + " " + a[stop + 1:]), "Ein %s Dann." % a[:stop + 1]]
seen = set()
for text in texts:
    if text not in seen:
        seen.add(text)
        print(text)

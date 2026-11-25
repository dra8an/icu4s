"""Writes Tests/Benchmark/Corpora/<locale>.txt: real text in 12 locales and 11 scripts, the inputs of the benchmarks
(Tests/Benchmark/method.md, 1). Each line is one item: the names of languages, regions and scripts, and of the months and
weekdays, as the locale writes them in CLDR (work/cldr/common/main/<locale>.xml; CLDR 49), in the file's order, without
repeats, at most 400 lines.

    python3 -I -B Tests/Benchmark/make-corpora.py
"""
import os
import re
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOCALES = ["en", "de", "vi", "el", "ru", "ar", "he", "hi", "th", "ja", "zh", "ko"]
PATHS = ["localeDisplayNames/languages/language", "localeDisplayNames/territories/territory",
         "localeDisplayNames/scripts/script",
         "dates/calendars/calendar[@type='gregorian']/months/monthContext/monthWidth/month",
         "dates/calendars/calendar[@type='gregorian']/days/dayContext/dayWidth/day"]


def main():
    out = os.path.join(ROOT, "Tests", "Benchmark", "Corpora")
    os.makedirs(out, exist_ok=True)
    for locale in LOCALES:
        tree = ET.parse(os.path.join(ROOT, "work", "cldr", "common", "main", locale + ".xml"))
        seen, lines = set(), []
        for path in PATHS:
            for node in tree.getroot().findall(path):
                text = (node.text or "").strip()
                # The vetting form marks inherited values with ↑↑↑ (CLAUDE.md): not real text.
                if not text or "↑↑↑" in text or text in seen:
                    continue
                seen.add(text)
                lines.append(text)
        lines = lines[:400]
        open(os.path.join(out, locale + ".txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
        print("%s: %d lines, %d bytes" % (locale, len(lines), sum(len(l.encode()) + 1 for l in lines)))


main()

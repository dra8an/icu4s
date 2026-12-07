"""Takes the known differences of the spell-out comparison (overnight T23) out of a side's lines, and says how many.

Usage: spellout_known.py <in> <out>. The lines left out (Verification/known-differences.md, "Spelled-out numbers"):
- the smallest Int64, -9223372036854775808: ICU4C's RuleBasedNumberFormat cannot negate it and writes it with the
  locale's decimal format (Indian groups in hi, bn, ...); icu4s writes it with "#,##0" in the digits of the locale;
- locales whose rules ICU4C's rbnf tree finds otherwise than CLDR's inheritance: sr-ME, sr-RO, sr-TR (icu4s: sr-Latn by
  the likely subtags; ICU4C: sr), mo and tl (icu4s: the aliases ro and fil; ICU4C: root), ky-TR (icu4s: root;
  ICU4C: ky), no-NO-NY (icu4s: nn; ICU4C: no), zh-HK and zh-Hant-HK (ICU4C's own alias of its rbnf data to yue).
"""

import sys

FALLBACK = {"sr-ME", "sr-RO", "sr-TR", "mo", "tl", "tl-PH", "ky-TR", "no-NO-NY", "zh-HK", "zh-Hant-HK"}

kept, dropped = [], 0
for line in open(sys.argv[1], encoding="utf-8"):
    fields = line.split("\t")
    if len(fields) > 2 and (fields[0] in FALLBACK or fields[2] == "-9223372036854775808"):
        dropped += 1
    else:
        kept.append(line)
open(sys.argv[2], "w", encoding="utf-8").writelines(kept)
print(f"{sys.argv[1].rsplit('/', 1)[-1]}: {dropped} lines of known differences left out (Verification/spellout_known.py)")

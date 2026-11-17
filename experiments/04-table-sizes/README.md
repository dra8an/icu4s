# Experiment 04: the estimated size of icu4s tables for the text data of CLDR

**Date:** 2026-11-16. **Data:** CLDR `release-49`, and ICU4C 80.0.1 built from the same CLDR (the build of experiment 02). **Repeat it:**

```
python3 -I -B estimate.py ../03-region-names/work/cldr/common \
    ../02-icu4c-manifest/work/src/icu4c/source/data \
    ../02-icu4c-manifest/work/build-full/data/out/build/icudt80l
```

The result is in `out/sizes.txt`.

## What it measures

The script reads every text value of `common/main` in CLDR and sorts it into a kind by its path. It then computes the size that each kind has as a table in the layout of experiment 03: for each locale only the values that differ from its parent, a 16 bit key and a 32 bit text reference for each value, and one pool of UTF-8 text for the kind.

It compares the result with the `.res` files of ICU4C for the same locales.

## Limits

1. **It is an estimate.** Only the region names table is built. A real table has a layout made for its component, which can be smaller (an array of 12 months needs no keys) or larger (resolved values for a faster lookup).
2. **The key names are not counted.** A key is a number here. A kind whose keys are data, such as currency codes, also needs a small table of its keys.
3. **Aliases are not counted.** CLDR has aliases between calendars and between widths. The estimate assumes that the code or the generator resolves them with no extra data.
4. **Only the 6 trees with text from CLDR `main`.** Collation, break iteration, converters, transforms, spellout rules and the supplemental data are not part of this estimate.
5. **The cut of ICU4C to 40 locales is not built**, so the cut columns have no ICU4C number next to them.

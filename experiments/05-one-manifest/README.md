# Experiment 05: one manifest for ICU4C and for Swift

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2. **Repeat it:** run the `run.sh` of experiments 02 and 03 first, then `./run.sh` here. The full output is in `out/results.txt`.

## The question

The manifest format must not depend on what makes it or on what reads it. ICU4C and the Swift slice share no code, no data format and no way to find what an app needs. Can one manifest file drive both?

## The answer

**Yes.** Two apps wrote their manifests in the format. The merge of the two built an ICU4C library and cut the Swift pack, and both sides gave the same results as with full data.

| Step | Result |
|---|---|
| The Swift app of experiment 03 writes its manifest, from the symbols of its code and a recorded run | `names/regions` in de, ja, sv, es-MX |
| The ICU4C app of experiment 02 writes its manifest, from a recorded run | 7 standard kinds and 1 private kind, each with its own locales and keys |
| The merge (`out/device.json`) | one manifest with 8 kinds |
| ICU4C built from the merged manifest | data library 1,535,904 bytes, from 33,833,376 bytes |
| The ICU4C app on that library, with the requests of both apps | the same output as with the full library |
| The Swift pack cut by the merged manifest | region names 22,575 bytes, from 1,203,130 bytes |
| The Swift app on that data | the same output as with the full data |
| The region names of both sides, for the 4 locales of the manifest and 295 regions | 1,180 names, 0 different |

## The merged manifest

```
collation          locales: de sv; type: standard
currencies         locales: fr
dates/names        locales: de en; calendar: gregorian
dates/patterns     locales: de; calendar: gregorian
names/regions      locales: de es-MX ja sv
numbers            locales: de fr; numbering-system: latn
x-icu4c/other      locales: de; 4 tables of ICU4C that have no standard kind
zones/names        locales: de
```

Region names are the one kind that both apps use. The ICU4C app asked for de and ja, the Swift app for de, ja, sv and es-MX, and the merge has the 4.

## Limits

1. **Only region names exist on the Swift side.** The Swift cut names the 6 other standard kinds of the manifest and leaves them out.
2. **The ICU4C side ships more than the manifest asks.** ICU4C keeps several kinds in one file and filters whole trees, and its supplemental files always ship. So its library is 1.5 MB here, and 1.0 MB in experiment 02 for less data.
3. **The private kind.** 4 tables that the ICU4C date and number code reads have no standard kind: `contextTransforms` and 3 others. They are in the manifest as `x-icu4c/other`. A full list of kinds must say where they belong.
4. **The build does not write the manifest.** Scripts run the steps.

## Files

| Path | Content |
|---|---|
| `icu4c_adapter.py` | a recording of ICU4C to a manifest, and a manifest to the filter file of the ICU4C data build |
| `swift_adapter.py` | the requests of experiment 03 to a manifest, and the cut of the pack from a manifest |
| `run.sh` | repeats everything |
| `out/swift-app.json`, `out/icu4c-app.json`, `out/device.json` | the 2 manifests and their merge |
| `out/filters.json` | the filter file for ICU4C |
| `out/results.txt` | the full output |

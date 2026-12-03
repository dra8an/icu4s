# The overnight run of 2026-12-02 to 2026-12-03: measured details

The morning summary is in `OVERNIGHT.md`; this file has the numbers behind it. Sizes are the content of a release app
(`Scripts/app-size.py`, bytes of code and data); speed is `Tests/Benchmark/run.sh` (nanoseconds for one operation, the
best of 7 rounds). Speed against before: ▲ faster / ▼ slower.

## T12: zone names at no cost to date apps without zones (parked: a decision for the user)

New size cases (`Scripts/app-size.py`): `date-plain` (a pattern without a zone, `format(secondsSince1970:offsetFromUTC:)`,
no TimeZoneRules) and `date-zone` (the same with "z" and Europe/Berlin).

| App | Content | Data | DatePatterns' code |
|---|---:|---:|---:|
| date-plain | 286,750 | 17,138 | 167,924 |
| date-zone | 314,914 | 45,076 | 167,924 |
| zone-loop | 318,920 | 45,076 | 167,924 |

DatePatterns' code is the same in an app that shows no zone: its public `format(secondsSince1970:in:)` reaches the
zone code, and Swift keeps public code (decision 175). In `date-plain`, 34,705 bytes of DatePatterns' symbols are the
zones' (by name: `zoneText` 6.7 KB, `TimeZoneRules.finalOffset` 3.5 KB, `ZoneNames.metazone` 2.3 KB, `localizedGMT`
1.5 KB, ...; the standard library's code they need not counted), about 12% of the app. Among them `assignWithCopy for
ZoneNames` (396 bytes) and `for ZoneContext` (340): per-type copy code (the project's rule; ZoneNames is a struct of
lets).

So any cache of zone names inside DatePatterns is in every date app (as 8a5a056's +3.6 KB was). A cache with no cost
to apps without zones needs the zone names out of DatePatterns:

- **A.** The names of zones (ZoneNames and the name forms of `zoneText`: z, zzzz, v, vvvv, V, VV, VVV, VVVV; the
  localized GMT format) in a product of their own, reached through a hook of the data (as the dictionaries, T6): the
  data tool writes the hook only for an app that links the product. Without it, a zone field is the offset in root's
  words ("GMT+01:00"), as `format(secondsSince1970:offsetFromUTC:)` writes it now. The per-formatter cache (or a
  small cache of the last few locales, with eviction) lives in that product. Expected: date apps without zone names
  −20 to −30 KB (the names part of the 35 KB; TimeZoneRules, the offsets, stays where the 5 modules' public API needs
  it); the short names ▲ about 1.4× faster in apps with the product. Cost: an app that shows zone names lists one more
  product (a visible change); about 3–5 h of work.
- **B.** Leave it: no cache (8a5a056 reverted stays reverted).

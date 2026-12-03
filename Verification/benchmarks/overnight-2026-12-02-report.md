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

## T13: literal patterns without the run-time property code (done)

The property queries of UnicodeSet's parser ("[:Lu:]", "\p{Script=Greek}", ICU4C's applyPropertyAlias: about 160
lines and the kept lists of values) moved from UnicodeSets into UnicodePropertySource; the parser reaches them through
a package protocol, `UnicodeSetPropertyEvaluator`, which `PropertySource` conforms to. `UnicodeSet(pattern:)` takes the
evaluator from a new hook of the app's data (`icu4s_unicodeset_properties_hook`), which the data tool writes only for
an app that links UnicodePropertySource or Transliteration (the manifest key `evaluator` of unicodeset/patterns).
UnicodeSets depends on neither property module now; UnicodePropertySource depends on UnicodeSets.

| App | Before (decision 212) | After | Change |
|---|---:|---:|---:|
| pattern-literal | 166,961 | 102,064 | −64,897 |
| regex-set | 172,178 | 107,289 | −64,889 |
| pattern-runtime (now lists UnicodePropertySource) | 663,241 | 666,291 | +3,050 |
| translit-greek | 602,946 | 605,884 | +2,938 |

Code by module in pattern-literal: UnicodeSets 66,155 → 52,281, and no UnicodeProperties (10,353),
UnicodePropertyNames (19,358), UnicodePropertySource (17,654) or PropertyTables (1,468) any more. In a run-time app
UnicodePropertySource is 34,487 (17,654 + the evaluation code), UnicodeSets 52,281.

Speed (`Tests/Benchmark/run.sh unicodeset translit`, against the two runs of the afternoon): unicodeset.* 1.01–1.03,
translit.* 0.98–1.05 of before: within noise.

Checks: the tests of the touched modules (282 + 3 + 29) and a new one (`aPropertyQueryWithoutTheEvaluator`); `Scripts/
verify-icu4c.sh unicodeset translit properties spoof idna alphaindex` all as committed; the 52 overview examples
(`check-doc-examples.py` links UnicodePropertySource into every example, as the other hook products: item 13's
limitation of a shared data target); docs 3,009 of 3,009.

## T14: the names of properties in a binary format (done)

properties/names was lines of text ("P\t<UProperty>\t<names>", "V\t<UProperty>\t<value>\t<names>") that PropertyNames
parsed into 4 dictionaries at its first use. Now binary tables, searched in place (`DataBuild/kind_properties.py`,
`names_table`): 120 properties and 1,765 values with their names in a pool, and 217 + 1,792 loose names sorted for
binary searches; the loose comparison (UAX44-LM3) is made byte by byte, so the pool keeps each alias once.

| | Before | After | Change |
|---|---:|---:|---:|
| properties/names (data) | 46,560 | 50,285 | +3,725 |
| UnicodePropertyNames (code in an app) | 19,351 | 9,124 | −10,227 |
| property-names app (content) | 141,700 | 135,144 | −6,556 |
| pattern-runtime app | 666,291 | 659,819 | −6,472 |
| translit-greek app (its data has no names table) | 605,884 | 595,778 | −10,106 |

The full pack: 30,421,268 → 30,424,993 bytes (only the names). Speed (`Tests/Benchmark/run.sh unicodeset translit`,
the better of 2 runs against T13's): unicodeset.parse 1.02, unicodeset.contains 1.01–1.04, translit 0.96–1.06: within
noise; the first use no longer parses 46 KB of text into dictionaries (not measured on its own).

## T15: only the converters an app names (done)

Step 1 (decision 213): the data tool ships only the converters that `icu-data.json` lists (`{"keys": {"converter":
[...]}}`) or, without the list, that the app's `Converter(named: "...")` calls name with string literals; a name made
at run time (or `Converter(ccsid:)`, `ConverterSelector`, the list of the available ones) ships every table, with a
note. Step 2: the alias table (converters/names, 63,970 bytes) cut to the names of the converters that ship and of
those that need no table (the algorithmic ones, those with states, ICU4C's 4 byte-order names); the 120 converters of
ICU4C's list whose tables ICU4C does not ship (ibm-1004, macos-21, ...) go too, as no app can open them.

| App (content; data) | Before T15 | Step 1 | Step 2 |
|---|---:|---:|---:|
| converter-1252 (windows-1252 by name, with the names) | 5,441,649; 5,194,028 | 320,801; 73,176 | 265,133; 17,638 |
| converter-iso2022jp | 5,571,697; 5,194,028 | 538,657; 160,976 | 483,421; 105,878 |
| converter-listed (a run-time name, windows-1252 listed) | — | 256,905; 9,118 | 256,773; 9,118 |
| converter (a run-time name, no list: every table) | 5,377,753; 5,129,970 | 5,377,753 | 5,377,621 |
| converter-utf8 (no table) | 145,570; 5,986 | 145,570 | 145,570 |

The byte-order names moved into one package function (`converterForByteOrder`, a switch; it was a dictionary
literal in ConverterNames), which the data tool uses too: −132 bytes of code in every TableConverters app.

A test (`aliasTableCut`): every one of the 1,549 aliases of the whole table opens, in a table cut to windows-1252,
UTF-8 and ISO-8859-1, the same converter as in the whole table when that converter stays, and none otherwise; through
the data cut, windows-1252's names, UTF-8, ISO-2022-JP, SCSU and latin1 open and Shift_JIS and ibm-1047 do not.

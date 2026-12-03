# UnicodeProperties split along API usage (decision 212, the review of 2026-12-02, item 9)

Sizes are the content of a release app (`Scripts/app-size.py --map`, bytes of code and data); the bytes of each module
are from the linker's map. Before: `app-size-props-split.txt` and `-modules.txt` (main at 2db92d6); after:
`app-size-props-split-after.txt` and `-modules.txt` (the split, 6d55436).

## Before: one block of 49.2 KB in every app that links UnicodeProperties

| App | What it uses | UnicodeProperties code |
|---|---|---:|
| script-only | `EnumeratedProperty.script.value(c)` | 49,268 |
| property | whiteSpace + generalCategory | 49,250 |
| saslprep (StringPrep) | Bidi_Class only | 49,260 |
| names (UnicodeNames) | the root value of its kind, the registration of the names | 49,252 |
| pattern-literal, pattern-runtime, translit-greek, regex-set | all of it | 49,259 |

In the script-only app: PropertyNames 8.5 KB, the catalog 5.4 KB, PropertySource 5.4 KB, CharacterNameHooks 1.2 KB,
CodePointSet 1.8 KB, CodePointMap 1.7 KB, ScriptExtensions 1.1 KB, PropertyMap 0.8 KB, NumericValues 0.8 KB,
CharacterAges 0.5 KB, and 20.7 KB of the standard library's code specialized for them (split, integer parsing,
dictionaries: mostly the names and the catalog).

## After

| Module | What | Code in an app |
|---|---|---:|
| UnicodeProperties | CodePointSet, CodePointMap, PropertyMap, NumericValues, ScriptExtensions, CharacterAges, the typed accessors | 10,353 |
| UnicodePropertyNames | PropertyNames | 19,351 |
| UnicodePropertySource | PropertySource, its catalog, `shipped`, `all` | 17,654 |
| CharacterNameRegistry (package) | the registration of the character names | 1,584 |
| PropertyTables (package) | CodePointValues, the root value of a property kind | 1,468 |

| App | Before | After | Change |
|---|---:|---:|---:|
| script-only | 106,859 | 66,506 | −40,353 |
| property | 121,759 | 81,402 | −40,357 |
| property-names | 162,047 | 141,700 | −20,347 |
| saslprep | 232,592 | 182,086 | −50,506 |
| names | 467,078 | 417,860 | −49,218 |
| pattern-literal | 167,044 | 166,961 | −83 |
| pattern-runtime | 663,324 | 663,241 | −83 |
| translit-greek | 603,028 | 602,946 | −82 |
| regex-set | 172,258 | 172,178 | −80 |

## Speed

`Tests/Benchmark/run.sh property stringprep unicodeset translit`, main and the split back to back (the split twice, the
better of the two): the property rows 0.92–1.02 of main's time, sets 0.99–1.03, transliteration 1.01–1.03, within the
noise of about 5%. StringPrep's nameprep rows 1.05–1.06 in both runs of the split; on these texts (de, ja, ru) nameprep
never reads the Bidi_Class (only a text with a right-to-left character does), so the change of the reader is not on
their path: noise or code layout, not proven.

## Left

1. Apps of UnicodeSets and Transliteration still carry UnicodePropertyNames and UnicodePropertySource (37 KB) when all
   their patterns are literals that the data tool resolved: the parser's run-time path apart would take them out.
2. PropertyNames' 19 KB is mostly the code that builds dictionaries from the text of the names' data; a sorted binary
   format in the data would make it smaller (and quicker to start).
3. NumericValues, ScriptExtensions and CharacterAges out of UnicodeProperties: about 2–3 KB; not worth a module each.

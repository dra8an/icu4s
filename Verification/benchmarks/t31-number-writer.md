# Number formatting: the speed-ups of swift-foundation PR 2515 (overnight T31, 2026-12-11)

The user, 2026-12-11, after T30's report (`~/Projects/dra8an/Docs/Swift-Foundation-PRs/PR-2515-number-formatting-2026-12-10.md`):
"lets take anything from them that can speed us up".

## What was taken, and what was found on the way

1. **One text of known size** (the PR writes its result with `String(unsafeUninitializedCapacity:)`). `NumberWriter`
   appended a `String` for every digit and every group separator, built the exponent as an array of strings joined, and
   joined prefix, number, exponent and suffix two at a time. Now:
   - the writer keeps the UTF-8 of its 10 digits, its group and its decimal separator in one array, made once;
   - `text(of:)` counts the exact size of the number (the group separators in closed form, `1 + (upper − primary) /
     secondary`) and writes the digits and separators once. Exact, not an upper bound: a text of up to 15 bytes is a
     small string with no memory of its own, and an upper bound above 15 made every such number allocate (found by the
     benchmark: the first version, with "a separator after each digit" as the bound, was ▼ 1.1× slower on ordinary
     numbers while ▲ 1.8× faster on the PR's long ones);
   - the exponent is written from its last digit back into a text of known size (`exponentText`);
   - prefix, number, exponent and suffix: one text with its room reserved (the old way, kept: writing them into one
     buffer too was 1 KB more code for no measurable speed);
   - every copy of a text's UTF-8 goes through one out-of-line function (`copyUTF8`). In line, each use carried the code
     of `withUTF8` again: the first version added 13 KB to every number app.
2. **`description`, not interpolation**, for the digits of a `Double` (`DecimalQuantity.init(_: Double)`): the PR reads
   `value.magnitude.description`; icu4s wrote `"\(value.magnitude)"`, which builds its text by appending.
3. **The locale looked up once** (not from the PR; found by the profile of making a formatter): a skeleton formatter
   looked its locale up in the table of numbers 4 times (itself, `NumberWriter.system`, the writer, the writer's
   `system`), with `canonicalLocale` each time. Now once; the writer takes the place as an argument.
4. **Patterns parsed once, not per formatter** (the PR parses CLDR's patterns at build time): measured, not taken.
   Parsing the pattern (`NumberPattern.init`) is 83 of 2,399 samples (3.5%) of making a skeleton formatter; the rest is
   the locale (above) and the symbols. A build-time form would change the data for 3.5%.
5. **The PR's other ways**: its `Double` digits come from the same `description` as icu4s's; its rounding is `Decimal`
   arithmetic, which icu4s's digits without a fixed limit do not need (T30: icu4s is right past 38 digits where the PR
   is not). Nothing else to take.

## Correctness

`Scripts/test-numbers.sh` (241 + 41 tests) after each step; `Scripts/verify-icu4c.sh numbers units messageformat` on the
final code: all as committed (results.txt unchanged).

## Speed

**The PR's own cases** (T30's harness, `NumberOptionsFormatter` with the skeleton Foundation builds; ns, best of 3; release):

| Case | Before | After | | PR's new path (T30) |
|---|---:|---:|---|---:|
| double, default | 230 | 178 | ▲ 1.29× faster | 228 |
| double, 2 fraction digits | 243 | 187 | ▲ 1.30× | 244–246 |
| double, 3 significant digits | 431 | 213 | ▲ 2.02× | 275–305 |
| double, scientific | 341 | 198 | ▲ 1.72× | 232–245 |
| double, increment 0.25 | 333 | 271 | ▲ 1.23× | 342–369 |
| Int, default | 200 | 147 | ▲ 1.36× | 249–258 |
| Int, sign always | 209 | 163 | ▲ 1.28× | 270–280 |
| Decimal (text), default | 207 | 158 | ▲ 1.31× | 180–184 |
| ar-EG | 264 | 193 | ▲ 1.37× | 238–249 |
| 10 locales | 238 | 184 | ▲ 1.29× | 242–255 |
| a new formatter each time | 6,204 | 4,730 | ▲ 1.31× | (Foundation caches) |
| small `DecimalFormatter`, Double | 393 | 174 | ▲ 2.26× | |
| small `DecimalFormatter`, `DecimalNumber` | 119 | 73 | ▲ 1.63× | |

icu4s is now faster than the PR's new path in every case (T30: the PR was ▲ 1.4–1.5× faster for significant digits and
scientific notation).

**`Tests/Benchmark`'s rows** (the corpora's numbers; ns, best of 3; before: the worktree of `f8e13704`; ICU4C 80 as a Swift
app calls it):

| Row (5 locales: ar de en hi ja) | Before | After | | ICU4C | After vs ICU4C |
|---|---|---|---|---|---|
| `number.decimal` | 121–139 | 105–109 | ▲ 1.15–1.28× | 157–168 | ▲ 1.50–1.59× faster |
| `number.percent` | 122–145 | 107–118 | ▲ 1.13–1.28× | 164–184 | ▲ 1.53–1.57× faster |
| `number.currency` | 166–179 | 148–155 | ▲ 1.12–1.15× | 167–188 | ▲ 1.08–1.26× faster |
| `number.compact` | 153–190 | 147–190 | ▼ 1.07× (hi) to ▲ 1.07× | 161–272 | ▲ 1.02–1.43× faster |
| `number.options` (skeleton) | 205–230 | 192–198 | ▲ 1.07–1.16× | 163–168 | ▼ 1.16–1.18× slower |
| `number.range` (4 locales) | 615–709 | 599–661 | ▲ 1.01–1.07× | 547–575 | ▼ 1.05–1.21× slower |
| `units.meter` (long, short) | 251–305 | 249–298 | ▼ 1.00× to ▲ 1.08× | 179–517 | ar ▲ 1.8×; de en ja ▼ 1.29–1.47× slower |

The skeleton formatter, ranges and units stay behind ICU4C in Latin scripts: their time is not in the writer (T32 looks
at them).

## Size

`Scripts/bench-numbers.py` (`numbers-t31-before.txt` at `f8e13704`, `numbers-t31-after.txt`); text is the app's machine
code (the stripped file moves by one 16 KB page, 243,472 → 260,464):

| App | Text before | After | Change | Format (µs) | Create (µs) | Speed per KB (format) |
|---|---:|---:|---:|---|---|---|
| decimal | 93,800 | 97,352 | +3,552 | 0.16 → 0.07 | 4.53 → 2.16 | ▲ 2.29×: 36%/KB |
| percent | 93,820 | 97,372 | +3,552 | 0.14 → 0.11 | 4.02 → 2.50 | 7.6%/KB |
| scientific | 94,552 | 98,104 | +3,552 | 0.26 → 0.11 | 3.06 → 2.17 | 38%/KB |
| compact | 136,208 | 139,780 | +3,572 | 0.19 → 0.16 | 37.19 → 33.55 | 5.3%/KB |
| units | 347,568 | 351,328 | +3,760 | 0.26 → 0.21 | 8.69 → 6.70 | 6.4%/KB |
| skeleton | 233,464 | 237,224 | +3,760 | 0.29 → 0.22 | 6.67 → 4.04 | 8.5%/KB |
| currency | 136,800 | 140,372 | +3,572 | 0.17 → 0.15 | 8.38 → 5.63 | 3.7%/KB (formatting; creating ▲ 1.49×) |

Decision 190: every number app but currency gains more than 5% per KB in formatting; currency is under the line in
formatting alone (▲ 1.13×, the rows above: ▲ 1.12–1.15×) and well over it in creating a formatter. All number
formatters share the writer, so currency cannot be left out alone: kept, and listed for the user as near the line. Apps
without numbers: no change. The first version was +13 KB (`withUTF8` in line at each use), the second +5.8 KB; what
brought it to +3.6 KB: one out-of-line copy function, the exponent and the byte table out of line, the old joining of
the affixes, and the locale given to the writer as an argument rather than a field of its request.

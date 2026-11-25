# How icu4s is measured against ICU4C (overnight S0, 2026-11-24)

The rules of every speed comparison in `Tests/Benchmark` (S1) and of the speed work that follows it (S2). They exist
because a comparison that is not fair leads to wrong work: the first one (`Scripts/bench-icu4c.sh`, 2026-11-23) compared
checksums that were the lengths of the outputs, and ran icu4s from `icu4s-verify` with the whole pack loaded at run time,
which no app does.

## 1. The same work on both sides

- **The same operation with the same settings.** Where icu4s always does a step, ICU4C does it too: collation with
  normalization on (icu4s always normalizes; ICU4C's default is off for most locales), the same strength, the same
  numeric and case settings; the same pattern, skeleton, calendar and time zone for dates; the same rounding for numbers.
- **The same inputs**, read from `Tests/Benchmark/Corpora` by both sides: real text, not generated strings, in about 10
  scripts (Latin: English, German, Vietnamese; Greek, Cyrillic, Arabic, Hebrew, Devanagari, Thai, Japanese, Chinese,
  Korean), taken from ICU4C's test data and CLDR. For collation, also the 5 corpora of the user's swift-foundation branch
  `port/collation` (ascii, latin, cjk, paths, thai), read from that repository with `git archive` into `work/` (read only;
  not copied into icu4s until the user says).
- **Creating an object is timed apart from using it**: a collator, a formatter, a transliterator, a converter, a set from
  a pattern. A row says which one it is.

## 2. The bar, and the context

- **The bar** (the user, 2026-11-24): ICU4C called as a Swift app would call it. A Swift app has UTF-8 strings; where
  ICU4C's API takes UTF-16, the conversion from UTF-8 and back is part of ICU4C's time (with ICU4C's own `u_strFromUTF8`
  and `u_strToUTF8`, the cheapest a careful app would use). Where ICU4C has a UTF-8 API (`ucol_strcollUTF8`,
  `ucasemap_utf8ToLower`, `uidna_nameToASCII_UTF8`, `utext_openUTF8`), that is the bar and there is no conversion.
- **The context**: ICU4C's best path, on UTF-16 made ahead of time (not timed). It is shown, not aimed at.
- Each row: icu4s; the bar; the context; icu4s ÷ bar; icu4s ÷ context.

## 3. The Swift side as an app gets it

- A package of its own (`Tests/Benchmark/Package.swift`) with icu4s by path, its data written by `icu4s-data update`
  into a data target and linked, built with `swift build -c release`: what an app ships. Not `icu4s-verify` (the loaded
  pack), not a debug build, not `swift test`.
- No compiler flag that an app cannot have (CLAUDE.md, "measure what ships"; no `-Ounchecked`, no
  `-internalize-at-link`, no unsafe flags).
- The values that the code takes are known only at run time when an app would take them so (a locale from the command
  line), so that nothing is folded away by the compiler.

## 4. The ICU4C side

- ICU4C 80 as built in `experiments/02-icu4c-manifest/work/icu-full` (release, its own data), C++ compiled with `-O2`.
- The same loops as the Swift side: the same order of inputs, the same number of repetitions.

## 5. Checks that really check

- **Both sides print a hash of every output** (FNV-1a over the bytes of each result, in UTF-8, in order), and `run.sh`
  compares them. A row whose hashes differ says so and is not compared for speed until the difference is understood
  (a known difference from ICU4C, `Verification/known-differences.md`, is named in the row). Not sums: sums of
  comparison results were 0 on both sides by symmetry (2026-11-23).
- A result that is consumed only by the hash keeps the optimizer from removing the work.

## 6. The timing

- A monotonic clock (`ContinuousClock` in Swift, `std::chrono::steady_clock` in C++), the time for one operation in
  nanoseconds: the whole input once per round, the best of N rounds (N = 7 by default), after one round of warm-up.
- Rounds long enough to measure (at least 10 ms each); short inputs are repeated within a round.
- One process at a time, nothing else heavy on the machine (the run's other work waits); the machine, the macOS
  version, the Swift toolchain and the ICU4C version at the top of each result file, with the date and the commit.
- Results go to `Verification/benchmarks/speed-icu4c.txt` (the table) and stay in git, so that 2 runs can be compared
  line by line.

## 7. Size first

The user's rule for the speed work (2026-11-24): a speed-up that adds at most a few KB to an app is taken; a larger one
is measured, not committed, and put to the user. Each change of S2 is measured with `Scripts/app-size.py` too
(content, clean builds), and the 13 properties stored as range lists (decision 173) keep their storage: if they hold a
component back, that is a question with the bytes and the nanoseconds.

#!/bin/bash
# The benchmarks of icu4s against ICU4C (Tests/Benchmark/method.md): builds the Swift side (release, its data by the
# data tool) and the ICU4C side, runs both on Tests/Benchmark/Corpora, and writes Verification/benchmarks/speed-icu4c.txt.
#     bash Tests/Benchmark/run.sh [row prefix ...]        (no prefix: all rows; about 1 minute to run once built)
set -e
cd "$(dirname "$0")/../.."
ROOT=$(pwd)
ICU=experiments/02-icu4c-manifest/work/icu-full
W=work/bench
mkdir -p $W
swift build --product icu4s-data > /dev/null
(cd Tests/Benchmark && "$ROOT/.build/debug/icu4s-data" update --package . --data-target BenchmarkData > /dev/null && swift build -c release 2>&1 | grep -E "error|warning: var" || true)
# The collation corpora of the user's branch port/collation, read (git show; nothing written there) into work/.
SF=../swift-foundation
if git -C $SF rev-parse --verify -q origin/port/collation > /dev/null; then
    mkdir -p $W/branch-corpora
    for c in ascii latin cjk paths thai; do
        git -C $SF show origin/port/collation:Benchmarks/Benchmarks/Internationalization/Resources/collation-$c.txt > $W/branch-corpora/collation-$c.txt
    done
    export BENCH_BRANCH_CORPORA=$ROOT/$W/branch-corpora
fi
c++ -std=c++17 -O2 -o $W/icu_bench Tests/Benchmark/ICU4C/bench.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
Tests/Benchmark/.build/release/Benchmark Tests/Benchmark/Corpora "$@" > $W/swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_bench Tests/Benchmark/Corpora "$@" > $W/icu.txt
python3 -I -B - "$W" "$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- Sources || echo +)" \
    "$(sysctl -n machdep.cpu.brand_string), macOS $(sw_vers -productVersion)" "$(swift --version 2>/dev/null | head -1)" \
    > Verification/benchmarks/speed-icu4c.txt <<'PYEND'
import sys, datetime
w, commit, machine, swift = sys.argv[1:5]
def rows(name):
    return {l.split("\t")[0]: l.rstrip("\n").split("\t") for l in open("%s/%s.txt" % (w, name)) if "\t" in l}
ours, theirs = rows("swift"), rows("icu")
# Known differences of output (Verification/known-differences.md): ICU4C breaks Thai, Japanese and Chinese words and
# lines with its dictionaries, which icu4s does not have (Docs/Icu4Swift/Briefing-Segmentation-dictionaries).
known = {"segmentation.word.th", "segmentation.line.th", "segmentation.word.ja", "segmentation.word.zh"}
print("# Tests/Benchmark/run.sh (Tests/Benchmark/method.md), %s, commit %s" % (datetime.date.today(), commit))
print("# %s; %s; ICU4C 80" % (machine, swift))
print("# nanoseconds for one operation, the best of 7 rounds; bar: ICU4C as a Swift app calls it (UTF-8 API, or with the")
print("# conversion); context: ICU4C on UTF-16 made ahead of time; same: the hashes of all outputs agree")
print("# row\ticu4s\tbar\tcontext\ticu4s/bar\ticu4s/context\tsame")
for name, row in ours.items():
    if name not in theirs:
        print("%s\t%s\t-\t-\t-\t-\tno ICU4C row" % (name, row[1])); continue
    t = theirs[name]
    same = "yes" if row[2] == t[3] else ("known difference" if name in known else "NO")
    print("%s\t%s\t%s\t%s\t%.2f\t%.2f\t%s" % (name, row[1], t[1], t[2], float(row[1]) / float(t[1]), float(row[1]) / float(t[2]), same))
PYEND
grep -c "	yes$" Verification/benchmarks/speed-icu4c.txt | sed 's/^/rows with the same output: /'
grep -E "	NO$" Verification/benchmarks/speed-icu4c.txt || true

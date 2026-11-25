#!/bin/bash
# The speed of icu4s against ICU4C 80 on the same operations and inputs (decision 176): collation compare and sort keys,
# normalization, segmentation, a number format and a date-time format (Verification/oracle/icu_bench.cpp and
# "icu4s-verify bench"). Each program runs 3 times; the table has the best of the runs, in nanoseconds per operation.
#     bash Scripts/bench-icu4c.sh            writes Verification/benchmarks/speed-icu4c.txt
set -e
cd "$(dirname "$0")/.."
ICU=experiments/02-icu4c-manifest/work/icu-full
W=work/verify
mkdir -p $W
swift build --product icu4s-verify -c release > /dev/null
c++ -std=c++17 -O2 -o $W/icu_bench Verification/oracle/icu_bench.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
for k in 1 2 3; do
    DYLD_LIBRARY_PATH=$ICU/lib $W/icu_bench Verification/collation-strings.txt Verification/bench-texts.txt > $W/bench-icu-$k.txt
    .build/release/icu4s-verify bench Verification/collation-strings.txt Verification/bench-texts.txt > $W/bench-swift-$k.txt
done
python3 -I -B - $W > Verification/benchmarks/speed-icu4c.txt <<'PYEND'
import sys
w = sys.argv[1]
def best(side):
    rows = {}
    for k in (1, 2, 3):
        for line in open("%s/bench-%s-%d.txt" % (w, side, k)):
            name, ns, checksum = line.rstrip("\n").split("\t")
            rows[name] = min(rows.get(name, (float("inf"), ""))[0], float(ns)), checksum
    return rows
ours, theirs = best("swift"), best("icu")
print("# Scripts/bench-icu4c.sh: nanoseconds for one operation, the best of 3 runs; checksums are the outputs' lengths or")
print("# counts (equal when both write the same; word breaks differ: ICU4C breaks Japanese and Chinese with its dictionary)")
print("# operation\ticu4s\tICU4C\ticu4s/ICU4C\tsame output")
for name in ours:
    print("%s\t%.1f\t%.1f\t%.2f\t%s" % (name, ours[name][0], theirs[name][0], ours[name][0] / theirs[name][0], "yes" if ours[name][1] == theirs[name][1] else "no"))
PYEND
cat Verification/benchmarks/speed-icu4c.txt

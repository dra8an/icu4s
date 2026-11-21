"""Compares 2 files line by line, exactly: the output of icu4s-verify and of an ICU4C program for the same inputs.

    compare_exact.py <ours> <theirs> [--inputs <file>] [--show n]

With --inputs, each line that differs is shown with the line of the inputs that has its number.
"""
import sys

show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
inputs = open(sys.argv[sys.argv.index("--inputs") + 1], encoding="utf-8").read().split("\n") if "--inputs" in sys.argv else None
ours = open(sys.argv[1], encoding="utf-8").read().split("\n")
theirs = open(sys.argv[2], encoding="utf-8").read().split("\n")
if len(ours) != len(theirs):
    print("the 2 files do not have the same number of lines: %d, %d" % (len(ours), len(theirs)))
different = [i for i, (a, b) in enumerate(zip(ours, theirs)) if a != b]
count = sum(1 for line in ours if line)
print("compared: %d lines. The same: %d. Different: %d" % (count, count - len(different), len(different)))
for i in different[:show]:
    if inputs is not None:
        number = ours[i].split("\t", 1)[0]
        if number.isdigit() and int(number) - 1 < len(inputs):
            print("    input:  " + inputs[int(number) - 1])
    print("    ours:   " + ours[i][:300] + "\n    ICU4C:  " + theirs[i][:300])

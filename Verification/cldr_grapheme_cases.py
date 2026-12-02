"""CLDR's test data of grapheme clusters (common/testData/segmentation/graphemeCluster, the files TestSegmenter-*.txt)
as one file for CLDRGraphemeClusterTests: a line for each text, the text and the text with ÷ at its boundaries. The
texts are trimmed (some lines end with a space, with or without a boundary marked before it), and a ÷ at the end is
dropped.

    for f in <cldr>/common/testData/segmentation/graphemeCluster/TestSegmenter-*.txt; do cat $f; echo; done \
        | python3 -I -B cldr_grapheme_cases.py > ../Tests/Golden/cldr-grapheme-clusters.tsv
"""
import sys

for line in sys.stdin:
    line = line.rstrip("\n").lstrip("﻿")
    if not line.strip() or line.startswith("#"):
        continue
    text, marked = line.split(";", 1)
    text, marked = text.strip(), marked.strip().rstrip("÷")
    assert marked.replace("÷", "") == text, (text, marked)
    print(text + "\t" + marked)

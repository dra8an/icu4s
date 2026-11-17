#!/bin/bash
# Prints the icu4s data symbols that the object files of each target ask for
# (the undefined symbols). Usage: tools/needs.sh <build path>
set -e
for dir in $(find "$1/out/Intermediates.noindex" -type d -name '*.build' -path '*-[pt].build' | sort); do
    name=$(basename "$dir" | sed 's/-[pt]\.build$//')
    [ "$name" = "CICUData" ] && continue
    needs=$(find "$dir" -name '*.o' -print0 | xargs -0 nm -u 2>/dev/null | grep -o '_icu4s_[a-z_0-9]*' | sort -u | sed 's/^_icu4s_//' | tr '\n' ' ')
    printf "%-18s %s\n" "$name" "${needs:-(none)}"
done

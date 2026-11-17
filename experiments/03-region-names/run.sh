#!/bin/bash
# Repeats experiment 03 and writes the results to out/results.txt.
# Usage: ./run.sh [path of a CLDR git clone]     (macOS, the Swift toolchain of Xcode, python3)
# The comparison with ICU4C needs the full ICU build of experiment 02. Without it, that step is skipped.
set -e
cd "$(dirname "$0")"
CLDR_CLONE=${1:-../../../cldr}
ICU=../02-icu4c-manifest/work
tool() { python3 -I -B tools/icu4s_data.py "$@"; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
mkdir -p work out

# try <data set> <configuration> <product>: says if the product links.
try() {
    local flags=() out
    [ "$2" = release ] && flags=(-c release)
    out=$(ICU4S_DATA=$1 swift build "${flags[@]}" --build-path .build-$1-$2 --product "$3" 2>&1 | plain)
    if echo "$out" | grep -q 'Build complete'; then echo "$2, data=$1, $3: links"
    else echo "$2, data=$1, $3: DOES NOT LINK"; echo "$out" | grep -E '^  "_|^      ' | cut -c1-140 | sort -u | head -4 | sed 's/^/    /'; fi
}

if [ ! -d work/cldr/common/main ]; then
    mkdir -p work/cldr
    git -C "$CLDR_CLONE" rev-parse release-49 > work/cldr-commit.txt
    git -C "$CLDR_CLONE" archive release-49 common/main common/supplemental/supplementalData.xml | tar -x -C work/cldr
fi

exec > >(tee out/results.txt) 2>&1
swift --version 2>&1 | head -1
echo "CLDR: release-49, commit $(cat work/cldr-commit.txt)"

echo; echo "== 1. The full pack, from the CLDR XML =="
tool generate --cldr work/cldr/common --out work/full.pack
tool emit work/full.pack --api work/full.pack --out Data/full

echo; echo "== 2. Build with the full data (release, no special flags) =="
ICU4S_DATA=full swift build -c release --build-path .build-full-release 2>&1 | plain | grep -E 'error:|Build complete'
FULL=.build-full-release/release
rm -f work/recording.txt
ICU4S_RECORD=work/recording.txt $FULL/RegionsDemo sv es-MX | tee out/demo-full.txt
for app in RegionsDemo NoData; do
    printf "%-12s %9s bytes, holds the table: %s\n" $app "$(stat -f%z $FULL/$app)" "$(nm $FULL/$app | grep -c '_icu4s_names_regions_v1' | sed 's/0/no/; s/1/yes/')"
done

echo; echo "== 3. Every name, compared with ICU4C =="
if [ -f $ICU/icu-full/lib/libicuuc.dylib ]; then
    cc -O2 -o work/icu_regions oracle/icu_regions.c -I$ICU/icu-full/include -L$ICU/icu-full/lib -licuuc -licudata
    python3 -I -B - <<'EOF'
import os, sys
sys.path.insert(0, "tools"); import pack
table = pack.read_pack(open("work/full.pack", "rb").read())[0]
folder = "../02-icu4c-manifest/work/src/icu4c/source/data/region"
icu = {("und" if n[:-4] == "root" else n[:-4].replace("_", "-")) for n in os.listdir(folder) if n.endswith(".txt")}
both = sorted(icu & set(table.parents))
codes = sorted({c for names in table.names.values() for c in names})
open("work/oracle-input.txt", "w").write(" ".join(codes) + "\n" + "\n".join(both) + "\n")
print("locales of ICU4C: %d, of this pack: %d, in both: %d. Region codes: %d" % (len(icu), len(table.parents), len(both), len(codes)))
print("in ICU4C only (alias locales, not in CLDR main): %d" % len(icu - set(table.parents)))
EOF
    $FULL/DumpAll < work/oracle-input.txt > work/names-swift.tsv
    DYLD_LIBRARY_PATH=$ICU/icu-full/lib work/icu_regions < work/oracle-input.txt > work/names-icu.tsv
    echo "names compared: $(wc -l < work/names-swift.tsv | tr -d ' '), different: $(paste -d'|' work/names-swift.tsv work/names-icu.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ')"
else
    echo "skipped: no ICU build in $ICU"
fi

echo; echo "== 4. The two sources of the manifest =="
tool symbols $(find .build-full-release -name '*.o' -path '*RegionsDemo*') --out out/requests-code.json
echo "(the library alone:)"
tool symbols $(find .build-full-release -name '*.o' -path '*ICU4S-t*') --out work/requests-library.json
tool recording work/recording.txt --out out/requests-recording.json
echo "-- the manifest"
tool manifest --symbols out/requests-code.json --recording out/requests-recording.json --out out/manifest.json

echo; echo "== 5. The cut =="
tool cut work/full.pack --manifest out/manifest.json --out work/cut.pack
tool emit work/cut.pack --api work/full.pack --out Data/cut
python3 -I -B - <<'EOF'
import json, sys
sys.path.insert(0, "tools"); import pack
kept = set(pack.read_pack(open("work/cut.pack", "rb").read())[0].parents)
read = set(json.load(open("out/requests-recording.json"))["read from"])
print("check: every locale that the recorded run read a value from is in the cut: %s" % ("yes" if read <= kept else "NO, missing " + " ".join(sorted(read - kept))))
EOF

echo; echo "== 6. Static link with the cut data =="
for product in RegionsDemo NoData NamesFr; do try cut release $product; done
try cut debug RegionsDemo
CUT=.build-cut-release/release
$CUT/RegionsDemo sv es-MX > out/demo-cut.txt
echo "output for the locales of the manifest: $(cmp -s out/demo-full.txt out/demo-cut.txt && echo 'the same as with the full data' || echo DIFFERENT)"
printf "RegionsDemo: %s bytes with the full data, %s bytes with the cut data\n" "$(stat -f%z $FULL/RegionsDemo)" "$(stat -f%z $CUT/RegionsDemo)"

echo; echo "== 7. Locales that are not in the manifest, with the cut data =="
echo "-- cut data"
$CUT/RegionsDemo fr de-AT es-AR | sed 1,2d
echo "-- full data"
$FULL/RegionsDemo fr de-AT es-AR | sed 1,2d

echo; echo "== 8. The component and the data as one shared library =="
for data in full cut; do
    (cd Consumer && ICU4S_DATA=$data swift build -c release --build-path .build-$data 2>&1 | plain | grep -E 'error:|Build complete' > /dev/null)
    lib=Consumer/.build-$data/release/libICU4SShared.dylib
    app=Consumer/.build-$data/release/SharedDemo
    $app sv es-MX > out/shared-$data.txt
    echo "data=$data: library $(stat -f%z $lib) bytes, app $(stat -f%z $app) bytes, output $(cmp -s out/shared-$data.txt out/demo-full.txt && echo 'the same as the static app with the full data' || echo DIFFERENT)"
done
echo "the requests in the linked app:"
tool symbols Consumer/.build-full/release/SharedDemo --out work/requests-shared-app.json

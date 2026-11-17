#!/bin/bash
# Repeats experiment 05 and writes the results to out/results.txt.
# It uses the results of experiments 02 and 03. Run their run.sh first.
set -e
cd "$(dirname "$0")"
HERE=$PWD
E2=../02-icu4c-manifest
E3=../03-region-names
MANIFEST="python3 -I -B ../../manifest/manifest.py"
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
for needed in $E2/work/trace.log $E2/work/app $E2/work/icu-full/lib/libicuuc.dylib $E3/work/full.pack $E3/out/requests-code.json $E3/out/requests-recording.json; do
    [ -e $needed ] || { echo "missing: $needed. Run the run.sh of experiments 02 and 03 first."; exit 1; }
done
mkdir -p work out
exec > >(tee out/results.txt) 2>&1

echo "== 0. The tests of the manifest tool =="
python3 -I -B ../../manifest/test_manifest.py

echo; echo "== 1. Each app writes its manifest, in the same format =="
echo "-- the Swift app of experiment 03 (from the symbols of its code, and a recorded run)"
python3 -I -B swift_adapter.py from-requests --symbols $E3/out/requests-code.json --recording $E3/out/requests-recording.json --out out/swift-app.json
echo "-- the ICU4C app of experiment 02 (from a recorded run)"
python3 -I -B icu4c_adapter.py from-recording $E2/work/trace.log --data $E2/work/src/icu4c/source/data --out out/icu4c-app.json
$MANIFEST check out/swift-app.json out/icu4c-app.json

echo; echo "== 2. One manifest for both apps =="
$MANIFEST merge out/swift-app.json out/icu4c-app.json --out out/device.json

echo; echo "== 3. The ICU4C side: build ICU4C with the data of that manifest =="
python3 -I -B icu4c_adapter.py filters out/device.json --out out/filters.json
if [ ! -f work/icu-cut/lib/libicudata.dylib ] || [ out/filters.json -nt work/icu-cut/lib/libicudata.dylib ] && ! cmp -s out/filters.json work/filters-built.json; then
    rm -rf work/build-cut work/icu-cut && mkdir -p work/build-cut
    ( cd work/build-cut &&
      ICU_DATA_FILTER_FILE="$HERE/out/filters.json" ../../$E2/work/src/icu4c/source/runConfigureICU macOS --disable-tests --disable-samples \
          --disable-extras --disable-layoutex --disable-icuio --prefix="$HERE/work/icu-cut" > configure.log 2>&1 &&
      make -j"$(/usr/sbin/sysctl -n hw.ncpu)" > make.log 2>&1 && make install > install.log 2>&1 )
    cp out/filters.json work/filters-built.json
fi
echo "data library: full $(stat -f%z $E2/work/icu-full/lib/libicudata.80.0.1.dylib) bytes, from the manifest $(stat -f%z work/icu-cut/lib/libicudata.80.0.1.dylib) bytes"
PROFILE=(regions:de regions:ja dates:de collate:de collate:sv currency:fr regions:sv regions:es_MX)
DYLD_LIBRARY_PATH=$E2/work/icu-full/lib $E2/work/app "${PROFILE[@]}" > out/icu4c-full.txt
DYLD_LIBRARY_PATH=work/icu-cut/lib $E2/work/app "${PROFILE[@]}" > out/icu4c-cut.txt
sed 1d out/icu4c-cut.txt
echo "the ICU4C app, the requests of both apps: $(cmp -s out/icu4c-full.txt out/icu4c-cut.txt && echo 'the same output as with the full library' || echo DIFFERENT)"
cmp -s out/icu4c-full.txt out/icu4c-cut.txt || diff out/icu4c-full.txt out/icu4c-cut.txt || true

echo; echo "== 4. The Swift side: cut the pack with the same manifest =="
python3 -I -B swift_adapter.py cut $E3/work/full.pack --manifest out/device.json --out work/device.pack
python3 -I -B $E3/tools/icu4s_data.py emit work/device.pack --api $E3/work/full.pack --out $E3/Data/device > /dev/null
[ -d $E3/Data/full ] || python3 -I -B $E3/tools/icu4s_data.py emit $E3/work/full.pack --api $E3/work/full.pack --out $E3/Data/full > /dev/null
for data in full device; do
    for product in RegionsDemo DumpAll; do
        (cd $E3 && ICU4S_DATA=$data swift build -c release --build-path "$HERE/work/swift-$data" --product $product 2>&1 | plain | grep -E 'error:' || true)
    done
    work/swift-$data/release/RegionsDemo sv es-MX > out/swift-$data.txt
done
cat out/swift-device.txt
echo "the Swift app: $(cmp -s out/swift-full.txt out/swift-device.txt && echo 'the same output as with the full data' || echo DIFFERENT)"
echo "the Swift app: $(stat -f%z work/swift-full/release/RegionsDemo) bytes with the full data, $(stat -f%z work/swift-device/release/RegionsDemo) bytes with the data of the manifest"

echo; echo "== 5. Both sides, cut by the one manifest, give the same region names =="
python3 -I -B - <<'EOF'
import json, sys
sys.path.insert(0, "../../manifest"); sys.path.insert(0, "../03-region-names/tools")
import manifest as M, pack
device = M.load("out/device.json")
locales = sorted(M.effective_locales(device, "names/regions"))
table = pack.read_pack(open("../03-region-names/work/full.pack", "rb").read())[0]
codes = sorted({code for names in table.names.values() for code in names})
open("work/compare-input.txt", "w").write(" ".join(codes) + "\n" + "\n".join(locales) + "\n")
print("locales of names/regions in the manifest: %s. Region codes: %d" % (" ".join(locales), len(codes)))
EOF
cc -O2 -o work/icu_regions $E3/oracle/icu_regions.c -I$E2/work/icu-full/include -L$E2/work/icu-full/lib -licuuc -licudata
work/swift-device/release/DumpAll < work/compare-input.txt > work/names-swift-cut.tsv
DYLD_LIBRARY_PATH=work/icu-cut/lib work/icu_regions < work/compare-input.txt > work/names-icu4c-cut.tsv
DYLD_LIBRARY_PATH=$E2/work/icu-full/lib work/icu_regions < work/compare-input.txt > work/names-icu4c-full.tsv
echo "names compared: $(wc -l < work/names-swift-cut.tsv | tr -d ' ')"
echo "Swift with cut data against ICU4C with cut data: $(paste -d'|' work/names-swift-cut.tsv work/names-icu4c-cut.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ') different"
echo "ICU4C with cut data against ICU4C with full data: $(paste -d'|' work/names-icu4c-cut.tsv work/names-icu4c-full.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ') different"

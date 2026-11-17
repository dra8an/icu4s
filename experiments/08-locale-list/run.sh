#!/bin/bash
# Repeats experiment 08 and writes the results to out/results.txt.
# Usage: ./run.sh [path of a CLDR git clone]     (macOS, the Swift toolchain of Xcode, python3)
# It uses the region names table of experiment 06 and the table layout of experiment 07 (files of those folders).
# The comparison with ICU4C needs the full ICU build of experiment 02. Without it, that step is skipped,
# and the list of locales is the file data/icu-locales.txt as it is.
cd "$(dirname "$0")"
CLDR_CLONE=${1:-../../../cldr}
ICU=../02-icu4c-manifest/work
PACK=ICU4SKit/Data/full.pack
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
tool() { local package=$1 target=$2; shift 2; python3 -I -B tools/icu_data.py "$@" --package "$package" --data-target "$target" --pack $PACK; }
build() { (cd "$1" && swift build -c release 2>&1 | plain | grep -E 'Undefined symbols|^  "_|Build complete|error: [^L]' | grep -v 'linker command failed' | cut -c1-150 | head -6); }
copy_app() { rm -rf "work/$1" && rsync -a --exclude .build DemoApp/ "work/$1/" && sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|' "work/$1/Package.swift"; }
mkdir -p out work

if [ ! -d work/cldr/common/main ]; then
    mkdir -p work/cldr
    git -C "$CLDR_CLONE" rev-parse release-49 > work/cldr-commit.txt
    git -C "$CLDR_CLONE" archive release-49 common/main common/supplemental/supplementalData.xml | tar -x -C work/cldr
fi

exec > >(tee out/results.txt) 2>&1
swift --version 2>&1 | head -1
echo "CLDR: release-49, commit $(cat work/cldr-commit.txt)"

echo; echo "== 1. The full pack: the locales that ICU ships, one list of locales, 2 tables =="
if [ -d $ICU/src/icu4c/source/data/locales ]; then
    python3 -I -B tools/icu_locales.py $ICU/src/icu4c/source/data/locales work/cldr/common/main data/icu-locales.txt
fi
python3 -I -B tools/make_pack.py --cldr work/cldr/common --regions ../06-build-flow/ICU4SKit/Data/full.pack --locales data/icu-locales.txt --out $PACK
python3 -I -B tools/icu_data.py header --pack $PACK --out ICU4SKit/Sources/CICU4SData/include/CICU4SData.h

echo; echo "== 2. The Swift component with the full data, against ICU4C =="
rm -rf Verify/icu-data.manifest.json Verify/Sources/VerifyICUData
tool Verify VerifyICUData update | grep -E '^data|^note' | cut -c1-200
build Verify
python3 -I -B - $ICU/src/icu4c/source/data/region <<'EOF'
import os, sys
sys.path.insert(0, "tools")
import tables
full = tables.read_pack("ICU4SKit/Data/full.pack")
regions = full.tables["names/regions"]
open("work/locales.txt", "w").write("\n".join(sorted(full.locales.parents)) + "\n")
# ICU4C has no calendar "generic".
open("work/calendars.txt", "w").write(" ".join(sorted(name for name in tables.CALENDARS if name != "generic")) + "\n")
# The region names: only the locales that ICU ships region names for, as in experiment 03.
shipped = {"und" if name == "root.txt" else name[:-4].replace("_", "-") for name in os.listdir(sys.argv[1])} if os.path.isdir(sys.argv[1]) else set()
codes = sorted(tables.region_text(key) for key in {key for entries in regions.entries.values() for key in entries})
open("work/regions-input.txt", "w").write(" ".join(codes) + "\n" + "\n".join(sorted(set(full.locales.parents) & shipped)) + "\n")
EOF
read -r -a CALENDARS < work/calendars.txt
if [ -f $ICU/icu-full/lib/libicui18n.dylib ]; then
    c++ -std=c++17 -O2 -o work/icu_dates oracle/icu_dates.cpp -I$ICU/icu-full/include -L$ICU/icu-full/lib -licui18n -licuuc -licudata
    cc -O2 -o work/icu_regions ../03-region-names/oracle/icu_regions.c -I$ICU/icu-full/include -L$ICU/icu-full/lib -licuuc -licudata
    Verify/.build/release/DumpDates "${CALENDARS[@]}" < work/locales.txt > work/dates-swift.txt
    DYLD_LIBRARY_PATH=$ICU/icu-full/lib work/icu_dates "${CALENDARS[@]}" < work/locales.txt > work/dates-icu.txt
    echo "-- dates/names"
    python3 -I -B tools/compare.py work/dates-swift.txt work/dates-icu.txt --icu-locales $ICU/src/icu4c/source/data/locales
    Verify/.build/release/DumpRegions < work/regions-input.txt > work/regions-swift.tsv
    DYLD_LIBRARY_PATH=$ICU/icu-full/lib work/icu_regions < work/regions-input.txt > work/regions-icu.tsv
    echo "-- names/regions"
    echo "names compared: $(wc -l < work/regions-swift.tsv | tr -d ' '). Different: $(paste -d'|' work/regions-swift.tsv work/regions-icu.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ')"
else
    echo "no ICU build in $ICU: the comparison is skipped"
fi

echo; echo "== 3. The demo app: its code names the locale .de and the calendar .gregorian =="
rm -rf DemoApp/.build DemoApp/icu-data.manifest.json DemoApp/Sources/DemoAppICUData
tool DemoApp DemoAppICUData update
build DemoApp
DemoApp/.build/release/DemoApp ja sv es-MX de-DE de-AT es-AR fr | tee out/demo-cut.txt
echo "the app: $(stat -f%z DemoApp/.build/release/DemoApp) bytes"
tool DemoApp DemoAppICUData check; echo "exit code: $?"

echo; echo "== 4. What the one list of locales saves =="
python3 -I -B tools/measure.py $PACK ../07-date-names/tools/tables.py

echo; echo "== 5. Cuts against the full data, for every locale of the list =="
python3 -I -B tools/check_cut.py $PACK

echo; echo "== 6. The code starts to use the Japanese calendar, and nobody runs the update =="
copy_app StaleApp
echo 'show(ICUDateNames.table.names(for: .japanese, in: .ja))' >> work/StaleApp/Sources/DemoApp/main.swift
echo "-- the normal build"
build work/StaleApp
echo "-- the check for CI"
tool work/StaleApp DemoAppICUData check; echo "exit code: $?"
echo "-- the update, then the build"
tool work/StaleApp DemoAppICUData update | grep -v '^note'
build work/StaleApp
work/StaleApp/.build/release/DemoApp | tail -1

echo; echo "== 7. An app that takes a calendar at run time =="
copy_app RunTimeApp
cat >> work/RunTimeApp/Sources/DemoApp/main.swift <<'EOF'
for calendar in ["japanese", "hebrew"] {
    if let names = ICUDateNames.table.names(forCalendarIdentifier: calendar, inLocaleIdentifier: "ja") {
        show(names)
    } else {
        print("\(calendar): the data does not have this calendar")
    }
}
EOF
echo "-- with no list of calendars"
tool work/RunTimeApp DemoAppICUData update; echo "exit code: $?"
echo "-- with a list in the configuration: gregorian and japanese"
echo '{"locales": ["sv", "es-MX"], "keys": {"calendar": ["gregorian", "japanese"]}}' > work/RunTimeApp/icu-data.json
tool work/RunTimeApp DemoAppICUData update | grep -E '^  [+~]|^data: dates' | cut -c1-200
build work/RunTimeApp
work/RunTimeApp/.build/release/DemoApp | tail -2
echo "-- with all calendars asked for in the configuration"
echo '{"locales": ["sv", "es-MX"], "keys": {"calendar": ["*"]}}' > work/RunTimeApp/icu-data.json
tool work/RunTimeApp DemoAppICUData update | grep -E '^  [+~]|^data: dates' | cut -c1-200
build work/RunTimeApp
work/RunTimeApp/.build/release/DemoApp | tail -2

echo; echo "== 8. The same check as a SwiftPM plugin =="
(cd DemoApp && swift package --allow-writing-to-package-directory icu-data check 2>&1 | plain | grep -v '^note' | cut -c1-170 | tail -2; echo "exit code: ${PIPESTATUS[0]}")

echo; echo "== 9. A table that is not of the same data set as the list of locales =="
copy_app MixedApp
echo '{"locales": ["fr"]}' > work/MixedApp/icu-data.json
tool work/MixedApp DemoAppICUData update > /dev/null
cp DemoApp/Sources/DemoAppICUData/dates_names.c work/MixedApp/Sources/DemoAppICUData/dates_names.c
build work/MixedApp
work/MixedApp/.build/release/DemoApp > /dev/null 2>&1; echo "the release build stops with exit code $?"
(cd work/MixedApp && swift build 2>&1 | plain | grep -E 'error' | head -3)
echo "the debug build says: $(work/MixedApp/.build/debug/DemoApp 2>&1 | grep -o 'Precondition failed.*' | head -1)"

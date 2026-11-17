#!/bin/bash
# Repeats every measure of this experiment and writes the results to out/results.txt.
# Usage: ./run.sh    (macOS, the default Swift toolchain of Xcode)
cd "$(dirname "$0")"
mkdir -p out
exec > >(tee out/results.txt) 2>&1

plain() { sed 's/\x1b\[[0-9;]*m//g'; }

# try <data set> <configuration> <build path> <product> [folder]
try() {
    local data=$1 cfg=$2 path=$3 product=$4 dir=${5:-.}
    local out
    if [ "$cfg" = release ]; then
        out=$(cd "$dir" && ICU4S_DATA=$data swift build -c release --build-path "$path" --product "$product" 2>&1 | plain)
    else
        out=$(cd "$dir" && ICU4S_DATA=$data swift build --build-path "$path" --product "$product" 2>&1 | plain)
    fi
    if echo "$out" | grep -q 'Build complete'; then
        echo "$cfg, data=$data, $product: links. Output: $("$dir/$path/$cfg/$product")"
    else
        echo "$cfg, data=$data, $product: DOES NOT LINK"
        echo "$out" | grep -E '^  "_|^      ' | cut -c1-150 | sort -u | head -6 | sed 's/^/    /'
    fi
}

swift --version 2>&1 | head -1
python3 -I -B tools/gen_tables.py Sources/CICUData

echo; echo "== 1. Full data, release, no special flags =="
swift build -c release --build-path .build-release 2>&1 | plain | grep -E 'error:|Build complete'
echo "-- the tables and locale anchors in each app"
tools/tables.sh .build-release/release
echo "-- the data symbols that the object files of each target ask for"
tools/needs.sh .build-release

echo; echo "== 2. Full data, debug =="
swift build --build-path .build-debug 2>&1 | plain | grep -E 'error:|Build complete'
echo "-- the data symbols that the object files of each target ask for"
tools/needs.sh .build-debug

echo; echo "== 3. Data cut to the Gregorian table, static link =="
for cfg in release debug; do
    for product in AppCNone AppCGregorian AppCDynamic AppSwiftNone AppSwiftGregorian AppInlinableNone AppGenericHebrew; do
        try gregorian $cfg .build-cut-$cfg $product
    done
done
echo "-- the tables in the cut release apps"
tools/tables.sh .build-cut-release/release

echo; echo "== 4. The engine and the data as one shared library =="
for data in full gregorian; do
    for product in SharedGregorian SharedHebrew; do
        try $data release .build-$data $product Consumer
    done
    lib=Consumer/.build-$data/release/libICU4SShared.dylib
    echo "library, data=$data: $(stat -f%z $lib) bytes, tables: $(strings -a $lib | grep -o 'ICU4S-TABLE:[a-z_]*' | sort -u | sed 's/ICU4S-TABLE://' | tr '\n' ' ')"
done
for app in SharedGregorian SharedHebrew; do
    f=Consumer/.build-full/release/$app
    echo "$app: tables inside the app: $(strings -a $f | grep -c 'ICU4S-TABLE'), asks the library for: $(nm -u $f | grep -o '_icu4s_[a-z_0-9]*' | sed 's/^_icu4s_//' | tr '\n' ' ')"
done

echo; echo "== 5. An app linked against the full library, started with the cut library =="
rm -rf Consumer/swap && mkdir -p Consumer/swap
cp Consumer/.build-full/release/SharedGregorian Consumer/.build-full/release/SharedHebrew Consumer/.build-gregorian/release/libICU4SShared.dylib Consumer/swap/
(cd Consumer/swap && ./SharedGregorian; ./SharedHebrew 2>&1 | sed 's/<[0-9A-F-]*> //; s|/.*/||' | head -3)

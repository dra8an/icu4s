#!/bin/bash
# Repeats experiment 02 and writes the results to out/results.txt.
# Usage: ./run.sh [path of an ICU git clone]     (macOS, Xcode command line tools, python3)
# A build that is already in work/ is not made again. Delete work/ to start from nothing.
set -e
cd "$(dirname "$0")"
ICU_CLONE=${1:-../../../icu}
HERE=$PWD
DATA=work/src/icu4c/source/data
PROFILE=(regions:de regions:ja dates:de collate:de collate:sv currency:fr)
OUTSIDE=(regions:fr languages:de dates:ja collate:ja currency:ja dates:fr)
mkdir -p work out

# 1. A clean copy of the ICU source.
if [ ! -d work/src/icu4c ]; then
    mkdir -p work/src
    git -C "$ICU_CLONE" rev-parse HEAD > work/icu-commit.txt
    git -C "$ICU_CLONE" archive HEAD icu4c LICENSE | tar -x -C work/src
fi

# build_icu <name> [configure options]: builds ICU into work/icu-<name>.
# With ICU_DATA_FILTER_FILE set, the data build of ICU reads that filter file.
build_icu() {
    local name=$1; shift
    [ -f work/icu-$name/lib/libicudata.dylib ] && return 0
    rm -rf work/build-$name && mkdir -p work/build-$name
    ( cd work/build-$name &&
      ../src/icu4c/source/runConfigureICU macOS "$@" --disable-tests --disable-samples --disable-extras \
          --disable-layoutex --disable-icuio --prefix="$HERE/work/icu-$name" > configure.log 2>&1 &&
      make -j"$(/usr/sbin/sysctl -n hw.ncpu)" > make.log 2>&1 && make install > install.log 2>&1 )
}

# 2. The full ICU, with tracing. 3. The app, linked against it.
build_icu full --enable-tracing
cc -O2 -Wall -o work/app app/main.c -Iwork/icu-full/include -Lwork/icu-full/lib -licui18n -licuuc -licudata

exec > >(tee out/results.txt) 2>&1
echo "ICU commit: $(cat work/icu-commit.txt)"

echo; echo "== 1. Record what the app reads (full ICU, built with tracing) =="
DYLD_LIBRARY_PATH=work/icu-full/lib ICU4S_RECORD=work/trace.log work/app "${PROFILE[@]}" | tee out/profile-full.txt
echo "recorded: $(wc -l < work/trace.log | tr -d ' ') data accesses, $(grep -v '^resource' work/trace.log | cut -f2 | sort -u | wc -l | tr -d ' ') files"

echo; echo "== 2. The manifest =="
python3 -I -B tools/icu4c_manifest.py collect work/trace.log --data $DATA --out out/manifest.json
python3 -I -B tools/icu4c_manifest.py filters out/manifest.json --level files --out out/filters-files.json
python3 -I -B tools/icu4c_manifest.py filters out/manifest.json --level keys --out out/filters-keys.json

echo; echo "== 3. Build ICU with the data of the manifest =="
for level in files keys; do
    ICU_DATA_FILTER_FILE="$HERE/out/filters-$level.json" build_icu $level
done
for name in full files keys; do
    printf "%-6s data library %11s bytes, code libraries %11s bytes\n" $name \
        "$(stat -f%z work/icu-$name/lib/libicudata.80.0.1.dylib)" \
        "$(( $(stat -f%z work/icu-$name/lib/libicuuc.80.0.1.dylib) + $(stat -f%z work/icu-$name/lib/libicui18n.80.0.1.dylib) ))"
done

echo; echo "== 4. The same app with each library =="
echo "app: $(shasum work/app | cut -c1-12), linked with: $(otool -L work/app | grep -c libicu) ICU libraries by name"
for name in files keys; do
    DYLD_LIBRARY_PATH=work/icu-$name/lib work/app "${PROFILE[@]}" > out/profile-$name.txt
    if diff -q out/profile-full.txt out/profile-$name.txt > /dev/null; then echo "$name: the output is the same as with the full library"; else echo "$name: THE OUTPUT IS DIFFERENT"; diff out/profile-full.txt out/profile-$name.txt || true; fi
    echo "$name: the app loads $(DYLD_PRINT_LIBRARIES=1 DYLD_LIBRARY_PATH=work/icu-$name/lib work/app regions:de 2>&1 | grep -c "work/icu-$name/lib/libicu") ICU libraries from work/icu-$name, $(DYLD_PRINT_LIBRARIES=1 DYLD_LIBRARY_PATH=work/icu-$name/lib work/app regions:de 2>&1 | grep -c 'libicucore') from the system"
done

echo; echo "== 5. Control: requests that are not in the manifest =="
for name in full files keys; do
    echo "-- $name"
    DYLD_LIBRARY_PATH=work/icu-$name/lib work/app "${OUTSIDE[@]}" | sed 1d
done

echo; echo "== 6. The data of each build, by kind =="
for name in full files keys; do
    echo "-- $name"
    python3 -I -B tools/icu4c_manifest.py sizes work/build-$name/data/out/build/icudt80l --data $DATA
done

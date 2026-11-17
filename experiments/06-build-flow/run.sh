#!/bin/bash
# Repeats experiment 06 and writes the results to out/results.txt.
# It uses the full pack of experiment 03 (ICU4SKit/Data/full.pack is a copy of it).
cd "$(dirname "$0")"
HERE=$PWD
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
tool() { local package=$1; shift; python3 -I -B tools/icu_data.py "$@" --package "$package" --data-target DemoAppICUData --pack ICU4SKit/Data/full.pack; }
build() { (cd "$1" && swift build -c release 2>&1 | plain | grep -E 'Undefined symbols|^  "_|referenced from|Build complete|error: [^L]' | grep -v 'linker command failed' | cut -c1-150 | head -6); }
mkdir -p out work
exec > >(tee out/results.txt) 2>&1
swift --version 2>&1 | head -1

echo; echo "== 1. A new app: no manifest and no data yet =="
rm -rf DemoApp/.build DemoApp/icu-data.manifest.json DemoApp/Sources/DemoAppICUData
tool DemoApp update
echo "-- the files that the tool wrote"
(cd DemoApp && ls icu-data.manifest.json Sources/DemoAppICUData/*.c | sed 's/^/   /')

echo; echo "== 2. The normal build, with only that data =="
build DemoApp
DemoApp/.build/release/DemoApp ja sv es-MX de-DE en-Shaw es-AR en-GB fr | tee out/demo-cut.txt
echo "the app: $(stat -f%z DemoApp/.build/release/DemoApp) bytes"

echo; echo "== 3. The check for CI, and an update with nothing new =="
tool DemoApp check; echo "exit code: $?"
tool DemoApp update | head -1

echo; echo "== 4. The code starts to use French, and nobody runs the update =="
rm -rf work/StaleApp && rsync -a --exclude .build DemoApp/ work/StaleApp/
sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|' work/StaleApp/Package.swift
echo 'show(ICUDisplayNames.regions.names(in: .fr))' >> work/StaleApp/Sources/DemoApp/main.swift
echo "-- the normal build"
build work/StaleApp
echo "-- the check for CI"
tool work/StaleApp check; echo "exit code: $?"
echo "-- the update, then the build"
tool work/StaleApp update | grep -v '^note'
build work/StaleApp
work/StaleApp/.build/release/DemoApp | tail -1

echo; echo "== 5. An app that takes a locale at run time and has no list of locales =="
rm -rf work/NoListApp && rsync -a --exclude .build --exclude '*.lproj' --exclude icu-data.json --exclude icu-data.manifest.json DemoApp/ work/NoListApp/
sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|; s|defaultLocalization: "en",||; s|resources: \[.process("Resources")\]||' work/NoListApp/Package.swift
tool work/NoListApp update; echo "exit code: $?"
echo "-- with all locales asked for in the configuration"
echo '{"locales": ["*"]}' > work/NoListApp/icu-data.json
tool work/NoListApp update | grep -E 'manifest|data:' | cut -c1-140

echo; echo "== 6. The cut against the full table, for every locale of CLDR =="
python3 -I -B tools/check_cut.py ICU4SKit/Data/full.pack

echo; echo "== 7. The same commands as a SwiftPM plugin =="
pluginrun() { (cd "$1" && shift && swift package --allow-writing-to-package-directory icu-data "$@" 2>&1 | plain | grep -v '^note' | cut -c1-170 | tail -5; echo "exit code: ${PIPESTATUS[0]}"); }
echo "-- swift package icu-data check"
pluginrun DemoApp check
echo "-- swift package icu-data update, on the app of step 4 before its update"
rm -rf work/PluginStale && rsync -a --exclude .build DemoApp/ work/PluginStale/
sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|' work/PluginStale/Package.swift
echo 'show(ICUDisplayNames.regions.names(in: .fr))' >> work/PluginStale/Sources/DemoApp/main.swift
pluginrun work/PluginStale update
build work/PluginStale
echo "-- swift package icu-data update, on a new app with no folder for its data target"
rm -rf work/PluginFresh && rsync -a --exclude .build --exclude DemoAppICUData --exclude icu-data.manifest.json DemoApp/ work/PluginFresh/
sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|' work/PluginFresh/Package.swift
pluginrun work/PluginFresh update

echo; echo "== 8. A build plugin that writes the data files during the build =="
rm -rf work/PluginBuild && rsync -a --exclude .build DemoApp/ work/PluginBuild/
sed -i '' 's|"../ICU4SKit"|"../../ICU4SKit"|; s|.target(name: "DemoAppICUData"),|.target(name: "DemoAppICUData", plugins: [.plugin(name: "ICUDataBuild", package: "ICU4SKit")]),|' work/PluginBuild/Package.swift
rm work/PluginBuild/Sources/DemoAppICUData/*.c
echo '// The data files of this target are written at build time.' > work/PluginBuild/Sources/DemoAppICUData/placeholder.c
(cd work/PluginBuild && swift build -c release 2>&1 | plain | grep -E 'not enabled|Undefined symbols|Build complete' | sed 's|: /.*/generated/|: .../generated/|' | sort -u | cut -c1-150)
echo "files that the plugin wrote: $(find work/PluginBuild/.build -path '*generated*' -name '*.c' | wc -l | tr -d ' ')"

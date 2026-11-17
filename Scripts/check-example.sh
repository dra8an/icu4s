#!/bin/bash
# Runs the tool on the example app, in the cases that an app developer meets.
# It writes Verification/example.txt. Usage: Scripts/check-example.sh
cd "$(dirname "$0")/.."
ROOT=$PWD
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
swift build 2>&1 | plain | grep -E "error|Build complete"
TOOL=$ROOT/.build/debug/icu4s-data
tool() { local package=$1; shift; $TOOL "$@" --package "$package" --data-target DemoAppICUData; }
build() { (cd "$1" && swift build -c release 2>&1 | plain | grep -E 'Undefined symbols|^  "_|Build complete|error: [^L]' | grep -v 'linker command failed' | sed 's/ ([0-9.]* sec)//' | cut -c1-150 | head -6); }
copy_app() { rm -rf "work/$1" && rsync -a --exclude .build Examples/DemoApp/ "work/$1/"; }
mkdir -p work
exec > >(tee Verification/example.txt) 2>&1

echo "== 1. A new app: its code names the locale .de and the calendar .gregorian =="
rm -rf Examples/DemoApp/.build Examples/DemoApp/icu-data.manifest.json Examples/DemoApp/Sources/DemoAppICUData
tool Examples/DemoApp update
build Examples/DemoApp
Examples/DemoApp/.build/release/DemoApp ja sv es-MX ar-EG de-AT es-AR fr
echo "the app: $(stat -f%z Examples/DemoApp/.build/release/DemoApp) bytes"
tool Examples/DemoApp check; echo "exit code: $?"

echo; echo "== 2. The code starts to use the Japanese calendar, and nobody runs the update =="
copy_app StaleApp
echo 'show(ICUDateNames.table.names(for: .japanese, in: .ja))' >> work/StaleApp/Sources/DemoApp/main.swift
echo "-- the normal build"
build work/StaleApp
echo "-- the check for CI"
tool work/StaleApp check; echo "exit code: $?"
echo "-- the update, then the build"
tool work/StaleApp update | grep -v '^note'
build work/StaleApp
work/StaleApp/.build/release/DemoApp | tail -1

echo; echo "== 3. An app that takes a calendar at run time =="
copy_app RunTimeApp
cat >> work/RunTimeApp/Sources/DemoApp/main.swift <<'SWIFT'
for calendar in ["japanese", "hebrew"] {
    if let names = ICUDateNames.table.names(forCalendarIdentifier: calendar, inLocaleIdentifier: "ja") {
        show(names)
    } else {
        print("\(calendar): the data does not have this calendar")
    }
}
SWIFT
echo "-- with no list of calendars"
tool work/RunTimeApp update; echo "exit code: $?"
echo "-- with a list in the configuration: gregorian and japanese"
echo '{"locales": ["sv", "es-MX"], "keys": {"calendar": ["gregorian", "japanese"]}}' > work/RunTimeApp/icu-data.json
tool work/RunTimeApp update | grep -E '^  [+~]|^data: dates' | cut -c1-200
build work/RunTimeApp
work/RunTimeApp/.build/release/DemoApp | tail -2
echo "-- with all calendars asked for in the configuration"
echo '{"locales": ["sv", "es-MX"], "keys": {"calendar": ["*"]}}' > work/RunTimeApp/icu-data.json
tool work/RunTimeApp update | grep -E '^  [+~]|^data: dates' | cut -c1-200
build work/RunTimeApp
work/RunTimeApp/.build/release/DemoApp | tail -2

echo; echo "== 4. An app that takes a locale at run time and has no list of locales =="
rm -rf work/NoListApp && rsync -a --exclude .build --exclude '*.lproj' --exclude icu-data.json --exclude icu-data.manifest.json Examples/DemoApp/ work/NoListApp/
sed -i '' 's|defaultLocalization: "en",||; s|resources: \[.process("Resources")\]||' work/NoListApp/Package.swift
tool work/NoListApp update; echo "exit code: $?"

echo; echo "== 5. The same commands as a SwiftPM plugin =="
(cd Examples/DemoApp && swift package --allow-writing-to-package-directory icu-data check 2>&1 | plain | grep -v '^note' | cut -c1-170 | tail -2; echo "exit code: ${PIPESTATUS[0]}")

echo; echo "== 6. A table that is not of the same data set as the list of locales =="
copy_app MixedApp
echo '{"locales": ["fr"]}' > work/MixedApp/icu-data.json
tool work/MixedApp update > /dev/null
cp Examples/DemoApp/Sources/DemoAppICUData/dates_names.c work/MixedApp/Sources/DemoAppICUData/dates_names.c
(cd work/MixedApp && swift build 2>&1 | plain | grep -E 'error' | head -3)
echo "the debug build says: $(work/MixedApp/.build/debug/DemoApp 2>&1 | grep -o 'Precondition failed.*' | head -1)"

echo; echo "== 7. An app that names a calendar of the product ICU4SCalendars =="
copy_app HebrewApp
echo 'show(ICUDateFormat.tables.formatter(date: .full, calendar: .hebrew, in: .de))' >> work/HebrewApp/Sources/DemoApp/main.swift
tool work/HebrewApp update | grep -E '^  [+~]|in total'
echo "-- without the product: the function of the calendar is missing"
build work/HebrewApp
echo "-- with the product in the dependencies of the app"
sed -i '' 's|dependencies: \[.product(name: "ICU4S", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "ICU4S", package: "icu4s"), .product(name: "ICU4SCalendars", package: "icu4s"), "DemoAppICUData"]|' work/HebrewApp/Package.swift
build work/HebrewApp
work/HebrewApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/HebrewApp/.build/release/DemoApp) bytes"

echo; echo "== 8. An app that takes a time zone at run time =="
copy_app ZoneApp
cat >> work/ZoneApp/Sources/DemoApp/main.swift <<'SWIFT'
let formatter = ICUDateFormat.tables.formatter(pattern: "HH:mm zzzz", calendar: .gregorian, inLocaleIdentifier: "ja")
for identifier in ["Asia/Tokyo", "America/New_York"] {
    if let zone = ICUTimeZones.table.zone(identifier: identifier) {
        print("\(identifier): \(formatter.format(secondsSince1970: moment, in: zone))")
    } else {
        print("\(identifier): the data does not have this time zone")
    }
}
SWIFT
echo "-- with no list of zones"
tool work/ZoneApp update; echo "exit code: $?"
echo "-- with a list in the configuration: Asia/Tokyo"
echo '{"locales": ["sv", "es-MX"], "keys": {"zone": ["Asia/Tokyo"]}}' > work/ZoneApp/icu-data.json
tool work/ZoneApp update | grep -E '^  [+~]|^data: zones|in total' | cut -c1-200
build work/ZoneApp
work/ZoneApp/.build/release/DemoApp | tail -2
echo "-- with all zones asked for in the configuration"
echo '{"locales": ["sv", "es-MX"], "keys": {"zone": ["*"]}}' > work/ZoneApp/icu-data.json
tool work/ZoneApp update | grep -E '^  [+~]|^data: zones|in total' | cut -c1-200
build work/ZoneApp
work/ZoneApp/.build/release/DemoApp | tail -2
echo "the app: $(stat -f%z work/ZoneApp/.build/release/DemoApp) bytes"

echo
echo "== 9. An app that writes amounts of money =="
copy_app MoneyApp
sed -i '' 's|dependencies: \[.product(name: "ICU4S", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "ICU4S", package: "icu4s"), .product(name: "ICU4SNumbers", package: "icu4s"), "DemoAppICUData"]|' work/MoneyApp/Package.swift
sed -i '' 's|^import ICU4S$|import ICU4S\nimport ICU4SNumbers|' work/MoneyApp/Sources/DemoApp/main.swift
cat >> work/MoneyApp/Sources/DemoApp/main.swift <<'SWIFT'
print("de money: " + ICUCurrencyFormat.tables.formatter(currency: .eur, in: .de).format(1234.5))
print("de number: " + ICUNumberFormat.tables.formatter(in: .de).format(1234.5))
SWIFT
echo "-- the code names the currency .eur"
tool work/MoneyApp update | grep -E '^  [+~]|^data: (currencies|numbers|plurals)|in total' | cut -c1-200
build work/MoneyApp
work/MoneyApp/.build/release/DemoApp | tail -2
echo "the app: $(stat -f%z work/MoneyApp/.build/release/DemoApp) bytes"
echo "-- the code takes a currency at run time, with no list of currencies"
echo 'print("money: " + ICUCurrencyFormat.tables.formatter(currencyCode: CommandLine.arguments.last, in: .de).format(5))' >> work/MoneyApp/Sources/DemoApp/main.swift
tool work/MoneyApp update; echo "exit code: $?"
echo "-- with a list in the configuration: USD and JPY"
echo '{"locales": ["sv", "es-MX"], "keys": {"currency": ["USD", "JPY"]}}' > work/MoneyApp/icu-data.json
tool work/MoneyApp update | grep -E '^  [+~]|^data: currencies|in total' | cut -c1-200
build work/MoneyApp
work/MoneyApp/.build/release/DemoApp JPY | tail -1
work/MoneyApp/.build/release/DemoApp CHF | tail -1

echo
echo "== 10. An app that writes numbers with a unit of measure =="
copy_app UnitApp
sed -i '' 's|dependencies: \[.product(name: "ICU4S", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "ICU4S", package: "icu4s"), .product(name: "ICU4SNumbers", package: "icu4s"), .product(name: "ICU4SUnits", package: "icu4s"), "DemoAppICUData"]|' work/UnitApp/Package.swift
sed -i '' 's|^import ICU4S$|import ICU4S\nimport ICU4SNumbers\nimport ICU4SUnits|' work/UnitApp/Sources/DemoApp/main.swift
cat >> work/UnitApp/Sources/DemoApp/main.swift <<'SWIFT'
var long = ICUNumberOptions()
long.currencyWidth = .fullName
print("de unit: " + ICUUnitFormat.tables.formatter(unit: .kilometerPerHour, in: .de).format(120) + ", "
      + ICUUnitFormat.tables.formatter(unit: .meter, long, in: .de).format(1.5))
SWIFT
echo "-- the code names the units .kilometerPerHour and .meter"
tool work/UnitApp update | grep -E '^  [+~]|^data: (units|numbers|plurals)|in total' | cut -c1-200
build work/UnitApp
work/UnitApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/UnitApp/.build/release/DemoApp) bytes"
echo "-- the code takes a unit at run time, with no list of units"
echo 'print("unit: " + ICUUnitFormat.tables.formatter(unitIdentifier: CommandLine.arguments.last, in: .de).format(5))' >> work/UnitApp/Sources/DemoApp/main.swift
tool work/UnitApp update; echo "exit code: $?"
echo "-- with a list in the configuration: liter and celsius"
echo '{"locales": ["sv", "es-MX"], "keys": {"unit": ["liter", "celsius"]}}' > work/UnitApp/icu-data.json
tool work/UnitApp update | grep -E '^  [+~]|^data: units|in total' | cut -c1-200
build work/UnitApp
work/UnitApp/.build/release/DemoApp celsius | tail -1
work/UnitApp/.build/release/DemoApp mile | tail -1

echo
echo "== 11. An app that shows the names of languages and of locales =="
copy_app NamesApp
sed -i '' 's|dependencies: \[.product(name: "ICU4S", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "ICU4S", package: "icu4s"), .product(name: "ICU4SDisplayNames", package: "icu4s"), "DemoAppICUData"]|' work/NamesApp/Package.swift
sed -i '' 's|^import ICU4S$|import ICU4S\nimport ICU4SDisplayNames|' work/NamesApp/Sources/DemoApp/main.swift
cat >> work/NamesApp/Sources/DemoApp/main.swift <<'SWIFT'
print("de languages: " + ["en", "fr", "ja"].map { ICULanguageNames.table.names(in: .de)[$0] ?? "?" }.joined(separator: ", "))
SWIFT
echo "-- the code shows only the names of languages"
tool work/NamesApp update | grep -E '^  [+~]|^data: names|in total' | cut -c1-200
build work/NamesApp
work/NamesApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/NamesApp/.build/release/DemoApp) bytes"
echo "-- the code shows the name of a whole locale: 4 kinds of names"
sed -i '' 's|.product(name: "ICU4SDisplayNames", package: "icu4s"), |.product(name: "ICU4SDisplayNames", package: "icu4s"), .product(name: "ICU4SLocaleNames", package: "icu4s"), |' work/NamesApp/Package.swift
sed -i '' 's|^import ICU4SDisplayNames$|import ICU4SDisplayNames\nimport ICU4SLocaleNames|' work/NamesApp/Sources/DemoApp/main.swift
echo 'print("de locale: " + (ICULocaleDisplayNames.tables.names(in: .de).localeDisplayName("zh-Hant-TW") ?? "?"))' >> work/NamesApp/Sources/DemoApp/main.swift
tool work/NamesApp update | grep -E '^  [+~]|^data: names|in total' | cut -c1-200
build work/NamesApp
work/NamesApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/NamesApp/.build/release/DemoApp) bytes"

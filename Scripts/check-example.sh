#!/bin/bash
# Runs the tool on the example app, in the cases that an app developer meets.
# It writes Verification/example.txt. Usage: Scripts/check-example.sh
# It fails (exit code 1) when a build that should work fails, or a build that should fail works.
cd "$(dirname "$0")/.."
ROOT=$PWD
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
swift build 2>&1 | plain | grep -E "error|Build complete"
[ "${PIPESTATUS[0]}" -eq 0 ] || { echo "FAILED: the build of the library"; exit 1; }
TOOL=$ROOT/.build/debug/icu4s-data
tool() { local package=$1; shift; $TOOL "$@" --package "$package" --data-target DemoAppICUData; }
FAILURES=()
# The release build of an app, with the lines that matter of its output; $? is the exit code of the build.
build_quietly() {
    local out status
    out=$(cd "$1" && swift build -c release 2>&1); status=$?
    printf '%s\n' "$out" | plain | grep -E 'Undefined symbols|^  "_|Build complete|error: [^L]' | grep -v 'linker command failed' | sed 's/ ([0-9.]* sec)//' | cut -c1-150 | head -6
    return $status
}
# A build that must work.
build() { build_quietly "$1" || { echo "FAILED: the build of $1"; FAILURES+=("the build of $1 failed"); }; }
# A build that must fail (the case shows the error that an app developer gets).
build_fails() { if build_quietly "$1"; then echo "FAILED: the build of $1 worked, and should not"; FAILURES+=("the build of $1 worked, and should not"); fi; }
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
echo 'show(CalendarNames(for: .japanese, locale: .ja), "ja")' >> work/StaleApp/Sources/DemoApp/main.swift
echo "-- the normal build"
build_fails work/StaleApp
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
    if let names = CalendarNames(forCalendarIdentifier: calendar, locale: "ja") {
        show(names, "ja")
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
(cd work/MixedApp && swift build 2>&1 | plain | grep -E 'error' | head -3; exit "${PIPESTATUS[0]}") || { echo "FAILED: the debug build of work/MixedApp"; FAILURES+=("the debug build of work/MixedApp failed"); }
echo "the debug build says: $(work/MixedApp/.build/debug/DemoApp 2>&1 | grep -o 'Precondition failed.*' | head -1)"

echo; echo "== 7. An app that names a calendar of the product Calendars =="
copy_app HebrewApp
echo 'show(DatePatternFormatter(date: .full, calendar: .hebrew, locale: .de), "de")' >> work/HebrewApp/Sources/DemoApp/main.swift
tool work/HebrewApp update | grep -E '^  [+~]|in total'
echo "-- without the product: the function of the calendar is missing"
build_fails work/HebrewApp
echo "-- with the product in the dependencies of the app"
sed -i '' 's|dependencies: \[.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), .product(name: "Calendars", package: "icu4s"), "DemoAppICUData"]|' work/HebrewApp/Package.swift
build work/HebrewApp
work/HebrewApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/HebrewApp/.build/release/DemoApp) bytes"

echo; echo "== 8. An app that takes a time zone at run time =="
copy_app ZoneApp
cat >> work/ZoneApp/Sources/DemoApp/main.swift <<'SWIFT'
let formatter = DatePatternFormatter(pattern: "HH:mm zzzz", calendar: .gregorian, locale: "ja")
for identifier in ["Asia/Tokyo", "America/New_York"] {
    if let zone = TimeZoneRules(identifier: identifier) {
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
sed -i '' 's|dependencies: \[.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "NumberSkeletons", package: "icu4s"), "DemoAppICUData"]|' work/MoneyApp/Package.swift
sed -i '' 's|^import Core$|import Core\nimport Numbers\nimport Currencies\nimport NumberSkeletons|' work/MoneyApp/Sources/DemoApp/main.swift
cat >> work/MoneyApp/Sources/DemoApp/main.swift <<'SWIFT'
print("de money: " + NumberOptionsFormatter(currency: .eur, locale: .de).format(1234.5))
print("de number: " + NumberOptionsFormatter(locale: .de).format(1234.5))
SWIFT
echo "-- the code names the currency .eur"
tool work/MoneyApp update | grep -E '^  [+~]|^data: (currencies|numbers|plurals)|in total' | cut -c1-200
build work/MoneyApp
work/MoneyApp/.build/release/DemoApp | tail -2
echo "the app: $(stat -f%z work/MoneyApp/.build/release/DemoApp) bytes"
echo "-- the code takes a currency at run time, with no list of currencies"
echo 'print("money: " + NumberOptionsFormatter(currencyCode: CommandLine.arguments.last, locale: .de).format(5))' >> work/MoneyApp/Sources/DemoApp/main.swift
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
sed -i '' 's|dependencies: \[.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Units", package: "icu4s"), .product(name: "NumberSkeletons", package: "icu4s"), "DemoAppICUData"]|' work/UnitApp/Package.swift
sed -i '' 's|^import Core$|import Core\nimport Numbers\nimport Units\nimport NumberSkeletons|' work/UnitApp/Sources/DemoApp/main.swift
cat >> work/UnitApp/Sources/DemoApp/main.swift <<'SWIFT'
var long = NumberOptions()
long.currencyWidth = .fullName
print("de unit: " + NumberOptionsFormatter(unit: .kilometerPerHour, locale: .de).format(120) + ", "
      + NumberOptionsFormatter(unit: .meter, long, locale: .de).format(1.5))
SWIFT
echo "-- the code names the units .kilometerPerHour and .meter"
tool work/UnitApp update | grep -E '^  [+~]|^data: (units|numbers|plurals)|in total' | cut -c1-200
build work/UnitApp
work/UnitApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/UnitApp/.build/release/DemoApp) bytes"
echo "-- the code takes a unit at run time, with no list of units"
echo 'print("unit: " + NumberOptionsFormatter(unitIdentifier: CommandLine.arguments.last, locale: .de).format(5))' >> work/UnitApp/Sources/DemoApp/main.swift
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
sed -i '' 's|dependencies: \[.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), .product(name: "DisplayNames", package: "icu4s"), "DemoAppICUData"]|' work/NamesApp/Package.swift
sed -i '' 's|^import Core$|import Core\nimport DisplayNames|' work/NamesApp/Sources/DemoApp/main.swift
cat >> work/NamesApp/Sources/DemoApp/main.swift <<'SWIFT'
print("de languages: " + ["en", "fr", "ja"].map { CodeNames(languages: DisplayNameOptions(), locale: .de)[$0] ?? "?" }.joined(separator: ", "))
SWIFT
echo "-- the code shows only the names of languages"
tool work/NamesApp update | grep -E '^  [+~]|^data: names|in total' | cut -c1-200
build work/NamesApp
work/NamesApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/NamesApp/.build/release/DemoApp) bytes"
echo "-- the code shows the name of a whole locale: 4 kinds of names"
sed -i '' 's|.product(name: "DisplayNames", package: "icu4s"), |.product(name: "DisplayNames", package: "icu4s"), .product(name: "LocaleNames", package: "icu4s"), |' work/NamesApp/Package.swift
sed -i '' 's|^import DisplayNames$|import DisplayNames\nimport LocaleNames|' work/NamesApp/Sources/DemoApp/main.swift
echo 'print("de locale: " + (LocaleNamesFormatter(locale: .de).localeDisplayName("zh-Hant-TW") ?? "?"))' >> work/NamesApp/Sources/DemoApp/main.swift
tool work/NamesApp update | grep -E '^  [+~]|^data: names|in total' | cut -c1-200
build work/NamesApp
work/NamesApp/.build/release/DemoApp | tail -1
echo "the app: $(stat -f%z work/NamesApp/.build/release/DemoApp) bytes"

echo
echo "== 12. An app of the new building blocks (decisions 108, 109, 112): one form of each call, values at run time =="
copy_app FieldSetApp
sed -i '' 's|dependencies: \[.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "DatePatterns", package: "icu4s"), .product(name: "Dates", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), .product(name: "Units", package: "icu4s"), "DemoAppICUData"]|' work/FieldSetApp/Package.swift
sed -i '' 's|^import Core$|import Core\nimport Dates\nimport DateTimeFormats\nimport Numbers\nimport Currencies\nimport Units|' work/FieldSetApp/Sources/DemoApp/main.swift
cat >> work/FieldSetApp/Sources/DemoApp/main.swift <<'SWIFT'
// The locale, the currency, the unit and the zone of the last 4 arguments, at run time; else the same values as literals.
let given = Array(CommandLine.arguments.dropFirst())
let (place, money, unit, zone) = given.count == 4 ? (given[0], given[1], given[2], given[3]) : ("de", "EUR", "meter", "Europe/Berlin")
let day = try! PlainDate(year: .extended(2025), month: .new(1), day: 5, calendar: Gregorian())
print("\(place) field set: " + DateTimeFormatter(.yearMonthDayWeekday(.long), locale: place).format(day))
let zoned = ZonedDateTime(secondsSince1970: moment, zone: zone, calendar: Gregorian())
print("\(place) zoned: " + DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: place).format(zoned))
var price = DecimalNumber("1234.5")!
price.round(at: -2)
print("\(place) number: " + DecimalFormatter(locale: place).format(price) + ", money: " + CurrencyFormatter(currency: money, locale: place).format(price))
let units = UnitsFormatter(unit: unit, width: .long, locale: place)
print("\(place) unit: " + units.format(DecimalNumber(5)))
SWIFT
echo "-- nothing lists the values that the code takes at run time"
tool work/FieldSetApp update | grep -E '^note|^data: (currencies|units|zones|dates)|in total' | cut -c1-200
build work/FieldSetApp
work/FieldSetApp/.build/release/DemoApp | tail -4
work/FieldSetApp/.build/release/DemoApp ja JPY kilometer-per-hour Asia/Tokyo | tail -4
echo "-- values that the data does not have: a zone, a unit, a locale"
work/FieldSetApp/.build/release/DemoApp en-IN INR parsec Asia/Kolkata | tail -4
echo "the app: $(stat -f%z work/FieldSetApp/.build/release/DemoApp) bytes"

echo; echo "== 13. An app that lists a product it does not use (decision 181) =="
copy_app UnusedProductApp
sed -i '' 's|.product(name: "DatePatterns", package: "icu4s"), "DemoAppICUData"\]|.product(name: "DatePatterns", package: "icu4s"), .product(name: "Collation", package: "icu4s"), "DemoAppICUData"]|' work/UnusedProductApp/Package.swift
NOTE=$(tool work/UnusedProductApp update | grep 'lists the product')
echo "$NOTE" | cut -c1-200
[ "$(echo "$NOTE" | grep -c 'the product Collation,')" = 1 ] || { echo "FAILED: no note of the unused product Collation"; FAILURES+=("no note of the unused product Collation"); }

echo; echo "== 14. A package with 2 executables: one update reads the code of both (D1, 2026-11-24) =="
copy_app TwoAppsApp
# No data yet, so that the first link of the scan build fails, as in a new package.
find work/TwoAppsApp/Sources/DemoAppICUData -name '*.c' -delete; rm -f work/TwoAppsApp/icu-data.manifest.json
echo '// The data tool writes the data here.' > work/TwoAppsApp/Sources/DemoAppICUData/placeholder.c
mkdir -p work/TwoAppsApp/Sources/SecondApp
cat > work/TwoAppsApp/Sources/SecondApp/main.swift <<'SWIFT'
import Core
import Numbers
import Currencies
print(CurrencyFormatter(currency: .jpy, locale: .ja).format(DecimalNumber(1500)))
SWIFT
perl -i -pe 's|^(\s+)\.target\(name: "DemoAppICUData"|$1.executableTarget(name: "SecondApp", dependencies: [.product(name: "Core", package: "icu4s"), .product(name: "Numbers", package: "icu4s"), .product(name: "Currencies", package: "icu4s"), "DemoAppICUData"]),\n$1.target(name: "DemoAppICUData"|' work/TwoAppsApp/Package.swift
tool work/TwoAppsApp update | grep -E '^  \+ currency|^icu-data:' | cut -c1-120
(cd work/TwoAppsApp && swift build 2>&1 | plain | grep -E 'error|Undefined' | head -3; exit "${PIPESTATUS[0]}") || { echo "FAILED: the build of work/TwoAppsApp"; FAILURES+=("the build of work/TwoAppsApp failed"); }
echo "the second app says: $(work/TwoAppsApp/.build/debug/SecondApp)"

echo; echo "== 15. A numbering system written by rules, listed in icu-data.json (question 39, 2026-11-24) =="
copy_app RuleSystemApp
cat >> work/RuleSystemApp/Sources/DemoApp/main.swift <<'SWIFT'
import NumberSkeletons
print("hant: " + NumberOptionsFormatter(style: .decimal, locale: "zh-u-nu-hant").format(1234))
SWIFT
perl -i -pe 's|\.product\(name: "DatePatterns", package: "icu4s"\), "DemoAppICUData"\]|.product(name: "DatePatterns", package: "icu4s"), .product(name: "NumberSkeletons", package: "icu4s"), .product(name: "RuleNumbers", package: "icu4s"), "DemoAppICUData"]|' work/RuleSystemApp/Package.swift
echo "-- not listed: the note, and Latin digits"
tool work/RuleSystemApp update | grep -E 'lists no numbering system' | cut -c1-120
echo '{"locales": ["zh"], "keys": {"numbering-system": ["hant"]}}' > work/RuleSystemApp/icu-data.json
echo "-- listed: the rules ship"
tool work/RuleSystemApp update | grep -E 'written by rules' | cut -c1-120
build work/RuleSystemApp
work/RuleSystemApp/.build/release/DemoApp | grep '^hant'
[ "$(work/RuleSystemApp/.build/release/DemoApp | grep '^hant')" = "hant: 一千二百三十四" ] || { echo "FAILED: hant"; FAILURES+=("the rules of hant did not ship"); }
echo '{"keys": {"numbering-system": ["klingon"]}}' > work/RuleSystemApp/icu-data.json
echo "-- a name that is not a numbering system"
tool work/RuleSystemApp update 2>&1 | grep -E 'not a numbering system' | cut -c1-120

echo; echo "== 16. An app that takes a locale at run time with the keyword rg, and lists no region (group D point 73, 2026-11-24) =="
copy_app RegionKeywordApp
cat >> work/RegionKeywordApp/Sources/DemoApp/main.swift <<'SWIFT'
import Dates
import DateTimeFormats
// The locale at run time: en-US with the region preferences of Great Britain (24 hours).
let rgLocale = CommandLine.arguments.last ?? "en-US-u-rg-gbzzzz"
print("rg time: " + DateTimeFormatter(TimeFieldSet.time(), locale: rgLocale).format(try! PlainTime(hour: 14, minute: 30)))
SWIFT
perl -i -pe 's|\.product\(name: "DatePatterns", package: "icu4s"\), "DemoAppICUData"\]|.product(name: "DatePatterns", package: "icu4s"), .product(name: "Dates", package: "icu4s"), .product(name: "DateTimeFormats", package: "icu4s"), "DemoAppICUData"]|' work/RegionKeywordApp/Package.swift
echo "-- the note, and all regions ship"
tool work/RegionKeywordApp update | grep -E 'preferences of all regions|regions/preferences' | cut -c1-140
build work/RegionKeywordApp
work/RegionKeywordApp/.build/release/DemoApp en-US-u-rg-gbzzzz | grep '^rg time'
[ "$(work/RegionKeywordApp/.build/release/DemoApp en-US-u-rg-gbzzzz | grep '^rg time')" = "rg time: 14:30" ] || { echo "FAILED: rg"; FAILURES+=("the keyword rg did not work with no region listed"); }

if [ ${#FAILURES[@]} -gt 0 ]; then
    echo
    echo "FAILED: ${#FAILURES[@]} of the builds did not do what they should:"
    printf '  %s\n' "${FAILURES[@]}"
    exit 1
fi

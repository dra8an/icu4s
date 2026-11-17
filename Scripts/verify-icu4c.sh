#!/bin/bash
# Compares what the library gives with what ICU4C gives, for every locale of the data.
# It writes Verification/results.txt, and the samples of ICU4C output that the tests use (Tests/Golden).
#
# Usage: Scripts/verify-icu4c.sh [prefix of an ICU4C install] [data folder of the ICU source]
# The ICU4C install must have its full data. The defaults are the build of experiment 02.
set -e
cd "$(dirname "$0")/.."
ICU=${1:-experiments/02-icu4c-manifest/work/icu-full}
ICU_DATA=${2:-experiments/02-icu4c-manifest/work/src/icu4c/source/data}
[ -f "$ICU/lib/libicui18n.dylib" ] || { echo "no ICU4C in $ICU"; exit 1; }
W=work/verify
mkdir -p $W Tests/Golden
# The calendars of date formatting beside the Gregorian calendar, and more points in time for them:
# 1868-01-01, the first days of the eras Taisho, Showa, Heisei and Reiwa, the last day of Heisei, 1900-12-31.
OTHER_CALENDARS="iso8601 buddhist roc japanese coptic ethiopic ethiopic-amete-alem indian persian hebrew islamic-civil islamic-tbla islamic-umalqura islamic islamic-rgsa chinese dangi"
# ... and 7 days of 2015 to 2025, for the months of the other calendars.
ERA_STARTS="-3218832000 -1812153600 -1357603200 600220800 1556668800 1556582400 -2177539200 1712000000 1719800000 1727500000 1742000000 1750000000 1594000000 1420070400"
WEEK_PATTERN="Y w W e c F D u"
ZONE_PATTERN="HH:mm z | zzzz | Z | ZZZZ | ZZZZZ | O | OOOO | X | XX | XXX | XXXX | XXXXX | x | xxx | V | VV | VVV | VVVV | v | vvvv"
SAMPLE_ZONES="Europe/Berlin Europe/London America/New_York America/Los_Angeles America/Sao_Paulo Australia/Sydney Asia/Kolkata Asia/Calcutta Asia/Tokyo Asia/Tehran Africa/Cairo Pacific/Apia America/St_Johns Europe/Busingen UTC Etc/GMT+5 US/Pacific Asia/Kathmandu America/Indiana/Knox Europe/Dublin Africa/Casablanca Antarctica/Troll Etc/UTC GMT America/Vancouver America/Phoenix America/Toronto Europe/Kiev Asia/Shanghai Pacific/Honolulu America/Halifax Australia/Perth America/Mexico_City Europe/Istanbul Atlantic/Canary America/Argentina/Buenos_Aires Europe/Lisbon Asia/Kuala_Lumpur"
# 5 January 2024, 14 July 2024, 1970, 1900, 2 April 2006, 27 October 1991, 2038.
ZONE_INSTANTS="1704445623 1720958400 0 -2194711200 1143961200 688546800 2174149845"
SAMPLE="und en en-GB de de-AT fr fr-CA fr-ML es es-MX es-419 es-PY ja zh zh-Hant zh-Hant-HK ar ar-EG he hi th ru ko pt pt-PT sv fa am cs id ckb-IR haw"

swift build -c release --product icu4s-verify 2>&1 | grep -E "error|Build complete" || true
VERIFY=.build/release/icu4s-verify
c++ -std=c++17 -O2 -o $W/icu_dates Verification/oracle/icu_dates.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
cc -O2 -o $W/icu_regions Verification/oracle/icu_regions.c -I$ICU/include -L$ICU/lib -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_format Verification/oracle/icu_format.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_pattern Verification/oracle/icu_pattern.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_offsets Verification/oracle/icu_offsets.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_zones Verification/oracle/icu_zones.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_skeletons Verification/oracle/icu_skeletons.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_resolve Verification/oracle/icu_resolve.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_numbers Verification/oracle/icu_numbers.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_patterns Verification/oracle/icu_patterns.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_units Verification/oracle/icu_units.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_region_currency Verification/oracle/icu_region_currency.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_locale_names Verification/oracle/icu_locale_names.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_convert Verification/oracle/icu_convert.cpp -I$ICU/include -L$ICU/lib -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_plurals Verification/oracle/icu_plurals.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata
c++ -std=c++17 -O2 -o $W/icu_currencies Verification/oracle/icu_currencies.cpp -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata

python3 -I -B - "$ICU_DATA" $W <<'PYEND'
import os, sys
sys.path.insert(0, "DataBuild")
import cldr, tables
data_folder, work = sys.argv[1], sys.argv[2]
full = tables.read_pack("Data/full.pack")
open(work + "/locales.txt", "w").write("\n".join(sorted(full.locales.parents)) + "\n")
# ICU4C has no calendar "generic".
open(work + "/calendars.txt", "w").write(" ".join(sorted(name for name in tables.CALENDARS if name != "generic")) + "\n")
# The region names: only the locales that ICU ships region names for.
shipped = {cldr.locale_of_file(name[:-4]) for name in os.listdir(data_folder + "/region") if name.endswith(".txt")}
regions = full.tables["names/regions"]
# The plain names: a key below 2048. (Above it: the short and variant forms of a name, the context transforms.)
codes = sorted(tables.region_text(key) for key in {key for entries in regions.entries.values() for key in entries if key < 2048})
open(work + "/zones.txt", "w").write("\n".join(full.tables["zones/rules"].strings) + "\n")
open(work + "/regions-input.txt", "w").write(" ".join(codes) + "\n" + "\n".join(sorted(set(full.locales.parents) & shipped)) + "\n")
PYEND
read -r -a CALENDARS < $W/calendars.txt

{
echo "The library against ICU4C. Written by Scripts/verify-icu4c.sh."
echo "ICU4C: $(grep -o 'U_ICU_VERSION "[0-9.]*"' $ICU/include/unicode/uvernum.h | head -1). CLDR of the data build: $(cat work/cldr/commit.txt 2>/dev/null || echo unknown)"
echo
echo "== dates/names =="
$VERIFY dates "${CALENDARS[@]}" < $W/locales.txt > $W/dates-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_dates "${CALENDARS[@]}" < $W/locales.txt > $W/dates-icu.txt
python3 -I -B Verification/compare_date_names.py $W/dates-swift.txt $W/dates-icu.txt --icu-locales "$ICU_DATA/locales"
echo
echo "== names/regions =="
$VERIFY regions < $W/regions-input.txt > $W/regions-swift.tsv
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_regions < $W/regions-input.txt > $W/regions-icu.tsv
echo "names compared: $(wc -l < $W/regions-swift.tsv | tr -d ' '). Different: $(paste -d'|' $W/regions-swift.tsv $W/regions-icu.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ')"
echo
echo "== date formatting: the Gregorian calendar, 4 date styles, medium and short time, and each pair, 16 points in time, UTC =="
python3 -I -B Verification/instants.py > $W/instants.txt
$VERIFY format gregorian $(cat $W/instants.txt) < $W/locales.txt > $W/format-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_format gregorian $(cat $W/instants.txt) < $W/locales.txt > $W/format-icu.txt
python3 -I -B Verification/compare_lines.py $W/format-swift.txt $W/format-icu.txt
# The other calendars: only the date styles. For the time and for the pattern that joins a date and
# a time, ICU takes the patterns of a parent locale in many locales (Verification/known-differences.md).
for CALENDAR in $OTHER_CALENDARS; do
    echo
    echo "== date formatting: the calendar $CALENDAR, 4 date styles, 30 points in time =="
    $VERIFY format $CALENDAR $(cat $W/instants.txt) $ERA_STARTS < $W/locales.txt | grep "	d[0-3]	" > $W/format-$CALENDAR-swift.txt
    DYLD_LIBRARY_PATH=$ICU/lib $W/icu_format $CALENDAR $(cat $W/instants.txt) $ERA_STARTS < $W/locales.txt | grep "	d[0-3]	" > $W/format-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/format-$CALENDAR-swift.txt $W/format-$CALENDAR-icu.txt
done
# The calendars by the moon, day by day, in English: the era, the year, the month, the day, the day of the
# year, the related year, the weeks; for the Chinese calendars also the name of the year and the leap months.
# Each day of some years at a time of day that changes, and each 37th day from the year 601 to 3010.
for CALENDAR in islamic islamic-rgsa chinese dangi; do
    case $CALENDAR in
        islamic*) FIRST=-7305; LAST=32872; DAY_PATTERN="G y-M-d D r Y w W";;                      # 1950 to 2059
        *)        FIRST=-25567; LAST=47482; DAY_PATTERN="G y-M-d D r U MMM LLL MMMMM Y w W";;   # 1900 to 2099
    esac
    python3 -I -B -c "
out = [str(day * 86400 + day * 7919 % 86400) for day in range($FIRST, $LAST)]
out += [str(day * 86400 + day * 104729 % 86400) for day in range(-500000, 380000, 37)]
print('\n'.join(out))" | split -l 6000 - $W/moon-chunk-
    : > $W/days-$CALENDAR-swift.txt; : > $W/days-$CALENDAR-icu.txt
    for CHUNK in $W/moon-chunk-*; do
        echo en | $VERIFY pattern $CALENDAR "$DAY_PATTERN" $(cat $CHUNK) >> $W/days-$CALENDAR-swift.txt
        echo en | DYLD_LIBRARY_PATH=$ICU/lib $W/icu_pattern $CALENDAR "$DAY_PATTERN" $(cat $CHUNK) >> $W/days-$CALENDAR-icu.txt
    done
    rm -f $W/moon-chunk-*
    echo
    echo "== the calendar $CALENDAR day by day: the pattern \"$DAY_PATTERN\", points in time from the year 601 to 3010 =="
    python3 -I -B Verification/compare_lines.py $W/days-$CALENDAR-swift.txt $W/days-$CALENDAR-icu.txt
done
# The week fields: the year of the week, the week of the year and of the month, the day of the week as a number.
python3 -I -B Verification/instants.py --weeks > $W/week-instants.txt
for CALENDAR in gregorian iso8601 hebrew persian islamic-umalqura; do
    echo
    echo "== the pattern \"$WEEK_PATTERN\" in the calendar $CALENDAR, 232 points in time at the starts and ends of years =="
    $VERIFY pattern $CALENDAR "$WEEK_PATTERN" $(cat $W/week-instants.txt) < $W/locales.txt > $W/weeks-$CALENDAR-swift.txt
    DYLD_LIBRARY_PATH=$ICU/lib $W/icu_pattern $CALENDAR "$WEEK_PATTERN" $(cat $W/week-instants.txt) < $W/locales.txt > $W/weeks-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/weeks-$CALENDAR-swift.txt $W/weeks-$CALENDAR-icu.txt
done
echo
echo "== zones/rules: the offset of each zone from UTC, at each hour from 1880 to 2045 =="
$VERIFY offsets -2840140800 2366841600 3600 < $W/zones.txt > $W/offsets-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_offsets -2840140800 2366841600 3600 < $W/zones.txt > $W/offsets-icu.txt
echo "zones: $(wc -l < $W/zones.txt | tr -d ' '). Hours for each zone: 1446384. Changes of the offset that ICU4C finds: $(wc -l < $W/offsets-icu.txt | tr -d ' ')"
echo "the changes that the library finds: $(cmp -s $W/offsets-swift.txt $W/offsets-icu.txt && echo 'the same, at the same hours, with the same offsets' || echo DIFFERENT)"
echo
echo "== a time zone in a pattern: 20 forms (z, Z, O, X, x, V, v), 38 zones, 7 points in time from 1900 to 2038 =="
printf '%s\n' $SAMPLE_ZONES > $W/sample-zones.txt
$VERIFY zones "$ZONE_PATTERN" $W/sample-zones.txt $ZONE_INSTANTS < $W/locales.txt > $W/zones-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_zones "$ZONE_PATTERN" $W/sample-zones.txt $ZONE_INSTANTS < $W/locales.txt > $W/zones-icu.txt
python3 -I -B Verification/compare_lines.py $W/zones-swift.txt $W/zones-icu.txt
echo
echo "== the generic names of a zone (VVVV, v, vvvv): all $(wc -l < $W/zones.txt | tr -d ' ') zones, 3 points in time =="
$VERIFY zones "VVVV | v | vvvv" $W/zones.txt 1704445623 1720958400 688546800 < $W/locales.txt > $W/generic-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_zones "VVVV | v | vvvv" $W/zones.txt 1704445623 1720958400 688546800 < $W/locales.txt > $W/generic-icu.txt
python3 -I -B Verification/compare_lines.py $W/generic-swift.txt $W/generic-icu.txt | cut -c1-300
# Skeletons: the best pattern. In the calendars other than Gregorian, ICU takes the time patterns of a
# parent locale in many locales (Verification/known-differences.md), so the patterns with a time differ there.
for CALENDAR in gregorian japanese hebrew; do
    echo
    echo "== skeletons: the best pattern for $(wc -l < Verification/skeletons.txt | tr -d ' ') skeletons, the calendar $CALENDAR =="
    $VERIFY skeletons $CALENDAR Verification/skeletons.txt < $W/locales.txt > $W/skeletons-$CALENDAR-swift.txt
    DYLD_LIBRARY_PATH=$ICU/lib $W/icu_skeletons $CALENDAR Verification/skeletons.txt < $W/locales.txt > $W/skeletons-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/skeletons-$CALENDAR-swift.txt $W/skeletons-$CALENDAR-icu.txt | cut -c1-400
done
# The day of the month as a name ("1st", "1er"): the 31 days of January 2026.
DAYS=$(python3 -I -B -c "print(' '.join(str(1767268800 + 86400 * d) for d in range(31)))")
for CALENDAR in gregorian japanese hebrew; do
    echo
    echo "== the day of the month as a name: the pattern \"ddd | dddd | d\", 31 days, the calendar $CALENDAR =="
    $VERIFY pattern $CALENDAR "ddd | dddd | d" $DAYS < $W/locales.txt > $W/daynames-$CALENDAR-swift.txt
    DYLD_LIBRARY_PATH=$ICU/lib $W/icu_pattern $CALENDAR "ddd | dddd | d" $DAYS < $W/locales.txt > $W/daynames-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/daynames-$CALENDAR-swift.txt $W/daynames-$CALENDAR-icu.txt | cut -c1-300
done
# Number formatting: skeletons of ICU (precision, rounding, grouping, signs, percent, scientific notation, numbering
# systems) with numbers as decimal texts and as doubles. 2 differences are known (Verification/known-differences.md):
# an exponent of 2 digits in digits outside of the first plane of Unicode, and a number above 10 to the power 34
# rounded to an increment.
echo
echo "== number formatting: $(wc -l < Verification/number-skeletons.txt | tr -d ' ') skeletons, $(wc -l < Verification/numbers.txt | tr -d ' ') numbers =="
$VERIFY numbers Verification/number-skeletons.txt Verification/numbers.txt < $W/locales.txt > $W/numbers-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_numbers Verification/number-skeletons.txt Verification/numbers.txt < $W/locales.txt > $W/numbers-icu.txt
python3 -I -B Verification/compare_lines.py $W/numbers-swift.txt $W/numbers-icu.txt | head -2 | cut -c1-300
python3 -I -B Verification/known_number_differences.py $W/numbers-swift.txt $W/numbers-icu.txt
# Number patterns and the styles of a locale, as ICU4C's DecimalFormat writes them.
echo
echo "== number patterns and styles: $(wc -l < Verification/number-patterns.txt | tr -d ' ') patterns and styles, $(wc -l < Verification/numbers.txt | tr -d ' ') numbers =="
$VERIFY patterns Verification/number-patterns.txt Verification/numbers.txt < $W/locales.txt > $W/patterns-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_patterns Verification/number-patterns.txt Verification/numbers.txt < $W/locales.txt > $W/patterns-icu.txt
python3 -I -B Verification/compare_lines.py $W/patterns-swift.txt $W/patterns-icu.txt | head -2 | cut -c1-300
python3 -I -B Verification/known_number_differences.py $W/patterns-swift.txt $W/patterns-icu.txt
echo
echo "== currencies: the symbol, 3 more symbols, the name, and the name for 6 plural forms, of $(wc -l < Verification/currency-codes.txt | tr -d ' ') currencies =="
$VERIFY currencies Verification/currency-codes.txt < $W/locales.txt > $W/currencies-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_currencies Verification/currency-codes.txt < $W/locales.txt > $W/currencies-icu.txt
python3 -I -B Verification/compare_lines.py $W/currencies-swift.txt $W/currencies-icu.txt | cut -c1-300
# The unit data: the kind units of the pack, value by value, with the unit data files of ICU4C.
echo
echo "== the patterns and names of units, with the data files of ICU4C =="
python3 -I -B Verification/units_icu_data.py Data/full.pack $ICU_DATA/unit | cut -c1-400
python3 -I -B Verification/units_conversion_icu_data.py Data/full.pack $ICU_DATA/misc/units.txt | cut -c1-400
# The display names: the kinds names/languages, names/scripts, names/regions, names/locales, value by value, with
# the language and region data files of ICU4C.
echo
echo "== the display names, with the data files of ICU4C =="
python3 -I -B Verification/names_icu_data.py Data/full.pack $ICU_DATA | cut -c1-400
# Numbers with a unit of measure: every unit of CLDR in 3 widths, and the names of the units.
# ICU4C ships no unit data for sr-Cyrl-ME: it has the texts of Serbian in Latin script (Verification/known-differences.md).
echo
echo "== units: $(wc -l < Verification/units.txt | tr -d ' ') units, 3 widths, $(wc -l < Verification/unit-numbers.txt | tr -d ' ') numbers, and the names =="
$VERIFY units Verification/units.txt Verification/unit-numbers.txt < $W/locales.txt > $W/units-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_units Verification/units.txt Verification/unit-numbers.txt < $W/locales.txt > $W/units-icu.txt
python3 -I -B Verification/compare_lines.py $W/units-swift.txt $W/units-icu.txt | head -2 | cut -c1-300
# Compound units that CLDR does not have as one unit, old names of units, and units that are no units.
# (Not the names: ICU4C gives an empty name for a compound unit, the library gives none.)
echo
echo "== compound units: $(wc -l < Verification/compound-units.txt | tr -d ' ') units, 3 widths, $(wc -l < Verification/unit-numbers.txt | tr -d ' ') numbers =="
$VERIFY units Verification/compound-units.txt Verification/unit-numbers.txt < $W/locales.txt | grep -v "	name	" > $W/cunits-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_units Verification/compound-units.txt Verification/unit-numbers.txt < $W/locales.txt | grep -v "	name	" > $W/cunits-icu.txt
python3 -I -B Verification/compare_lines.py $W/cunits-swift.txt $W/cunits-icu.txt | head -2 | cut -c1-300
# Mixed units ("5 ft, 3 in") and the unit of a region for a usage, as number skeletons.
echo
echo "== mixed units and usage: $(wc -l < Verification/unit-skeletons.txt | tr -d ' ') skeletons, $(wc -l < Verification/unit-skeleton-numbers.txt | tr -d ' ') numbers =="
$VERIFY numbers Verification/unit-skeletons.txt Verification/unit-skeleton-numbers.txt < $W/locales.txt > $W/uskel-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_numbers Verification/unit-skeletons.txt Verification/unit-skeleton-numbers.txt < $W/locales.txt > $W/uskel-icu.txt
python3 -I -B Verification/compare_lines.py $W/uskel-swift.txt $W/uskel-icu.txt | head -2 | cut -c1-300
# The currency of the region of a locale (ucurr_forLocale of ICU4C): every locale, and "und" with each pair of letters as a region.
echo
echo "== the currency of the region of a locale =="
python3 -I -B -c "
import string
print('\n'.join('und-%s%s' % (a, b) for a in string.ascii_uppercase for b in string.ascii_uppercase))" | cat $W/locales.txt - > $W/region-locales.txt
$VERIFY regioncurrency < $W/region-locales.txt > $W/regioncurrency-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_region_currency < $W/region-locales.txt > $W/regioncurrency-icu.txt
python3 -I -B Verification/compare_lines.py $W/regioncurrency-swift.txt $W/regioncurrency-icu.txt | cut -c1-300
# Display names: the names of locales, languages, scripts, regions, variants, keys and key values, with 8 settings
# (dialect names, short names, no substitute, 3 capitalization contexts), in every locale. And the older functions
# (uloc_getDisplayName and its parts), which have no settings.
echo
echo "== display names: $(grep -vc '^u' Verification/locale-name-items.txt) items with 8 settings, $(grep -c '^u' Verification/locale-name-items.txt) items of the older functions =="
$VERIFY localenames Verification/locale-name-items.txt < $W/locales.txt > $W/lnames-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_locale_names Verification/locale-name-items.txt < $W/locales.txt > $W/lnames-icu.txt
python3 -I -B Verification/compare_lines.py $W/lnames-swift.txt $W/lnames-icu.txt | head -3 | cut -c1-300
# Converters with no data: texts, bytes that are not valid, surrogates with no partner; to Unicode and from it; with
# each callback; all at once (with the offsets) and in pieces of 1, 2 and 3.
echo
CONVERTERS=(UTF-8 CESU-8 ISO-8859-1 US-ASCII UTF-16 UTF-16BE UTF-16LE UTF-32 UTF-32BE UTF-32LE "UTF-16,version=1" "UTF-16,version=2" "UTF-16BE,version=1"
            "UTF-16LE,version=1" UTF-7 "UTF-7,version=1" IMAP-mailbox-name BOCU-1 SCSU "SCSU,locale=ja")
echo "== converters with no data: ${#CONVERTERS[@]} converters =="
python3 -I -B Verification/converter_cases.py "${CONVERTERS[@]}" > $W/convert-cases1.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_convert < $W/convert-cases1.txt > $W/convert-icu1.txt
# The way back: what ICU4C wrote, as input (whole, and with a byte changed, left out, cut off).
python3 -I -B Verification/converter_cases.py --back $W/convert-icu1.txt > $W/convert-cases2.txt
cat $W/convert-cases1.txt $W/convert-cases2.txt > $W/convert-cases.txt
$VERIFY convert < $W/convert-cases.txt > $W/convert-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_convert < $W/convert-cases.txt > $W/convert-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-swift.txt $W/convert-icu.txt | cut -c1-300
# The codes of 3 letters in an identifier ("eng-USA"): CLDR's aliases and the 2 lists in ICU4C's code.
python3 -I -B Verification/three_letter_codes.py Data/full.pack $ICU_DATA/../common/uloc.cpp | cut -c1-700
echo
echo "== plural rules: the category of $(wc -l < Verification/plural-numbers.txt | tr -d ' ') numbers, cardinal and ordinal =="
$VERIFY plurals Verification/plural-numbers.txt < $W/locales.txt > $W/plurals-swift.txt
DYLD_LIBRARY_PATH=$ICU/lib $W/icu_plurals Verification/plural-numbers.txt < $W/locales.txt > $W/plurals-icu.txt
python3 -I -B Verification/compare_lines.py $W/plurals-swift.txt $W/plurals-icu.txt | cut -c1-300
} | tee Verification/results.txt
# For the tests: some zones, at each third hour.
printf '%s\n' Europe/Berlin Europe/London America/New_York America/Sao_Paulo Australia/Sydney Australia/Lord_Howe Asia/Kolkata Asia/Kathmandu Asia/Tokyo Asia/Tehran Asia/Gaza Africa/Cairo Africa/Casablanca Pacific/Apia Pacific/Chatham America/St_Johns America/Havana Europe/Dublin Europe/Busingen UTC Etc/GMT+5 US/Pacific Antarctica/Troll | DYLD_LIBRARY_PATH=$ICU/lib $W/icu_offsets -2840140800 2366841600 10800 > Tests/Golden/zone-offsets-icu4c.txt
echo "Tests/Golden/zone-offsets-icu4c.txt: $(wc -l < Tests/Golden/zone-offsets-icu4c.txt | tr -d ' ') lines"

# The samples for the tests: the output of ICU4C for some locales.
python3 -I -B - $W "$SAMPLE" <<'PYEND'
import sys
work, sample = sys.argv[1], set(sys.argv[2].split())
import glob
sources = [("dates-icu.txt", "Tests/Golden/date-names-icu4c.txt"), ("regions-icu.tsv", "Tests/Golden/regions-icu4c.tsv"),
           ("format-icu.txt", "Tests/Golden/format-icu4c.txt")]
for source, target in sources:
    lines = [line for line in open(work + "/" + source, encoding="utf-8") if line.split("\t", 1)[0] in sample]
    open(target, "w", encoding="utf-8").write("".join(lines))
    print("%s: %d lines" % (target, len(lines)))
# The other calendars: one file, the date styles of a part of the sample locales.
few = set("und en de fr ja zh ar he fa th am hi ru".split())
lines = []
for path in sorted(glob.glob(work + "/format-*-icu.txt")):
    lines += [line for line in open(path, encoding="utf-8") if line.split("\t", 1)[0] in few]
open("Tests/Golden/format-calendars-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/format-calendars-icu4c.txt: %d lines" % len(lines))
# Currencies: 40 currencies in the sample locales.
some = set(open("Verification/currency-codes.txt").read().split()[::8]) | {"USD", "EUR", "JPY", "CHF", "PTE"}
lines = [line for line in open(work + "/currencies-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in sample and line.split("\t")[1] in some]
open("Tests/Golden/currencies-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/currencies-icu4c.txt: %d lines" % len(lines))
# Plural rules: the sample locales.
lines = [line for line in open(work + "/plurals-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in sample]
open("Tests/Golden/plurals-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/plurals-icu4c.txt: %d lines" % len(lines))
# Number formatting: 3 locales.
number_locales = set("en de ar".split())
lines = [line for line in open(work + "/numbers-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in number_locales]
open("Tests/Golden/numbers-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/numbers-icu4c.txt: %d lines" % len(lines))
# Number patterns and styles: 6 locales.
pattern_locales = set("en fr hi ar es de-CH".split())
lines = [line for line in open(work + "/patterns-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in pattern_locales]
open("Tests/Golden/patterns-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/patterns-icu4c.txt: %d lines" % len(lines))
# Units: 5 locales, each 4th unit.
unit_locales = set("en de ru ar ja".split())
some_units = set(open("Verification/units.txt").read().split()[::4])
lines = [line for line in open(work + "/units-icu.txt", encoding="utf-8")
         if line.split("\t", 1)[0] in unit_locales and line.split("\t")[1].split("|")[0] in some_units]
open("Tests/Golden/units-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/units-icu4c.txt: %d lines" % len(lines))
# Compound units: 6 locales.
compound_locales = set("en de ru ar fr pl".split())
lines = [line for line in open(work + "/cunits-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in compound_locales]
open("Tests/Golden/compound-units-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/compound-units-icu4c.txt: %d lines" % len(lines))
# Mixed units and usage: 10 locales with different regions.
usage_locales = set("en en-GB en-CA de fr ja ar hi es-MX und".split())
lines = [line for line in open(work + "/uskel-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in usage_locales]
open("Tests/Golden/unit-skeletons-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/unit-skeletons-icu4c.txt: %d lines" % len(lines))
# Converters: each 97th conversion.
lines = open(work + "/convert-icu.txt", encoding="utf-8").readlines()[::97]
open("Tests/Golden/conversions-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/conversions-icu4c.txt: %d lines" % len(lines))
# Display names: 5 locales, each 6th item and the identifiers with special parts.
name_locales = set("en ja ar pt-PT cs".split())
items = open("Verification/locale-name-items.txt", encoding="utf-8").read().split("\n")
all_locales = set(open(work + "/locales.txt").read().split())
some_items = {item for index, item in enumerate(items)
              if item and (index % 6 == 0 or (item[0] in "lu" and item.split(" ")[-1] not in all_locales))}
lines = [line for line in open(work + "/lnames-icu.txt", encoding="utf-8")
         if line.split("\t", 1)[0] in name_locales and line.split("\t")[2] in some_items]
open("Tests/Golden/locale-names-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/locale-names-icu4c.txt: %d lines" % len(lines))
# The Islamic calendar by the moon: each 20th of the days.
lines = open(work + "/days-islamic-icu.txt", encoding="utf-8").readlines()[::20]
open("Tests/Golden/islamic-days-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/islamic-days-icu4c.txt: %d lines" % len(lines))
# The Chinese calendar and the Korean one: each 30th of the days, and 150 days in leap months.
for name in ("chinese", "dangi"):
    lines = open(work + "/days-%s-icu.txt" % name, encoding="utf-8").readlines()
    lines = lines[::30] + [line for line in lines if "bis" in line][::19][:150]
    open("Tests/Golden/%s-days-icu4c.txt" % name, "w", encoding="utf-8").write("".join(lines))
    print("Tests/Golden/%s-days-icu4c.txt: %d lines" % (name, len(lines)))
# The week fields: the sample locales, 2 calendars.
lines = []
for path in (work + "/weeks-gregorian-icu.txt", work + "/weeks-iso8601-icu.txt"):
    lines += [line for line in open(path, encoding="utf-8") if line.split("\t", 1)[0] in few]
open("Tests/Golden/weeks-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/weeks-icu4c.txt: %d lines" % len(lines))
lines = [line for line in open(work + "/skeletons-gregorian-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in sample]
open("Tests/Golden/skeletons-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/skeletons-icu4c.txt: %d lines" % len(lines))
lines = [line for line in open(work + "/zones-icu.txt", encoding="utf-8") if line.split("\t", 1)[0] in few]
open("Tests/Golden/zones-icu4c.txt", "w", encoding="utf-8").write("".join(lines))
print("Tests/Golden/zones-icu4c.txt: %d lines" % len(lines))
PYEND
# The cases of ICU4C's data-driven date format test (testdata/format.txt), for the port of dadrfmt.cpp:
# ICU4C turns the date of each case into a point in time. The expected texts are those of the file.
python3 -I -B Verification/format_txt.py $ICU_DATA/../test/testdata/format.txt | DYLD_LIBRARY_PATH=$ICU/lib $W/icu_resolve > Tests/Golden/format-txt-icu4c.tsv
echo "Tests/Golden/format-txt-icu4c.tsv: $(wc -l < Tests/Golden/format-txt-icu4c.tsv | tr -d ' ') lines"
# The cases of ICU4C's date format test (intltest/dtfmttst.cpp), for its port: the data tables, the tests that
# are a list of checks, and the dates that are fields of a calendar (ICU4C turns them into points in time).
DTFMTTST=$ICU_DATA/../test/intltest/dtfmttst.cpp
python3 -I -B Verification/dtfmttst_tables.py $DTFMTTST > Tests/Golden/dtfmttst-tables.tsv
python3 -I -B Verification/dtfmttst_asserts.py $DTFMTTST TestAmPmMidnightNoon TestFlexibleDayPeriod TestDayPeriodWithLocales TestMinuteSecondFieldsInOddPlaces > Tests/Golden/dtfmttst-asserts.tsv
python3 -I -B Verification/dtfmttst_zones.py $DTFMTTST > Tests/Golden/dtfmttst-zones.tsv
python3 -I -B Verification/dtfmttst_fields.py $DTFMTTST | DYLD_LIBRARY_PATH=$ICU/lib $W/icu_resolve > Tests/Golden/dtfmttst-fields.tsv
wc -l Tests/Golden/dtfmttst-*.tsv | sed 's/^ *//'
# The cases of ICU4C's number formatter test (intltest/numbertest_api.cpp), for its port.
python3 -I -B Verification/numbertest_api_cases.py $ICU_DATA/../test/intltest/numbertest_api.cpp > Tests/Golden/numbertest-api.tsv
# The lists of valid and of invalid skeletons of ICU4C's skeleton test (intltest/numbertest_skeletons.cpp).
python3 -I -B Verification/numbertest_skeleton_lists.py $ICU_DATA/../test/intltest/numbertest_skeletons.cpp > Tests/Golden/numbertest-skeletons.tsv
# CLDR's test data for the conversion of units, which ICU4C's units_test.cpp reads.
cp $ICU_DATA/../test/testdata/cldr/units/unitsTest.txt Tests/Golden/cldr-unitsTest.txt
cp $ICU_DATA/../test/testdata/cldr/units/unitPreferencesTest.txt Tests/Golden/cldr-unitPreferencesTest.txt
# The cases of 4 tests of ICU4C's units test (intltest/units_test.cpp), for their port.
python3 -I -B Verification/units_test_cases.py $ICU_DATA/../test/intltest/units_test.cpp > Tests/Golden/units-test-cases.tsv
# The cases of ICU4C's display name tests (intltest/locnmtst.cpp, loctest.cpp, cintltst/cloctst.c), for their port.
python3 -I -B Verification/locale_display_test_cases.py $ICU_DATA/../test > Tests/Golden/locale-display-tests.tsv
# The cases of ICU4C's data-driven conversion test (testdata/conversion.txt), for its port.
python3 -I -B Verification/conversion_txt_cases.py $ICU_DATA/.. > Tests/Golden/conversion-txt.tsv
# The unit identifiers of ICU4C's MeasureFormat test (intltest/measfmttest.cpp), for its port.
python3 -I -B Verification/measfmttest_identifiers.py $ICU_DATA/../test/intltest/measfmttest.cpp > Tests/Golden/measfmttest-identifiers.tsv
# The data file of ICU4C's number permutation test, for its port.
cp $ICU_DATA/../test/testdata/numberpermutationtest.txt Tests/Golden/numberpermutationtest.txt
# The data file of ICU4C's data-driven test of DecimalFormat, for its port.
cp $ICU_DATA/../test/testdata/numberformattestspecification.txt Tests/Golden/numberformattestspecification.txt

#!/bin/bash
# Compares what the library gives with what ICU4C gives, for every locale of the data, one component at a time.
# For each component that runs, it writes Verification/results/<component>.txt and the samples of ICU4C output that
# the tests use (Tests/Golden). Then it puts all the component results together into Verification/results.txt.
#
# Usage: Scripts/verify-icu4c.sh [component...]      no component: all of them
#        Scripts/verify-icu4c.sh --list               the components, and what each compares
# The components: dates dateparse zones numbers numberparse spellout units names converters lists normalization segmentation casemap collation bidi properties unicodeset idna spoof alphaindex charsetdetection gender messageformat.
# The ICU4C install must have its full data. The defaults are the build of experiment 02; to use another one, set
# ICU (the prefix of the install) and ICU_DATA (the data folder of the ICU source), and ICU_CNV (the folder of the .cnv
# files of its data build).
set -e
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
ICU_DATA=${ICU_DATA:-experiments/02-icu4c-manifest/work/src/icu4c/source/data}
W=work/verify
ALL="dates dateparse calendararithmetic icu4x zones numbers numberparse spellout units names converters lists normalization segmentation casemap collation bidi properties unicodeset idna spoof alphaindex charsetdetection gender messageformat stringprep translit"

if [ "$1" = "--list" ]; then
    cat <<'END'
dates       date names; date formatting in 18 calendars; the calendars by the moon day by day; week fields;
            skeletons; the day of the month as a name. The cases of format.txt and dtfmttst.cpp.
zones       the offsets of every zone at each hour 1880-2045; a zone in a pattern (20 forms); generic zone names.
numbers     number skeletons; number patterns and styles; currencies; the currency of a region; plural rules.
            The cases of numbertest_api.cpp, numbertest_skeletons.cpp, the permutation and specification files.
units       the unit data and conversion data against ICU4C's files; units in 3 widths; compound units; mixed units
            and usage. The cases of units_test.cpp, CLDR's unit test files, measfmttest.cpp.
names       region names; the display name data against ICU4C's files; display names with 8 settings and the older
            functions; codes of 3 letters. The cases of locnmtst.cpp, loctest.cpp, cloctst.c.
converters  the converters with no data, those with a mapping table and those with states, both ways, with each callback, at once and
            in pieces; the tables of the data against ICU4C's .cnv files.
            The cases of conversion.txt.
lists       lists in 9 styles (and, or, unit; wide, short, narrow), the cases of list-cases.txt, in every locale.
normalization  NFC, NFD, NFKC, NFKD of every code point alone, and of every text of Unicode's NormalizationTest.txt.
segmentation  grapheme clusters, words (with rule statuses), sentences of the texts of segment-texts.txt, in every locale.
casemap     lower, upper, title case and folding of every code point alone (root), and of casemap-texts.txt in every locale.
collation   the sort keys of the strings of collation-strings.txt with 8 sets of options, in every locale.
bidi        the levels and the visual order of 20,000 random texts (Verification/bidi_texts.py) in 3 directions.
properties  every Unicode property of every code point (binary, enumerated, numeric values, script extensions).
unicodeset  the sets of patterns: Verification/unicodeset-patterns.txt and every property and value (unicodeset_patterns.py).
idna        UTS #46: every source of IdnaTestV2.txt, 4 functions, 4 sets of options.
spoof       UTS #39: the checks and skeletons of 5,000 random identifiers, areConfusable of 10,000 pairs.
alphaindex  the labels of the alphabetic index of every locale, and the bucket of the names of alphaindex-names.txt.
charsetdetection  detectAll of texts of 25 languages in 32 charsets and of random bytes, with and without stripping markup.
calendararithmetic  PlainDate's added and until (Temporal's rules, decision 102) against Calendar::add and fieldDifference: 40,000 seeded cases in 16 calendars; the differences by design counted by kind.
icu4x       against ICU4X 2.4.0 where it is the bar (decisions 102, 108, 109): date arithmetic, the Chinese and Korean days, DecimalNumber, the field sets' patterns (Verification/oracle-icu4x).
spellout          spelled-out numbers (SpelledOutNumberFormatter, RuleNumbers): every public rule set of the spell-out and ordinal rules of every locale against RuleBasedNumberFormat, on 335 numbers.
numberparse       the strict number parsers (DecimalParser, PercentParser) against DecimalFormat with setLenient(false): what the formatters write in every locale, seeded changes of it, fixed texts.
dateparse         the strict date parser (DatePatternParser) against SimpleDateFormat with setLenient(false) and the 4 leniencies off: what the date formatter writes (styles and 4 patterns, 6 instants) in every locale (Gregorian) and in 20 locales in every calendar, seeded changes of it.
gender      the gender of 18 lists of persons in every locale.
messageformat  the cases of Verification/messageformat-cases.txt in every locale.
stringprep  every code point and 20,000 random texts in the 12 StringPrep profiles.
translit    every transliterator of ICU4C, both directions, on the texts of Verification/translit-texts.txt.
END
    exit 0
fi
COMPONENTS=${*:-$ALL}
for COMPONENT in $COMPONENTS; do
    case " $ALL " in *" $COMPONENT "*) ;; *) echo "no component \"$COMPONENT\". The components: $ALL"; exit 1;; esac
done
[ -f "$ICU/lib/libicui18n.dylib" ] || { echo "no ICU4C in $ICU"; exit 1; }
mkdir -p $W Tests/Golden Verification/results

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

swift build -c release --product icu4s-verify 2>&1 | grep -E "error|Build complete" || true
# The library's tool, through a function that writes down every run that does not end well (a trap, exit code 133):
# the components run in pipelines, where set -e does not stop the script, so a trap went by unseen (2026-11-26, the
# interval monkey with MONKEY_SEED=22). The list is printed at the end, and the script then fails.
: > $W/crashes.txt
verify_tool() {
    local status=0
    .build/release/icu4s-verify "$@" || status=$?
    if [ $status -ne 0 ]; then echo "exit $status: icu4s-verify $*" | cut -c1-300 >> $W/crashes.txt; fi
    return 0
}
VERIFY=verify_tool
# The tool's path, for the scripts that run it themselves (a shell function is not a program for them).
VERIFY_BIN=.build/release/icu4s-verify
# An oracle: built when it is not there or its source is newer. $2: the libraries of ICU4C that it needs.
oracle() {
    local source=Verification/oracle/$1
    local binary=$W/${1%.*}
    if [ ! -x "$binary" ] || [ "$source" -nt "$binary" ]; then
        case $1 in
            *.c) cc -O2 -o "$binary" "$source" -I$ICU/include -L$ICU/lib $2;;
            *)   c++ -std=c++17 -O2 -o "$binary" "$source" -I$ICU/include -L$ICU/lib $2;;
        esac
    fi
}
I18N="-licui18n -licuuc -licudata"
ICUUC="-licuuc -licudata"
icu() { DYLD_LIBRARY_PATH=$ICU/lib "$@"; }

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

# ---------------------------------------------------------------------------------------------------- dates
dates() {
oracle icu_dates.cpp "$I18N"; oracle icu_relative.cpp "$I18N"; oracle icu_relative_styles.cpp "$I18N"; oracle icu_date_intervals.cpp "$I18N"; oracle icu_format.cpp "$I18N"; oracle icu_pattern.cpp "$I18N"; oracle icu_skeletons.cpp "$I18N"; oracle icu_calendar_type.cpp "$I18N"; oracle icu_resolve.cpp "$I18N"; oracle icu_field_sets.cpp "$I18N"; oracle icu_relative_time.cpp "$I18N"
{
echo "== dates/names =="
$VERIFY dates "${CALENDARS[@]}" < $W/locales.txt > $W/dates-swift.txt
icu $W/icu_dates "${CALENDARS[@]}" < $W/locales.txt > $W/dates-icu.txt
python3 -I -B Verification/compare_date_names.py $W/dates-swift.txt $W/dates-icu.txt --icu-locales "$ICU_DATA/locales"
echo
echo "== dates/intervals: the patterns of date intervals, with the intervalFormats of ICU4C's locale files =="
python3 -I -B Verification/date_intervals_icu_data.py Data/full.pack $ICU_DATA/locales --show 10
echo
echo "== dates/relative: the texts of relative dates, with the fields of ICU4C's locale files =="
python3 -I -B Verification/relative_dates_icu_data.py Data/full.pack $ICU_DATA/locales --show 11
echo
echo "== date monkey: $(grep -vc '^#\|^instants' Verification/date-monkey-patterns.txt) random patterns in random calendars (Verification/date_monkey_patterns.py), 12 points in time, the locales of Verification/date-monkey-locales.txt =="
python3 -I -B Verification/date_monkey_patterns.py 300 > Verification/date-monkey-patterns.txt
MONKEY_INSTANTS=$(grep "^instants" Verification/date-monkey-patterns.txt | cut -f2)
: > $W/date-monkey-swift.txt; : > $W/date-monkey-icu.txt
grep -v "^#\|^instants" Verification/date-monkey-patterns.txt | while IFS=$'\t' read -r CAL PAT; do
    $VERIFY pattern "$CAL" "$PAT" $MONKEY_INSTANTS < Verification/date-monkey-locales.txt >> $W/date-monkey-swift.txt
    icu $W/icu_pattern "$CAL" "$PAT" $MONKEY_INSTANTS < Verification/date-monkey-locales.txt >> $W/date-monkey-icu.txt
done
python3 -I -B Verification/compare_lines.py $W/date-monkey-swift.txt $W/date-monkey-icu.txt --show 10 | cut -c1-300
echo
echo "== extreme points in time: ±infinity, ±1e300, ±9.3e18, ±9.2e15, ±8.64e15, ±1.8e14, ±1e12 seconds and 5e-324, every calendar, en ar ja (known: the Hebrew year limit and the Chinese astronomy before 180,000 years ago, known-differences.md) =="
EXTREME="inf -inf 1e300 -1e300 9.3e18 -9.3e18 9.2e15 -9.2e15 5e-324 8.64e15 -8.64e15 1e12 -1e12 1.8e14 -1.8e14"
: > $W/extreme-swift.txt; : > $W/extreme-icu.txt
for CALENDAR in gregorian japanese buddhist roc hebrew chinese dangi islamic islamic-civil islamic-umalqura islamic-tbla islamic-rgsa persian indian coptic ethiopic ethiopic-amete-alem iso8601; do
    printf "en\nar\nja\n" | $VERIFY pattern $CALENDAR "G y-MM-dd HH:mm:ss.SSS EEEE w D" $EXTREME >> $W/extreme-swift.txt
    printf "en\nar\nja\n" | icu $W/icu_pattern $CALENDAR "G y-MM-dd HH:mm:ss.SSS EEEE w D" $EXTREME >> $W/extreme-icu.txt
done
python3 -I -B - $W/extreme-swift.txt $W/extreme-icu.txt <<'PYEND'
import sys
def load(path):
    out = {}
    for line in open(path, encoding="utf-8"):
        f = line.rstrip("\n").split("\t")
        out[(f[0], f[1], float(f[3]))] = f[4]
    return out
ours, icu = load(sys.argv[1]), load(sys.argv[2])
different = sorted({k[1] for k in ours if ours[k] != icu.get(k)})
print("compared: %d (the keys as numbers). Different: %d, in: %s" % (len(ours), sum(ours[k] != icu.get(k) for k in ours), " ".join(different) or "none"))
PYEND
echo
# CLDR's datetime skeleton tests, when a CLDR checkout is next to the project (read only).
CLDR_CHECKOUT=${CLDR_CHECKOUT:-$HOME/Projects/dra8an/cldr}
if [ -d "$CLDR_CHECKOUT/common/testData/datetime" ]; then
    echo "== CLDR's datetime skeleton tests ($CLDR_CHECKOUT/common/testData/datetime/skeletons*.tsv; Verification/compare_cldr_skeletons.py) (known: kn in the other calendars) =="
    python3 -I -B Verification/compare_cldr_skeletons.py "$CLDR_CHECKOUT" $VERIFY_BIN $ICU/lib $W/icu_skeletons $W | head -6 | cut -c1-300
    echo
    echo "== CLDR's datetime.json: the cases with a skeleton (Verification/compare_cldr_datetime.py) =="
    python3 -I -B Verification/compare_cldr_datetime.py "$CLDR_CHECKOUT" $VERIFY_BIN $ICU/lib $W $W | head -6 | cut -c1-300
    echo
fi
echo "== calendar monkey: every date field (G y-MM-dd r U l F D w W e c Y) of the 18 calendars at 3,000 random points from 1600 to 2400 (Verification/calendar_monkey_instants.py), en (known: r in ethiopic-amete-alem, ICU4C's bug, known-differences.md) =="
python3 -I -B Verification/calendar_monkey_instants.py 3000 > Verification/calendar-monkey-instants.txt
CALENDAR_INSTANTS=$(cat Verification/calendar-monkey-instants.txt)
for C in gregorian iso8601 buddhist roc japanese coptic ethiopic ethiopic-amete-alem indian persian hebrew islamic-civil islamic-tbla islamic-umalqura islamic islamic-rgsa chinese dangi; do
    echo en | $VERIFY pattern $C "G y-MM-dd r U l F D w W e c Y" $CALENDAR_INSTANTS
done > $W/calendar-monkey-swift.txt
for C in gregorian iso8601 buddhist roc japanese coptic ethiopic ethiopic-amete-alem indian persian hebrew islamic-civil islamic-tbla islamic-umalqura islamic islamic-rgsa chinese dangi; do
    echo en | icu $W/icu_pattern $C "G y-MM-dd r U l F D w W e c Y" $CALENDAR_INSTANTS
done > $W/calendar-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/calendar-monkey-swift.txt $W/calendar-monkey-icu.txt | head -2 | cut -c1-300
echo
echo "== day periods: B and b in 3 widths at every hour and at noon, every identifier (known: decision 93; ar-LY and ar-SA's wide night, known-differences.md) =="
PERIOD_INSTANTS=$(python3 -c 'print(" ".join(str(1700006400 + h * 3600 + 600) for h in range(24)) + " 1700049600")')
for P in B BBBB BBBBB b bbbb bbbbb; do $VERIFY pattern gregorian $P $PERIOD_INSTANTS < $W/locales.txt; done > $W/periods-swift.txt
for P in B BBBB BBBBB b bbbb bbbbb; do icu $W/icu_pattern gregorian $P $PERIOD_INSTANTS < $W/locales.txt; done > $W/periods-icu.txt
python3 -I -B Verification/compare_lines.py $W/periods-swift.txt $W/periods-icu.txt | head -2 | cut -c1-300
echo
echo "== skeleton monkey: $(wc -l < Verification/date-monkey-skeletons.txt | tr -d ' ') random skeletons (Verification/date_monkey_skeletons.py), the best pattern: Gregorian in every identifier; 15 other calendars in every 25th =="
echo "(known: the 7 identifiers of decision 93; es-419 and its children in the other calendars, known-differences.md)"
python3 -I -B Verification/date_monkey_skeletons.py 500 > Verification/date-monkey-skeletons.txt
$VERIFY skeletons gregorian Verification/date-monkey-skeletons.txt < $W/locales.txt > $W/skeleton-monkey-swift.txt
icu $W/icu_skeletons gregorian Verification/date-monkey-skeletons.txt < $W/locales.txt > $W/skeleton-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/skeleton-monkey-swift.txt $W/skeleton-monkey-icu.txt | head -2 | cut -c1-300
awk 'NR%25==1' $W/locales.txt > $W/skeleton-monkey-locales.txt
for CALENDAR in buddhist japanese roc hebrew chinese dangi islamic islamic-civil islamic-umalqura persian indian coptic ethiopic ethiopic-amete-alem iso8601; do
    $VERIFY skeletons $CALENDAR Verification/date-monkey-skeletons.txt < $W/skeleton-monkey-locales.txt
done > $W/skeleton-monkey-calendars-swift.txt
for CALENDAR in buddhist japanese roc hebrew chinese dangi islamic islamic-civil islamic-umalqura persian indian coptic ethiopic ethiopic-amete-alem iso8601; do
    icu $W/icu_skeletons $CALENDAR Verification/date-monkey-skeletons.txt < $W/skeleton-monkey-locales.txt
done > $W/skeleton-monkey-calendars-icu.txt
python3 -I -B Verification/compare_lines.py $W/skeleton-monkey-calendars-swift.txt $W/skeleton-monkey-calendars-icu.txt | head -2 | cut -c1-300
echo
echo "== interval monkey: the $(wc -l < Verification/date-monkey-skeletons.txt | tr -d ' ') random skeletons of the skeleton monkey as intervals, the 11 pairs, America/Los_Angeles, every 10th identifier =="
awk 'NR%10==3' $W/locales.txt > $W/interval-monkey-locales.txt
$VERIFY intervals gregorian America/Los_Angeles $(cat Verification/date-monkey-skeletons.txt) < $W/interval-monkey-locales.txt > $W/interval-monkey-swift.txt
icu $W/icu_date_intervals gregorian America/Los_Angeles $(cat Verification/date-monkey-skeletons.txt) < $W/interval-monkey-locales.txt > $W/interval-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/interval-monkey-swift.txt $W/interval-monkey-icu.txt --show 10 | cut -c1-300
echo
echo "== relative dates (RelativeDateTimeFormatter): 4 functions, 3 styles and the capital, numbers and offsets =="
$VERIFY relative < $W/locales.txt > $W/relative-swift.txt
icu $W/icu_relative < $W/locales.txt > $W/relative-icu.txt
python3 -I -B Verification/compare_lines.py $W/relative-swift.txt $W/relative-icu.txt | cut -c1-300
# For the tests: en, ar, pl.
awk -F'\t' '$1=="en" || $1=="ar" || $1=="pl"' $W/relative-icu.txt > Tests/Golden/relative-icu4c.txt
echo
echo "== relative time (RelativeTimeFormatter, decision 109): 3 widths, 8 units, numeric always and auto, $(wc -l < Verification/relative-time-numbers.txt | tr -d ' ') numbers written as they are =="
$VERIFY relative-time Verification/relative-time-numbers.txt < $W/locales.txt > $W/reltime-swift.txt
icu $W/icu_relative_time Verification/relative-time-numbers.txt < $W/locales.txt > $W/reltime-icu.txt
python3 -I -B Verification/compare_lines.py $W/reltime-swift.txt $W/reltime-icu.txt | cut -c1-300
awk -F'\t' '$1=="en" || $1=="de" || $1=="ar" || $1=="pl"' $W/reltime-icu.txt > Tests/Golden/relative-time-icu4c.txt
echo
echo "== relative time monkey: $(wc -l < Verification/relative-time-monkey-numbers.txt | tr -d ' ') random numbers (Verification/relative_time_monkey_numbers.py), 3 widths, 8 units, numeric always and auto, every 5th identifier (known: the 7 identifiers of decision 93, ur-IN's week texts) =="
python3 -I -B Verification/relative_time_monkey_numbers.py 120 > Verification/relative-time-monkey-numbers.txt
awk 'NR%5==1' $W/locales.txt > $W/reltime-monkey-locales.txt
$VERIFY relative-time Verification/relative-time-monkey-numbers.txt < $W/reltime-monkey-locales.txt > $W/reltime-monkey-swift.txt
icu $W/icu_relative_time Verification/relative-time-monkey-numbers.txt < $W/reltime-monkey-locales.txt > $W/reltime-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/reltime-monkey-swift.txt $W/reltime-monkey-icu.txt | head -2 | cut -c1-300
echo
echo "== the relative date styles (UDAT_*_RELATIVE): 4 date styles, 3 time styles, 4 capitalizations, 7 days around today =="
NOW=$(date +%s)
$VERIFY relative-styles $NOW < $W/locales.txt > $W/relstyles-swift.txt
icu $W/icu_relative_styles $NOW < $W/locales.txt > $W/relstyles-icu.txt
python3 -I -B Verification/compare_lines.py $W/relstyles-swift.txt $W/relstyles-icu.txt | cut -c1-300
# For the tests: yesterday, today, tomorrow in en, de, ar, ja (texts that do not depend on the date).
awk -F'\t' '($1=="en" || $1=="de" || $1=="ar" || $1=="ja") && $3>=-1 && $3<=1' $W/relstyles-icu.txt > Tests/Golden/relative-styles-icu4c.txt
echo
# Date intervals (DateIntervalFormat): skeletons × 11 pairs of points in time that differ in each field, Los Angeles.
INTERVAL_SKELETONS=(y yM yMMM yMMMd yMMMMEEEEd yMd yMEd MMMd MMMMd Md MEd d Ed MMM MMMM LLLL hm Hm jm hmm jmm hmv hmz Hmv Hmz h H j hms
    yMdjm yMMMdhm MMMMdHm yMMMMEEEEdjmz jmmss J Jm C Cm Bhm hB hmb Kmm kmm GyMMMd yQQQ yQQQQ EEEEdMMMMy MMMMy ^MMMMd ^yMMMM ^EEEEMMMMd ^jm)
echo "== date intervals: ${#INTERVAL_SKELETONS[@]} skeletons (^: the capital at the start of a sentence), 11 pairs of points in time, the Gregorian calendar =="
$VERIFY intervals gregorian America/Los_Angeles "${INTERVAL_SKELETONS[@]}" < $W/locales.txt > $W/intervals-swift.txt
icu $W/icu_date_intervals gregorian America/Los_Angeles "${INTERVAL_SKELETONS[@]}" < $W/locales.txt > $W/intervals-icu.txt
python3 -I -B Verification/compare_lines.py $W/intervals-swift.txt $W/intervals-icu.txt | cut -c1-300
# For the tests: en, de, ar, ja.
awk -F'\t' '$1=="en" || $1=="de" || $1=="ar" || $1=="ja"' $W/intervals-icu.txt > Tests/Golden/date-intervals-icu4c.txt
# The field sets of decision 108 (DateTimeFormatter): ICU4X's rules for the skeleton of a field set, written again in
# the oracle from ICU4C's date patterns; the pattern and the text are ICU4C's (Verification/fieldset_cases.py).
echo
echo "== field sets (DateTimeFormatter): $(wc -l < Verification/fieldset-cases.txt | tr -d ' ') field sets, $(wc -l < Verification/fieldset-instants.txt | tr -d ' ') instants, every calendar =="
for CALENDAR in "${CALENDARS[@]}"; do
    $VERIFY fieldsets Verification/fieldset-cases.txt Verification/fieldset-instants.txt $CALENDAR < $W/locales.txt
done > $W/fieldsets-swift.txt
for CALENDAR in "${CALENDARS[@]}"; do
    icu $W/icu_field_sets Verification/fieldset-cases.txt Verification/fieldset-instants.txt $CALENDAR < $W/locales.txt
done > $W/fieldsets-icu.txt
python3 -I -B Verification/compare_lines.py $W/fieldsets-swift.txt $W/fieldsets-icu.txt | cut -c1-300
# For the tests: en, de, ar, ja in the Gregorian, Japanese, Hebrew and Chinese calendars.
awk -F'\t' '($1=="en" || $1=="de" || $1=="ar" || $1=="ja") && ($2=="gregorian" || $2=="japanese" || $2=="hebrew" || $2=="chinese")' $W/fieldsets-icu.txt > Tests/Golden/fieldsets-icu4c.txt
echo
echo "== ranges of field sets (DateRangeFormatter): the field sets, $(wc -l < Verification/fieldset-pairs.txt | tr -d ' ') pairs of instants, the Gregorian, Japanese, Hebrew and Chinese calendars =="
for CALENDAR in gregorian japanese hebrew chinese; do
    $VERIFY fieldset-ranges Verification/fieldset-cases.txt Verification/fieldset-pairs.txt $CALENDAR < $W/locales.txt
done > $W/fieldset-ranges-swift.txt
for CALENDAR in gregorian japanese hebrew chinese; do
    icu $W/icu_field_sets Verification/fieldset-cases.txt Verification/fieldset-pairs.txt $CALENDAR ranges < $W/locales.txt
done > $W/fieldset-ranges-icu.txt
python3 -I -B Verification/compare_lines.py $W/fieldset-ranges-swift.txt $W/fieldset-ranges-icu.txt | cut -c1-300
awk -F'\t' '($1=="en" || $1=="de" || $1=="ar" || $1=="ja") && ($2=="gregorian" || $2=="japanese" || $2=="hebrew" || $2=="chinese")' $W/fieldset-ranges-icu.txt > Tests/Golden/fieldset-ranges-icu4c.txt
# Other calendars: the skeletons with a time differ where the pattern generator does (known-differences.md).
for CALENDAR in japanese hebrew chinese; do
    echo
    echo "== date intervals: 20 skeletons, the calendar $CALENDAR =="
    SKELETONS=(y yMMM yMMMd yMMMMEEEEd yMd MMMd Md MEd d hm jm hmv yMdjm GyMMMd yMMMMEEEEdjmz Bhm ^MMMMd MMMMy yQQQ ^yMMMM)
    $VERIFY intervals $CALENDAR America/Los_Angeles "${SKELETONS[@]}" < $W/locales.txt > $W/intervals-$CALENDAR-swift.txt
    icu $W/icu_date_intervals $CALENDAR America/Los_Angeles "${SKELETONS[@]}" < $W/locales.txt > $W/intervals-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/intervals-$CALENDAR-swift.txt $W/intervals-$CALENDAR-icu.txt | cut -c1-300
    echo "   of them with a skeleton with no time: $(paste $W/intervals-$CALENDAR-swift.txt $W/intervals-$CALENDAR-icu.txt | awk -F'\t' '$4!=$8 && $2 !~ /[hHjkKmBv]/' | wc -l | tr -d ' ')"
done
echo
echo "== date formatting: the Gregorian calendar, 4 date styles, medium and short time, and each pair, 16 points in time, UTC =="
python3 -I -B Verification/instants.py > $W/instants.txt
$VERIFY format gregorian $(cat $W/instants.txt) < $W/locales.txt > $W/format-swift.txt
icu $W/icu_format gregorian $(cat $W/instants.txt) < $W/locales.txt > $W/format-icu.txt
python3 -I -B Verification/compare_lines.py $W/format-swift.txt $W/format-icu.txt
# The capitalization contexts: the styles, and patterns with each usage type of contextTransforms.
echo
echo "== the capitalization contexts (setContext): the styles with begin, list, alone; 10 patterns (months, days, eras in each form) with list and alone =="
CONTEXT_PATTERNS=("LLLL y" "cccc" "GGGG y" "MMMMM d" "EEEEE" "MMM d" "LLL" "ccc" "GGGGG y" "G y")
for CONTEXT in begin list alone; do
    $VERIFY format --context=$CONTEXT gregorian 0 1700000000 1720000000 < $W/locales.txt > $W/context-$CONTEXT-swift.txt
    icu $W/icu_format --context=$CONTEXT gregorian 0 1700000000 1720000000 < $W/locales.txt > $W/context-$CONTEXT-icu.txt
    echo "styles, $CONTEXT: $(python3 -I -B Verification/compare_lines.py $W/context-$CONTEXT-swift.txt $W/context-$CONTEXT-icu.txt | head -2 | cut -c1-200 | tr '\n' ' ')"
done
for CONTEXT in list alone; do
    for P in "${CONTEXT_PATTERNS[@]}"; do $VERIFY pattern --context=$CONTEXT gregorian "$P" 0 1700000000 1720000000 < $W/locales.txt; done > $W/context-patterns-$CONTEXT-swift.txt
    for P in "${CONTEXT_PATTERNS[@]}"; do icu $W/icu_pattern --context=$CONTEXT gregorian "$P" 0 1700000000 1720000000 < $W/locales.txt; done > $W/context-patterns-$CONTEXT-icu.txt
    echo "patterns, $CONTEXT: $(python3 -I -B Verification/compare_lines.py $W/context-patterns-$CONTEXT-swift.txt $W/context-patterns-$CONTEXT-icu.txt | head -2 | cut -c1-200 | tr '\n' ' ')"
done
# The keyword nu: every identifier with 3 values (no-NO-NY is not valid BCP 47: ICU4C's tag parser reads it as no-NO),
# and the identifiers of Verification/keyword-identifiers.txt, which are also the golden file of the tests.
echo
echo "== date formatting with the keyword nu: every identifier with -u-nu-native, -u-nu-latn, -u-nu-arab, -u-nu-traditio, -u-nu-finance; special identifiers =="
awk '!/-NY$/ {print $0"-u-nu-native"; print $0"-u-nu-latn"; print $0"-u-nu-arab"; print $0"-u-nu-traditio"; print $0"-u-nu-finance"}' $W/locales.txt | cat - Verification/keyword-identifiers.txt | awk '!seen[$0]++' > $W/keywords.txt
$VERIFY format gregorian 0 1700000000 < $W/keywords.txt > $W/keywords-swift.txt
icu $W/icu_format gregorian 0 1700000000 < $W/keywords.txt > $W/keywords-icu.txt
python3 -I -B Verification/compare_lines.py $W/keywords-swift.txt $W/keywords-icu.txt | cut -c1-300
awk -F'\t' 'NR==FNR {wanted[$1]=1; next} ($1 in wanted)' Verification/keyword-identifiers.txt $W/keywords-icu.txt > Tests/Golden/format-keywords-icu4c.txt
echo
echo "== the calendar of a locale (Calendar::createInstance): every identifier, alone and with ca japanese, gregory, xyz, ethioaa =="
awk '!/-NY$/ {print $0; print $0"-u-ca-japanese"; print $0"-u-ca-gregory"; print $0"-u-ca-xyz"; print $0"-u-ca-ethioaa"}' $W/locales.txt > $W/calendar-of.txt
$VERIFY calendar-of < $W/calendar-of.txt > $W/calendar-of-swift.txt
icu $W/icu_calendar_type < $W/calendar-of.txt > $W/calendar-of-icu.txt
echo "compared: $(wc -l < $W/calendar-of-icu.txt | tr -d ' '). Different: $(diff $W/calendar-of-swift.txt $W/calendar-of-icu.txt | grep -c '^<' || true)"
echo
echo "== dates/names: the capitalization of names in a list and alone (contextTransforms), with ICU4C's locale files =="
python3 -I -B Verification/capitalization_icu_data.py Data/full.pack $ICU_DATA/locales
echo
echo "== regions/preferences: the week, the hour cycle and the calendar of each region, with ICU4C's supplementalData =="
python3 -I -B Verification/region_preferences_icu_data.py Data/full.pack $ICU_DATA/misc/supplementalData.txt
echo
echo "== the keyword rg: every identifier with gbzzzz, uszzzz, thzzzz, irzzzz, dezzzz and zzzzzz (not a region): the calendar, the styles, the best pattern for skeletons, the week fields =="
awk '!/-NY$/ {print $0"-u-rg-gbzzzz"; print $0"-u-rg-uszzzz"; print $0"-u-rg-thzzzz"; print $0"-u-rg-irzzzz"; print $0"-u-rg-dezzzz"; print $0"-u-rg-zzzzzz"}' $W/locales.txt > $W/rg.txt
$VERIFY calendar-of < $W/rg.txt > $W/rg-calendar-swift.txt
icu $W/icu_calendar_type < $W/rg.txt > $W/rg-calendar-icu.txt
echo "calendars compared: $(wc -l < $W/rg-calendar-icu.txt | tr -d ' '). Different: $(diff $W/rg-calendar-swift.txt $W/rg-calendar-icu.txt | grep -c '^<' || true)"
$VERIFY format gregorian 0 1700000000 < $W/rg.txt > $W/rg-swift.txt
icu $W/icu_format gregorian 0 1700000000 < $W/rg.txt > $W/rg-icu.txt
python3 -I -B Verification/compare_lines.py $W/rg-swift.txt $W/rg-icu.txt | cut -c1-300
$VERIFY skeletons gregorian Verification/skeletons.txt < $W/rg.txt > $W/rg-skeletons-swift.txt
icu $W/icu_skeletons gregorian Verification/skeletons.txt < $W/rg.txt > $W/rg-skeletons-icu.txt
python3 -I -B Verification/compare_lines.py $W/rg-skeletons-swift.txt $W/rg-skeletons-icu.txt | cut -c1-300
echo
echo "== the keyword hc: every identifier with h11, h12, h23, h24; the date and time styles, and the best pattern for $(wc -l < Verification/skeletons.txt | tr -d ' ') skeletons =="
awk '!/-NY$/ {print $0"-u-hc-h11"; print $0"-u-hc-h12"; print $0"-u-hc-h23"; print $0"-u-hc-h24"}' $W/locales.txt > $W/hc.txt
$VERIFY format gregorian 0 1700000000 < $W/hc.txt > $W/hc-swift.txt
icu $W/icu_format gregorian 0 1700000000 < $W/hc.txt > $W/hc-icu.txt
python3 -I -B Verification/compare_lines.py $W/hc-swift.txt $W/hc-icu.txt | cut -c1-300
$VERIFY skeletons gregorian Verification/skeletons.txt < $W/hc.txt > $W/hc-skeletons-swift.txt
icu $W/icu_skeletons gregorian Verification/skeletons.txt < $W/hc.txt > $W/hc-skeletons-icu.txt
python3 -I -B Verification/compare_lines.py $W/hc-skeletons-swift.txt $W/hc-skeletons-icu.txt | cut -c1-300
# The other calendars: only the date styles. For the time and for the pattern that joins a date and
# a time, ICU takes the patterns of a parent locale in many locales (Verification/known-differences.md).
for CALENDAR in $OTHER_CALENDARS; do
    echo
    echo "== date formatting: the calendar $CALENDAR, 4 date styles, 30 points in time =="
    $VERIFY format $CALENDAR $(cat $W/instants.txt) $ERA_STARTS < $W/locales.txt | grep "	d[0-3]	" > $W/format-$CALENDAR-swift.txt
    icu $W/icu_format $CALENDAR $(cat $W/instants.txt) $ERA_STARTS < $W/locales.txt | grep "	d[0-3]	" > $W/format-$CALENDAR-icu.txt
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
        echo en | icu $W/icu_pattern $CALENDAR "$DAY_PATTERN" $(cat $CHUNK) >> $W/days-$CALENDAR-icu.txt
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
    icu $W/icu_pattern $CALENDAR "$WEEK_PATTERN" $(cat $W/week-instants.txt) < $W/locales.txt > $W/weeks-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/weeks-$CALENDAR-swift.txt $W/weeks-$CALENDAR-icu.txt
done
# The keyword rg: the week rule of the region.
echo
echo "== the keyword rg: the pattern \"$WEEK_PATTERN EEEE\", every identifier with 6 values of rg, the Gregorian calendar =="
$VERIFY pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/rg.txt > $W/rg-weeks-swift.txt
icu $W/icu_pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/rg.txt > $W/rg-weeks-icu.txt
python3 -I -B Verification/compare_lines.py $W/rg-weeks-swift.txt $W/rg-weeks-icu.txt
# Identifiers that the data does not have, with a region ("fr-TH"): ICU4C takes the preferences of that region.
echo
echo "== identifiers outside the data: each language with 9 regions; the calendar, the week fields, the best patterns, the styles =="
awk 'NR==FNR {have[$0]=1; next} !/-/ && $0!="und" {split("TH IR DE US GB JP IN AF SA", r, " "); for (i=1;i<=9;i++) {id=$0"-"r[i]; if (!(id in have)) print id}}' $W/locales.txt $W/locales.txt > $W/outside.txt
$VERIFY calendar-of < $W/outside.txt > $W/outside-calendar-swift.txt
icu $W/icu_calendar_type < $W/outside.txt > $W/outside-calendar-icu.txt
echo "calendars compared: $(wc -l < $W/outside-calendar-icu.txt | tr -d ' '). Different: $(diff $W/outside-calendar-swift.txt $W/outside-calendar-icu.txt | grep -c '^<' || true)"
$VERIFY pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/outside.txt > $W/outside-weeks-swift.txt
icu $W/icu_pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/outside.txt > $W/outside-weeks-icu.txt
python3 -I -B Verification/compare_lines.py $W/outside-weeks-swift.txt $W/outside-weeks-icu.txt | cut -c1-300
$VERIFY skeletons gregorian Verification/skeletons.txt < $W/outside.txt > $W/outside-skeletons-swift.txt
icu $W/icu_skeletons gregorian Verification/skeletons.txt < $W/outside.txt > $W/outside-skeletons-icu.txt
python3 -I -B Verification/compare_lines.py $W/outside-skeletons-swift.txt $W/outside-skeletons-icu.txt | cut -c1-300
$VERIFY format gregorian 0 1700000000 < $W/outside.txt > $W/outside-styles-swift.txt
icu $W/icu_format gregorian 0 1700000000 < $W/outside.txt > $W/outside-styles-icu.txt
python3 -I -B Verification/compare_lines.py $W/outside-styles-swift.txt $W/outside-styles-icu.txt | cut -c1-300
# The keyword fw: the first day of the week, every identifier with 3 values.
echo
echo "== the keyword fw: the pattern \"$WEEK_PATTERN EEEE\", every identifier with fw mon, sat, sun, the Gregorian calendar =="
awk '!/-NY$/ {print $0"-u-fw-mon"; print $0"-u-fw-sat"; print $0"-u-fw-sun"}' $W/locales.txt > $W/fw.txt
$VERIFY pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/fw.txt > $W/fw-swift.txt
icu $W/icu_pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/fw.txt > $W/fw-icu.txt
python3 -I -B Verification/compare_lines.py $W/fw-swift.txt $W/fw-icu.txt
echo "-- the keyword sd (a subdivision: its region when the identifier has none), every identifier with 3 values; the week fields and the calendar:"
awk '!/-NY$/ {print $0"-u-sd-usca"; print $0"-u-sd-mv00"; print $0"-u-sd-gbsct"}' $W/locales.txt > $W/sd.txt
$VERIFY pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/sd.txt > $W/sd-swift.txt
icu $W/icu_pattern gregorian "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/sd.txt > $W/sd-icu.txt
python3 -I -B Verification/compare_lines.py $W/sd-swift.txt $W/sd-icu.txt
$VERIFY calendar-of < $W/sd.txt > $W/sd-calendar-swift.txt
icu $W/icu_calendar_type < $W/sd.txt > $W/sd-calendar-icu.txt
echo "calendars compared: $(wc -l < $W/sd-calendar-icu.txt | tr -d ' '). Different: $(diff $W/sd-calendar-swift.txt $W/sd-calendar-icu.txt | grep -c '^<' || true)"
echo "-- the same with fw and rg in the ISO 8601 calendar (Monday, unless the locale has fw or rg):"
cat $W/fw.txt $W/rg.txt > $W/fw-rg.txt
$VERIFY pattern iso8601 "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/fw-rg.txt > $W/fw-iso-swift.txt
icu $W/icu_pattern iso8601 "$WEEK_PATTERN EEEE" $(cat $W/week-instants.txt) < $W/fw-rg.txt > $W/fw-iso-icu.txt
python3 -I -B Verification/compare_lines.py $W/fw-iso-swift.txt $W/fw-iso-icu.txt
# Skeletons: the best pattern. In the calendars other than Gregorian, ICU takes the time patterns of a
# parent locale in many locales (Verification/known-differences.md), so the patterns with a time differ there.
for CALENDAR in gregorian japanese hebrew; do
    echo
    echo "== skeletons: the best pattern for $(wc -l < Verification/skeletons.txt | tr -d ' ') skeletons, the calendar $CALENDAR =="
    $VERIFY skeletons $CALENDAR Verification/skeletons.txt < $W/locales.txt > $W/skeletons-$CALENDAR-swift.txt
    icu $W/icu_skeletons $CALENDAR Verification/skeletons.txt < $W/locales.txt > $W/skeletons-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/skeletons-$CALENDAR-swift.txt $W/skeletons-$CALENDAR-icu.txt | cut -c1-400
done
# The day of the month as a name ("1st", "1er"): the 31 days of January 2026.
DAYS=$(python3 -I -B -c "print(' '.join(str(1767268800 + 86400 * d) for d in range(31)))")
for CALENDAR in gregorian japanese hebrew; do
    echo
    echo "== the day of the month as a name: the pattern \"ddd | dddd | d\", 31 days, the calendar $CALENDAR =="
    $VERIFY pattern $CALENDAR "ddd | dddd | d" $DAYS < $W/locales.txt > $W/daynames-$CALENDAR-swift.txt
    icu $W/icu_pattern $CALENDAR "ddd | dddd | d" $DAYS < $W/locales.txt > $W/daynames-$CALENDAR-icu.txt
    python3 -I -B Verification/compare_lines.py $W/daynames-$CALENDAR-swift.txt $W/daynames-$CALENDAR-icu.txt | cut -c1-300
done
} | tee Verification/results/dates.txt
python3 -I -B Verification/write_goldens.py dates $W
# The cases of ICU4C's data-driven date format test (testdata/format.txt), for the port of dadrfmt.cpp:
# ICU4C turns the date of each case into a point in time. The expected texts are those of the file.
python3 -I -B Verification/format_txt.py $ICU_DATA/../test/testdata/format.txt | icu $W/icu_resolve > Tests/Golden/format-txt-icu4c.tsv
echo "Tests/Golden/format-txt-icu4c.tsv: $(wc -l < Tests/Golden/format-txt-icu4c.tsv | tr -d ' ') lines"
# The cases of ICU4C's date format test (intltest/dtfmttst.cpp), for its port: the data tables, the tests that
# are a list of checks, and the dates that are fields of a calendar (ICU4C turns them into points in time).
DTFMTTST=$ICU_DATA/../test/intltest/dtfmttst.cpp
python3 -I -B Verification/dtfmttst_tables.py $DTFMTTST > Tests/Golden/dtfmttst-tables.tsv
python3 -I -B Verification/dtfmttst_asserts.py $DTFMTTST TestAmPmMidnightNoon TestFlexibleDayPeriod TestDayPeriodWithLocales TestMinuteSecondFieldsInOddPlaces > Tests/Golden/dtfmttst-asserts.tsv
python3 -I -B Verification/dtfmttst_zones.py $DTFMTTST > Tests/Golden/dtfmttst-zones.tsv
# The conversion cases of ICU4C's calendar.txt (dadrcal.cpp).
python3 -I -B Verification/calendar_txt_cases.py $ICU_DATA/.. > Tests/Golden/calendar-txt-convert.tsv
# The date tables of ICU4C's incaltst.cpp.
python3 -I -B Verification/incaltst_cases.py $ICU_DATA/.. > Tests/Golden/incaltst-cases.tsv
# The TestBasicConversion cases of ICU4C's caltest.cpp.
python3 -I -B Verification/caltest_cases.py $ICU_DATA/.. > Tests/Golden/caltest-basic-conversion.tsv
# The table of caltest.cpp TestChineseCalendarMapping (caltestdata.h).
python3 -I -B Verification/caltest_chinese_mapping.py $ICU_DATA/.. > Tests/Golden/caltest-chinese-mapping.tsv
# The Julian dates of ICU4C's calcasts.cpp.
python3 -I -B Verification/calcasts_cases.py $ICU_DATA/.. > Tests/Golden/calcasts-cases.tsv
# The cases of one measure of ICU4C's measfmttest.cpp.
python3 -I -B Verification/measfmttest_cases.py $ICU_DATA/.. > Tests/Golden/measfmttest-cases.tsv
python3 -I -B Verification/dtfmttst_fields.py $DTFMTTST | icu $W/icu_resolve > Tests/Golden/dtfmttst-fields.tsv
wc -l Tests/Golden/dtfmttst-*.tsv | sed 's/^ *//'
}

# ---------------------------------------------------------------------------------------------------- zones
zones() {
oracle icu_offsets.cpp "$I18N"; oracle icu_zones.cpp "$I18N"; oracle icu_format_zones.cpp "$I18N"
{
echo "== zones/rules: the offset of each zone from UTC, at each hour from 1880 to 2045 =="
$VERIFY offsets -2840140800 2366841600 3600 < $W/zones.txt > $W/offsets-swift.txt
icu $W/icu_offsets -2840140800 2366841600 3600 < $W/zones.txt > $W/offsets-icu.txt
echo "zones: $(wc -l < $W/zones.txt | tr -d ' '). Hours for each zone: 1446384. Changes of the offset that ICU4C finds: $(wc -l < $W/offsets-icu.txt | tr -d ' ')"
echo "the changes that the library finds: $(cmp -s $W/offsets-swift.txt $W/offsets-icu.txt && echo 'the same, at the same hours, with the same offsets' || echo DIFFERENT)"
echo
echo "== a time zone in a pattern: 20 forms (z, Z, O, X, x, V, v), 38 zones, 7 points in time from 1900 to 2038 =="
printf '%s\n' $SAMPLE_ZONES > $W/sample-zones.txt
$VERIFY zones "$ZONE_PATTERN" $W/sample-zones.txt $ZONE_INSTANTS < $W/locales.txt > $W/zones-swift.txt
icu $W/icu_zones "$ZONE_PATTERN" $W/sample-zones.txt $ZONE_INSTANTS < $W/locales.txt > $W/zones-icu.txt
python3 -I -B Verification/compare_lines.py $W/zones-swift.txt $W/zones-icu.txt
echo
echo "== the full and long time styles, alone and with each date style: 12 zones, 4 points in time =="
printf '%s\n' Europe/Berlin America/New_York America/Los_Angeles Asia/Kolkata Asia/Tokyo Australia/Sydney Africa/Cairo America/Sao_Paulo Europe/London UTC Pacific/Apia Asia/Kathmandu > $W/style-zones.txt
$VERIFY format-zones gregorian $W/style-zones.txt 1704445623 1720958400 0 2174149845 < $W/locales.txt > $W/format-zones-swift.txt
icu $W/icu_format_zones gregorian $W/style-zones.txt 1704445623 1720958400 0 2174149845 < $W/locales.txt > $W/format-zones-icu.txt
python3 -I -B Verification/compare_lines.py $W/format-zones-swift.txt $W/format-zones-icu.txt | cut -c1-300
echo
echo "== zone monkey: the 20 forms, all $(wc -l < $W/zones.txt | tr -d ' ') zones, 10 random points in time from 1880 to 2040 (Verification/zone_monkey_instants.py), every 20th identifier (known: decision 93; sh, known-differences.md) =="
awk 'NR%20==1' $W/locales.txt > $W/zone-monkey-locales.txt
ZONE_MONKEY_INSTANTS=$(python3 -I -B Verification/zone_monkey_instants.py 10)
$VERIFY zones "$ZONE_PATTERN" $W/zones.txt $ZONE_MONKEY_INSTANTS < $W/zone-monkey-locales.txt > $W/zone-monkey-swift.txt
icu $W/icu_zones "$ZONE_PATTERN" $W/zones.txt $ZONE_MONKEY_INSTANTS < $W/zone-monkey-locales.txt > $W/zone-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/zone-monkey-swift.txt $W/zone-monkey-icu.txt | head -2 | cut -c1-300
echo
echo "== the generic names of a zone (VVVV, v, vvvv): all $(wc -l < $W/zones.txt | tr -d ' ') zones, 3 points in time =="
$VERIFY zones "VVVV | v | vvvv" $W/zones.txt 1704445623 1720958400 688546800 < $W/locales.txt > $W/generic-swift.txt
icu $W/icu_zones "VVVV | v | vvvv" $W/zones.txt 1704445623 1720958400 688546800 < $W/locales.txt > $W/generic-icu.txt
python3 -I -B Verification/compare_lines.py $W/generic-swift.txt $W/generic-icu.txt | cut -c1-300
} | tee Verification/results/zones.txt
python3 -I -B Verification/write_goldens.py zones $W
# For the tests: some zones, at each third hour.
printf '%s\n' Europe/Berlin Europe/London America/New_York America/Sao_Paulo Australia/Sydney Australia/Lord_Howe Asia/Kolkata Asia/Kathmandu Asia/Tokyo Asia/Tehran Asia/Gaza Africa/Cairo Africa/Casablanca Pacific/Apia Pacific/Chatham America/St_Johns America/Havana Europe/Dublin Europe/Busingen UTC Etc/GMT+5 US/Pacific Antarctica/Troll | icu $W/icu_offsets -2840140800 2366841600 10800 > Tests/Golden/zone-offsets-icu4c.txt
echo "Tests/Golden/zone-offsets-icu4c.txt: $(wc -l < Tests/Golden/zone-offsets-icu4c.txt | tr -d ' ') lines"
}

# ---------------------------------------------------------------------------------------------------- numbers
numbers() {
oracle icu_ranges.cpp "$I18N"; oracle icu_rule_numbers.cpp "$I18N"; oracle icu_numbers.cpp "$I18N"; oracle icu_formatters.cpp "$I18N"; oracle icu_patterns.cpp "$I18N"; oracle icu_currencies.cpp "$I18N"; oracle icu_region_currency.cpp "$I18N"; oracle icu_plurals.cpp "$I18N"
{
echo "== number ranges: the pattern of a range by numbering system, and the plural ranges, with ICU4C's data files =="
python3 -I -B Verification/number_ranges_icu_data.py Data/full.pack $ICU_DATA
echo "-- the rules of the numbering systems written by rules, with ICU4C's rbnf files:"
python3 -I -B Verification/rule_numbers_icu_data.py Data/full.pack $ICU_DATA
echo
echo "== number ranges (NumberRangeFormatter): $(wc -l < Verification/range-skeletons.txt | tr -d ' ') skeletons × 4 collapses × 4 identity fallbacks × $(wc -l < Verification/range-pairs.txt | tr -d ' ') pairs =="
$VERIFY ranges Verification/range-skeletons.txt Verification/range-pairs.txt < $W/locales.txt > $W/ranges-swift.txt
icu $W/icu_ranges Verification/range-skeletons.txt Verification/range-pairs.txt < $W/locales.txt > $W/ranges-icu.txt
python3 -I -B Verification/compare_lines.py $W/ranges-swift.txt $W/ranges-icu.txt | cut -c1-300
awk -F'\t' '$1=="en" || $1=="de" || $1=="ar"' $W/ranges-icu.txt > Tests/Golden/ranges-icu4c.txt
echo
echo "== the keywords ms and mu with a usage: every identifier with 6 values, $(wc -l < Verification/usage-skeletons.txt | tr -d ' ') skeletons, 3 numbers =="
awk '!/-NY$/ && !/^und$/ {print $0"-u-ms-metric"; print $0"-u-ms-ussystem"; print $0"-u-ms-uksystem"; print $0"-u-mu-celsius"; print $0"-u-mu-fahrenhe"; print $0"-u-mu-kelvin"}' $W/locales.txt > $W/usage-locales.txt
# BCP 47 only (decision 214): the identifiers that were in ICU's form, written in BCP 47 (ICU4C reads both).
printf 'en-US-u-ms-uksystem\nen-US-u-ms-metric\nen-u-mu-fahrenhe\nde-u-ms-ussystem\nen-GB-u-ms-uksystem\n' >> $W/usage-locales.txt
$VERIFY numbers Verification/usage-skeletons.txt Verification/usage-numbers.txt < $W/usage-locales.txt > $W/usage-swift.txt
icu $W/icu_numbers Verification/usage-skeletons.txt Verification/usage-numbers.txt < $W/usage-locales.txt > $W/usage-icu.txt
python3 -I -B Verification/compare_lines.py $W/usage-swift.txt $W/usage-icu.txt | cut -c1-300
echo
echo "== numbering systems written by rules: $(wc -l < Verification/rule-systems.txt | tr -d ' ') systems × $(wc -l < Verification/rule-numbers.txt | tr -d ' ') numbers =="
$VERIFY rule-numbers Verification/rule-systems.txt Verification/rule-numbers.txt < $W/locales.txt > $W/rules-swift.txt
icu $W/icu_rule_numbers Verification/rule-systems.txt Verification/rule-numbers.txt < $W/locales.txt > $W/rules-icu.txt
python3 -I -B Verification/compare_lines.py $W/rules-swift.txt $W/rules-icu.txt | cut -c1-300
awk -F'\t' '$1=="en" || $1=="de"' $W/rules-icu.txt > Tests/Golden/rule-numbers-icu4c.txt
echo
# CLDR's decimal formatting tests, when a CLDR checkout is next to the project (read only).
CLDR_CHECKOUT=${CLDR_CHECKOUT:-$HOME/Projects/dra8an/cldr}
if [ -d "$CLDR_CHECKOUT/common/testData/decimal" ]; then
    echo "== CLDR's decimal formatting tests ($CLDR_CHECKOUT/common/testData/decimal; Verification/compare_cldr_decimals.py) =="
    python3 -I -B Verification/compare_cldr_decimals.py "$CLDR_CHECKOUT" $VERIFY_BIN $ICU/lib $W/icu_numbers $W | head -6 | cut -c1-300
    echo
fi
echo "== number pattern monkey: 2,000 random DecimalFormat patterns (Verification/number_pattern_monkey.py) × $(wc -l < Verification/number-pattern-monkey-numbers.txt | tr -d ' ') numbers, en de ar hi fr: NumberOptionsFormatter(pattern:) and ICU4C's DecimalFormat =="
oracle icu_number_patterns.cpp "$I18N"
python3 -I -B Verification/number_pattern_monkey.py 2000 > Verification/number-pattern-monkey.txt
printf "en\nde\nar\nhi\nfr\n" | $VERIFY number-patterns Verification/number-pattern-monkey.txt Verification/number-pattern-monkey-numbers.txt > $W/number-patterns-swift.txt
printf "en\nde\nar\nhi\nfr\n" | icu $W/icu_number_patterns Verification/number-pattern-monkey.txt Verification/number-pattern-monkey-numbers.txt > $W/number-patterns-icu.txt
python3 -I -B Verification/compare_lines.py $W/number-patterns-swift.txt $W/number-patterns-icu.txt | head -2 | cut -c1-300
echo
echo "== rule number monkey: $(wc -l < Verification/rule-systems.txt | tr -d ' ') systems × 2,000 random numbers (Verification/rule_number_monkey_numbers.py), en ja zh-Hant =="
python3 -I -B Verification/rule_number_monkey_numbers.py 2000 > Verification/rule-number-monkey-numbers.txt
printf "en\nja\nzh-Hant\n" | $VERIFY rule-numbers Verification/rule-systems.txt Verification/rule-number-monkey-numbers.txt > $W/rule-monkey-swift.txt
printf "en\nja\nzh-Hant\n" | icu $W/icu_rule_numbers Verification/rule-systems.txt Verification/rule-number-monkey-numbers.txt > $W/rule-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/rule-monkey-swift.txt $W/rule-monkey-icu.txt | head -2 | cut -c1-300
echo
echo "== range monkey: the first 120 skeletons of the number monkey × 4 collapses × 4 identity fallbacks × $(wc -l < Verification/range-monkey-pairs.txt | tr -d ' ') random pairs (Verification/range_monkey_pairs.py), en de ar hi ja fr (known: 288 lines of ICU4C's approximate digits of a scaled double; with other seeds, rounding-mode-unnecessary on a Double both ways, known-differences.md) =="
python3 -I -B Verification/range_monkey_pairs.py 60 > Verification/range-monkey-pairs.txt
# The skeletons of this run's number monkey (made here: its section comes later, and the file would be the last run's).
python3 -I -B Verification/number_monkey_skeletons.py 1000 > $W/number-monkey-skeletons-for-ranges.txt
head -120 $W/number-monkey-skeletons-for-ranges.txt > $W/range-monkey-skeletons.txt
printf "en\nde\nar\nhi\nja\nfr\n" | $VERIFY ranges $W/range-monkey-skeletons.txt Verification/range-monkey-pairs.txt > $W/range-monkey-swift.txt
printf "en\nde\nar\nhi\nja\nfr\n" | icu $W/icu_ranges $W/range-monkey-skeletons.txt Verification/range-monkey-pairs.txt > $W/range-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/range-monkey-swift.txt $W/range-monkey-icu.txt | head -3 | cut -c1-300
echo
echo "== malformed skeletons: $(wc -l < Verification/number-malformed-skeletons.txt | tr -d ' ') odd and malformed skeletons (Verification/number_malformed_skeletons.py) × $(wc -l < Verification/number-malformed-numbers.txt | tr -d ' ') numbers, en ar ja (known: a negative increment, known-differences.md) =="
python3 -I -B Verification/number_malformed_skeletons.py 3000 > Verification/number-malformed-skeletons.txt
printf "en\nar\nja\n" | $VERIFY numbers Verification/number-malformed-skeletons.txt Verification/number-malformed-numbers.txt > $W/malformed-swift.txt
printf "en\nar\nja\n" | icu $W/icu_numbers Verification/number-malformed-skeletons.txt Verification/number-malformed-numbers.txt > $W/malformed-icu.txt
python3 -I -B Verification/compare_lines.py $W/malformed-swift.txt $W/malformed-icu.txt | head -2 | cut -c1-300
echo
echo "== number value monkey: $(wc -l < Verification/number-monkey-values.txt | tr -d ' ') random decimal numbers (Verification/number_monkey_values.py: up to 30 digits, exponents -30 to 30, halves, near powers of ten) × $(wc -l < Verification/number-monkey-value-skeletons.txt | tr -d ' ') skeletons, en de ar hi ja fr =="
python3 -I -B Verification/number_monkey_values.py 300 Verification/number-monkey-values.txt Verification/number-monkey-value-skeletons.txt
printf "en\nde\nar\nhi\nja\nfr\n" | $VERIFY numbers Verification/number-monkey-value-skeletons.txt Verification/number-monkey-values.txt > $W/number-values-swift.txt
printf "en\nde\nar\nhi\nja\nfr\n" | icu $W/icu_numbers Verification/number-monkey-value-skeletons.txt Verification/number-monkey-values.txt > $W/number-values-icu.txt
python3 -I -B Verification/compare_lines.py $W/number-values-swift.txt $W/number-values-icu.txt --show 10 | cut -c1-300
echo
echo "== currency monkey: $(wc -l < Verification/currency-monkey-skeletons.txt | tr -d ' ') skeletons (Verification/currency_monkey_skeletons.py: every currency of CLDR and 4 unknown codes, 3 random widths each, cash, compact, accounting) × $(wc -l < Verification/currency-monkey-numbers.txt | tr -d ' ') numbers, every 5th identifier (known: the identifiers of decision 93; the escudo with its name in pt-CV and pt-MO, known-differences.md) =="
python3 -I -B Verification/currency_monkey_skeletons.py work/cldr/common/main/en.xml > Verification/currency-monkey-skeletons.txt
awk 'NR%5==2' $W/locales.txt > $W/currency-monkey-locales.txt
$VERIFY numbers Verification/currency-monkey-skeletons.txt Verification/currency-monkey-numbers.txt < $W/currency-monkey-locales.txt > $W/currency-monkey-swift.txt
icu $W/icu_numbers Verification/currency-monkey-skeletons.txt Verification/currency-monkey-numbers.txt < $W/currency-monkey-locales.txt > $W/currency-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/currency-monkey-swift.txt $W/currency-monkey-icu.txt | head -2 | cut -c1-300
echo
echo "== unit monkey: $(wc -l < Verification/units-monkey-skeletons.txt | tr -d ' ') random unit skeletons (Verification/units_monkey_skeletons.py: prefixes, powers, products, per, mixed) × $(wc -l < Verification/units-monkey-numbers.txt | tr -d ' ') numbers, en de ar hi ja fr (known: unit/generic, 84 lines) =="
python3 -I -B Verification/units_monkey_skeletons.py work/cldr/common/main/en.xml 1500 > Verification/units-monkey-skeletons.txt
printf "en\nde\nar\nhi\nja\nfr\n" | $VERIFY numbers Verification/units-monkey-skeletons.txt Verification/units-monkey-numbers.txt > $W/units-monkey-swift.txt
printf "en\nde\nar\nhi\nja\nfr\n" | icu $W/icu_numbers Verification/units-monkey-skeletons.txt Verification/units-monkey-numbers.txt > $W/units-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/units-monkey-swift.txt $W/units-monkey-icu.txt --icu4c-32 work/cldr/common/main/en.xml | head -2 | cut -c1-300
echo
echo "== usage monkey: $(wc -l < Verification/usage-monkey-skeletons.txt | tr -d ' ') random skeletons with a usage (Verification/usage_monkey_skeletons.py: units of each category of CLDR's preferences, its usages and others) × $(wc -l < Verification/usage-monkey-numbers.txt | tr -d ' ') numbers × $(wc -l < Verification/usage-monkey-locales.txt | tr -d ' ') locales (known: masses beyond 64 bits in stones, known-differences.md) =="
python3 -I -B Verification/usage_monkey_skeletons.py work/cldr/common/supplemental/units.xml 400 Verification/usage-monkey-skeletons.txt Verification/usage-monkey-numbers.txt
$VERIFY numbers Verification/usage-monkey-skeletons.txt Verification/usage-monkey-numbers.txt < Verification/usage-monkey-locales.txt > $W/usage-monkey-swift.txt
icu $W/icu_numbers Verification/usage-monkey-skeletons.txt Verification/usage-monkey-numbers.txt < Verification/usage-monkey-locales.txt > $W/usage-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/usage-monkey-swift.txt $W/usage-monkey-icu.txt --icu4c-32 work/cldr/common/main/en.xml | head -2 | cut -c1-300
echo
echo "== number monkey: $(wc -l < Verification/number-monkey-skeletons.txt | tr -d ' ') random skeletons (Verification/number_monkey_skeletons.py) × $(wc -l < Verification/number-monkey-numbers.txt | tr -d ' ') numbers, en de ar hi ja fr =="
python3 -I -B Verification/number_monkey_skeletons.py 1000 > Verification/number-monkey-skeletons.txt
printf "en\nde\nar\nhi\nja\nfr\n" | $VERIFY numbers Verification/number-monkey-skeletons.txt Verification/number-monkey-numbers.txt > $W/number-monkey-swift.txt
printf "en\nde\nar\nhi\nja\nfr\n" | icu $W/icu_numbers Verification/number-monkey-skeletons.txt Verification/number-monkey-numbers.txt > $W/number-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/number-monkey-swift.txt $W/number-monkey-icu.txt --show 10
echo
echo "== the limits of the settings: 0 to 3 and 996 to 1002 digits of fraction, significant and integer digits (ICU4C: at most 999), in en =="
echo en | $VERIFY numbers Verification/limit-skeletons.txt Verification/limit-numbers.txt > $W/limits-swift.txt
echo en | icu $W/icu_numbers Verification/limit-skeletons.txt Verification/limit-numbers.txt > $W/limits-icu.txt
python3 -I -B Verification/compare_lines.py $W/limits-swift.txt $W/limits-icu.txt | cut -c1-300
echo
# Number formatting: skeletons of ICU (precision, rounding, grouping, signs, percent, scientific notation, numbering
# systems) with numbers as decimal texts and as doubles. 2 differences are known (Verification/known-differences.md):
# an exponent of 2 digits in digits outside of the first plane of Unicode, and a number above 10 to the power 34
# rounded to an increment.
echo "== number formatting: $(wc -l < Verification/number-skeletons.txt | tr -d ' ') skeletons, $(wc -l < Verification/numbers.txt | tr -d ' ') numbers =="
$VERIFY numbers Verification/number-skeletons.txt Verification/numbers.txt < $W/locales.txt > $W/numbers-swift.txt
icu $W/icu_numbers Verification/number-skeletons.txt Verification/numbers.txt < $W/locales.txt > $W/numbers-icu.txt
python3 -I -B Verification/compare_lines.py $W/numbers-swift.txt $W/numbers-icu.txt | head -2 | cut -c1-300
python3 -I -B Verification/known_number_differences.py $W/numbers-swift.txt $W/numbers-icu.txt
# The small formatters of a DecimalNumber (decision 109), against ICU4C's NumberFormatter with the skeleton that writes the
# same digits (Verification/formatter_cases.py writes the cases).
echo
echo "== the formatters of a DecimalNumber: $(wc -l < Verification/formatter-cases.txt | tr -d ' ') cases (formatter, number) =="
$VERIFY formatters Verification/formatter-cases.txt < $W/locales.txt > $W/formatters-swift.txt
icu $W/icu_formatters Verification/formatter-cases.txt < $W/locales.txt > $W/formatters-icu.txt
python3 -I -B Verification/compare_lines.py $W/formatters-swift.txt $W/formatters-icu.txt | cut -c1-300
python3 -I -B Verification/known_number_differences.py $W/formatters-swift.txt $W/formatters-icu.txt
awk -F'\t' '$1=="en" || $1=="de" || $1=="ar"' $W/formatters-icu.txt > Tests/Golden/formatters-icu4c.txt
# Number patterns and the styles of a locale, as ICU4C's DecimalFormat writes them.
echo
echo "== number patterns and styles: $(wc -l < Verification/number-patterns.txt | tr -d ' ') patterns and styles, $(wc -l < Verification/numbers.txt | tr -d ' ') numbers =="
$VERIFY patterns Verification/number-patterns.txt Verification/numbers.txt < $W/locales.txt > $W/patterns-swift.txt
icu $W/icu_patterns Verification/number-patterns.txt Verification/numbers.txt < $W/locales.txt > $W/patterns-icu.txt
python3 -I -B Verification/compare_lines.py $W/patterns-swift.txt $W/patterns-icu.txt | head -2 | cut -c1-300
python3 -I -B Verification/known_number_differences.py $W/patterns-swift.txt $W/patterns-icu.txt
echo
echo "== currencies: the symbol, 3 more symbols, the name, and the name for 6 plural forms, of $(wc -l < Verification/currency-codes.txt | tr -d ' ') currencies =="
$VERIFY currencies Verification/currency-codes.txt < $W/locales.txt > $W/currencies-swift.txt
icu $W/icu_currencies Verification/currency-codes.txt < $W/locales.txt > $W/currencies-icu.txt
python3 -I -B Verification/compare_lines.py $W/currencies-swift.txt $W/currencies-icu.txt | cut -c1-300
# The currency of the region of a locale (ucurr_forLocale of ICU4C): every locale, and "und" with each pair of letters as a region.
echo
echo "== the currency of the region of a locale =="
python3 -I -B -c "
import string
print('\n'.join('und-%s%s' % (a, b) for a in string.ascii_uppercase for b in string.ascii_uppercase))" | cat $W/locales.txt - > $W/region-locales.txt
$VERIFY regioncurrency < $W/region-locales.txt > $W/regioncurrency-swift.txt
icu $W/icu_region_currency < $W/region-locales.txt > $W/regioncurrency-icu.txt
python3 -I -B Verification/compare_lines.py $W/regioncurrency-swift.txt $W/regioncurrency-icu.txt | cut -c1-300
echo
echo "== plural rules: the category of $(wc -l < Verification/plural-numbers.txt | tr -d ' ') numbers, cardinal and ordinal =="
$VERIFY plurals Verification/plural-numbers.txt < $W/locales.txt > $W/plurals-swift.txt
icu $W/icu_plurals Verification/plural-numbers.txt < $W/locales.txt > $W/plurals-icu.txt
python3 -I -B Verification/compare_lines.py $W/plurals-swift.txt $W/plurals-icu.txt | cut -c1-300
echo "== plural monkey: $(wc -l < Verification/plural-monkey-numbers.txt | tr -d ' ') random decimal numbers (Verification/plural_monkey_numbers.py), cardinal and ordinal, every identifier =="
python3 -I -B Verification/plural_monkey_numbers.py 600 > Verification/plural-monkey-numbers.txt
$VERIFY plurals Verification/plural-monkey-numbers.txt < $W/locales.txt > $W/plural-monkey-swift.txt
icu $W/icu_plurals Verification/plural-monkey-numbers.txt < $W/locales.txt > $W/plural-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/plural-monkey-swift.txt $W/plural-monkey-icu.txt | cut -c1-300
} | tee Verification/results/numbers.txt
python3 -I -B Verification/write_goldens.py numbers $W
# The cases of ICU4C's number formatter test (intltest/numbertest_api.cpp), for its port.
python3 -I -B Verification/numbertest_api_cases.py $ICU_DATA/../test/intltest/numbertest_api.cpp > Tests/Golden/numbertest-api.tsv
# The lists of valid and of invalid skeletons of ICU4C's skeleton test (intltest/numbertest_skeletons.cpp).
python3 -I -B Verification/numbertest_skeleton_lists.py $ICU_DATA/../test/intltest/numbertest_skeletons.cpp > Tests/Golden/numbertest-skeletons.tsv
# The data file of ICU4C's number permutation test, for its port.
cp $ICU_DATA/../test/testdata/numberpermutationtest.txt Tests/Golden/numberpermutationtest.txt
# The data file of ICU4C's data-driven test of DecimalFormat, for its port.
cp $ICU_DATA/../test/testdata/numberformattestspecification.txt Tests/Golden/numberformattestspecification.txt
# The data file of ICU4C's data-driven test of decimal numbers (intltest/dcfmtest.cpp), for its port.
cp $ICU_DATA/../test/testdata/dcfmtest.txt Tests/Golden/dcfmtest.txt
}

# ---------------------------------------------------------------------------------------------------- units
units() {
oracle icu_units.cpp "$I18N"; oracle icu_numbers.cpp "$I18N"; oracle icu_measures.cpp "$I18N"; oracle icu_durations.cpp "$I18N"
{
# The unit data: the kind units of the pack, value by value, with the unit data files of ICU4C.
echo "== the patterns and names of units, with the data files of ICU4C =="
python3 -I -B Verification/units_icu_data.py Data/full.pack $ICU_DATA/unit | cut -c1-400
python3 -I -B Verification/duration_patterns_icu_data.py Data/full.pack $ICU_DATA/unit
python3 -I -B Verification/units_conversion_icu_data.py Data/full.pack $ICU_DATA/misc/units.txt | cut -c1-400
# Numbers with a unit of measure: every unit of CLDR in 3 widths, and the names of the units.
# ICU4C ships no unit data for sr-Cyrl-ME: it has the texts of Serbian in Latin script (Verification/known-differences.md).
echo
echo "== units: $(wc -l < Verification/units.txt | tr -d ' ') units, 3 widths, $(wc -l < Verification/unit-numbers.txt | tr -d ' ') numbers, and the names =="
$VERIFY units Verification/units.txt Verification/unit-numbers.txt < $W/locales.txt > $W/units-swift.txt
icu $W/icu_units Verification/units.txt Verification/unit-numbers.txt < $W/locales.txt > $W/units-icu.txt
python3 -I -B Verification/compare_lines.py $W/units-swift.txt $W/units-icu.txt | head -2 | cut -c1-300
# Compound units that CLDR does not have as one unit, old names of units, and units that are no units.
# (Not the names: ICU4C gives an empty name for a compound unit, the library gives none.)
echo
echo "== compound units: $(wc -l < Verification/compound-units.txt | tr -d ' ') units, 3 widths, $(wc -l < Verification/unit-numbers.txt | tr -d ' ') numbers =="
$VERIFY units Verification/compound-units.txt Verification/unit-numbers.txt < $W/locales.txt | grep -v "	name	" > $W/cunits-swift.txt
icu $W/icu_units Verification/compound-units.txt Verification/unit-numbers.txt < $W/locales.txt | grep -v "	name	" > $W/cunits-icu.txt
python3 -I -B Verification/compare_lines.py $W/cunits-swift.txt $W/cunits-icu.txt | head -2 | cut -c1-300
# Mixed units ("5 ft, 3 in") and the unit of a region for a usage, as number skeletons.
echo
echo "== mixed units and usage: $(wc -l < Verification/unit-skeletons.txt | tr -d ' ') skeletons, $(wc -l < Verification/unit-skeleton-numbers.txt | tr -d ' ') numbers =="
$VERIFY numbers Verification/unit-skeletons.txt Verification/unit-skeleton-numbers.txt < $W/locales.txt > $W/uskel-swift.txt
icu $W/icu_numbers Verification/unit-skeletons.txt Verification/unit-skeleton-numbers.txt < $W/locales.txt > $W/uskel-icu.txt
python3 -I -B Verification/compare_lines.py $W/uskel-swift.txt $W/uskel-icu.txt | head -2 | cut -c1-300
echo
echo "== several measures in one text (MeasureFormat::formatMeasures): 14 lists, 4 widths (with numeric) =="
$VERIFY measures < $W/locales.txt > $W/measures-swift.txt
icu $W/icu_measures < $W/locales.txt > $W/measures-icu.txt
python3 -I -B Verification/compare_lines.py $W/measures-swift.txt $W/measures-icu.txt | cut -c1-300
# Durations (overnight T10): DurationFormatter in its 4 styles against MeasureFormat in its 4 widths.
echo
echo "== durations (DurationFormatter, MeasureFormat::formatMeasures): $(grep -vc '^#' Verification/duration-cases.txt | tr -d ' ') durations, 4 styles =="
$VERIFY durations Verification/duration-cases.txt < $W/locales.txt > $W/durations-swift.txt
icu $W/icu_durations Verification/duration-cases.txt < $W/locales.txt > $W/durations-icu.txt
printf "en\nde\nja\nar\nfr\n" | icu $W/icu_durations Verification/duration-cases.txt > Tests/Golden/durations-icu4c.txt
python3 -I -B Verification/compare_lines.py $W/durations-swift.txt $W/durations-icu.txt --show 10 | cut -c1-300
} | tee Verification/results/units.txt
python3 -I -B Verification/write_goldens.py units $W
# CLDR's test data for the conversion of units, which ICU4C's units_test.cpp reads.
cp $ICU_DATA/../test/testdata/cldr/units/unitsTest.txt Tests/Golden/cldr-unitsTest.txt
cp $ICU_DATA/../test/testdata/cldr/units/unitPreferencesTest.txt Tests/Golden/cldr-unitPreferencesTest.txt
# The cases of 4 tests of ICU4C's units test (intltest/units_test.cpp), for their port.
python3 -I -B Verification/units_test_cases.py $ICU_DATA/../test/intltest/units_test.cpp > Tests/Golden/units-test-cases.tsv
# The unit identifiers of ICU4C's MeasureFormat test (intltest/measfmttest.cpp), for its port.
python3 -I -B Verification/measfmttest_identifiers.py $ICU_DATA/../test/intltest/measfmttest.cpp > Tests/Golden/measfmttest-identifiers.tsv
}

# ---------------------------------------------------------------------------------------------------- names
names() {
oracle icu_regions.c "$ICUUC"; oracle icu_locale_names.cpp "$I18N"
{
echo "== names/regions =="
$VERIFY regions < $W/regions-input.txt > $W/regions-swift.tsv
icu $W/icu_regions < $W/regions-input.txt > $W/regions-icu.tsv
echo "names compared: $(wc -l < $W/regions-swift.tsv | tr -d ' '). Different: $(paste -d'|' $W/regions-swift.tsv $W/regions-icu.tsv | awk -F'|' '$1 != $2' | wc -l | tr -d ' ')"
# The display names: the kinds names/languages, names/scripts, names/regions, names/locales, value by value, with
# the language and region data files of ICU4C.
echo
echo "== the display names, with the data files of ICU4C =="
python3 -I -B Verification/names_icu_data.py Data/full.pack $ICU_DATA | cut -c1-400
# Display names: the names of locales, languages, scripts, regions, variants, keys and key values, with 8 settings
# (dialect names, short names, no substitute, 3 capitalization contexts), in every locale. And the older functions
# (uloc_getDisplayName and its parts), which have no settings.
echo
echo "== display names: $(grep -vc '^u' Verification/locale-name-items.txt) items with 8 settings, $(grep -c '^u' Verification/locale-name-items.txt) items of the older functions =="
$VERIFY localenames Verification/locale-name-items.txt < $W/locales.txt > $W/lnames-swift.txt
icu $W/icu_locale_names Verification/locale-name-items.txt < $W/locales.txt > $W/lnames-icu.txt
python3 -I -B Verification/compare_lines.py $W/lnames-swift.txt $W/lnames-icu.txt | head -3 | cut -c1-300
# The codes of 3 letters in an identifier ("eng-USA"): CLDR's aliases and the 2 lists in ICU4C's code.
# CLDR's locale display name tests, when a CLDR checkout is next to the project (read only).
CLDR_CHECKOUT=${CLDR_CHECKOUT:-$HOME/Projects/dra8an/cldr}
if [ -f "$CLDR_CHECKOUT/common/testData/localeIdentifiers/localeDisplayName.txt" ]; then
    echo "== CLDR's locale display name tests ($CLDR_CHECKOUT/common/testData/localeIdentifiers/localeDisplayName.txt; Verification/compare_cldr_display_names.py) (known: dialect names with a script and a region, D50b, where icu4s follows CLDR) =="
    python3 -I -B Verification/compare_cldr_display_names.py "$CLDR_CHECKOUT" $VERIFY_BIN $ICU/lib $W/icu_locale_names $W | head -3 | cut -c1-300
    echo
fi
echo "== name monkey: $(wc -l < Verification/name-monkey-items.txt | tr -d ' ') random identifiers (Verification/name_monkey_items.py: deprecated and unknown codes, numeric regions, variants, -u-, -t-, -x-), 8 settings, 17 display locales (shn: its separator ends a sentence) (known: dialect names with a script and a region, D50b) =="
python3 -I -B Verification/name_monkey_items.py 800 > Verification/name-monkey-items.txt
printf "en\nde\nfr\nja\nzh-Hant\nar\nru\nes-419\nhi\nsr-Latn\nko\npt\nfa\nhe\nth\nund\nshn\n" > $W/name-monkey-locales.txt
$VERIFY localenames Verification/name-monkey-items.txt < $W/name-monkey-locales.txt > $W/name-monkey-swift.txt
icu $W/icu_locale_names Verification/name-monkey-items.txt < $W/name-monkey-locales.txt > $W/name-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/name-monkey-swift.txt $W/name-monkey-icu.txt | head -3 | cut -c1-300
python3 -I -B Verification/three_letter_codes.py Data/full.pack $ICU_DATA/../common/uloc.cpp | cut -c1-700
} | tee Verification/results/names.txt
python3 -I -B Verification/write_goldens.py names $W
# The cases of ICU4C's display name tests (intltest/locnmtst.cpp, loctest.cpp, cintltst/cloctst.c), for their port.
python3 -I -B Verification/locale_display_test_cases.py $ICU_DATA/../test > Tests/Golden/locale-display-tests.tsv
}

# ---------------------------------------------------------------------------------------------------- converters
converters() {
oracle icu_convert.cpp "$ICUUC"
{
# Converters with no data: texts, bytes that are not valid, surrogates with no partner; to Unicode and from it; with
# each callback; all at once (with the offsets) and in pieces of 1, 2 and 3.
CONVERTERS=(UTF-8 CESU-8 ISO-8859-1 US-ASCII UTF-16 UTF-16BE UTF-16LE UTF-32 UTF-32BE UTF-32LE "UTF-16,version=1" "UTF-16,version=2" "UTF-16BE,version=1"
            "UTF-16LE,version=1" UTF-7 "UTF-7,version=1" IMAP-mailbox-name BOCU-1 SCSU "SCSU,locale=ja")
echo "== converters with no data: ${#CONVERTERS[@]} converters =="
python3 -I -B Verification/converter_cases.py "${CONVERTERS[@]}" > $W/convert-cases1.txt
icu $W/icu_convert < $W/convert-cases1.txt > $W/convert-icu1.txt
# The way back: what ICU4C wrote, as input (whole, and with a byte changed, left out, cut off).
python3 -I -B Verification/converter_cases.py --back $W/convert-icu1.txt > $W/convert-cases2.txt
cat $W/convert-cases1.txt $W/convert-cases2.txt > $W/convert-cases.txt
$VERIFY convert < $W/convert-cases.txt > $W/convert-swift.txt
icu $W/icu_convert < $W/convert-cases.txt > $W/convert-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-swift.txt $W/convert-icu.txt | cut -c1-300
# The converters with a mapping table: all of ICU4C's mapping files, from the full data, in the same way.
TABLES=($(ls $ICU_DATA/mappings/*.ucm | sed 's|.*/||; s|\.ucm$||'))
# And EBCDIC tables with ICU4C's option swaplfnl (single-byte and with SI/SO), and one where it does not apply.
TABLES+=("ibm-1047_P100-1995,swaplfnl" "ibm-37_P100-1995,swaplfnl" "ibm-930_P120-1999,swaplfnl" "ibm-1390_P110-2003,swaplfnl" "ibm-5348_P100-1997,swaplfnl")
echo
echo "== converters with a mapping table: ${#TABLES[@]} converters =="
python3 -I -B Verification/converter_cases.py "${TABLES[@]}" > $W/convert-tables-cases1.txt
icu $W/icu_convert < $W/convert-tables-cases1.txt > $W/convert-tables-icu1.txt
python3 -I -B Verification/converter_cases.py --back $W/convert-tables-icu1.txt > $W/convert-tables-cases2.txt
cat $W/convert-tables-cases1.txt $W/convert-tables-cases2.txt > $W/convert-tables-cases.txt
$VERIFY convert < $W/convert-tables-cases.txt > $W/convert-tables-swift.txt
icu $W/icu_convert < $W/convert-tables-cases.txt > $W/convert-tables-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-tables-swift.txt $W/convert-tables-icu.txt --show 10 | cut -c1-300
# The tables of the converters with a mapping table, made by the data build from ICU4C's mapping files, with the
# .cnv files that ICU4C's own makeconv made from them, byte by byte.
echo
# The converters with states, in all their versions, with the tables that they read.
STATEFUL=(HZ "ISO_2022,locale=ja,version=0" "ISO_2022,locale=ja,version=1" "ISO_2022,locale=ja,version=2" "ISO_2022,locale=ja,version=3"
          "ISO_2022,locale=ja,version=4" "ISO_2022,locale=ko,version=0" "ISO_2022,locale=ko,version=1" "ISO_2022,locale=zh,version=0"
          "ISO_2022,locale=zh,version=1" "ISO_2022,locale=zh,version=2" LMBCS-1 LMBCS-2 LMBCS-3 LMBCS-4 LMBCS-5 LMBCS-6 LMBCS-8 LMBCS-11
          LMBCS-16 LMBCS-17 LMBCS-18 LMBCS-19 "LMBCS-1,locale=ja" "LMBCS-1,locale=ru" "LMBCS-16,locale=zhTW" "ISCII,version=0"
          "ISCII,version=1" "ISCII,version=2" "ISCII,version=3" "ISCII,version=4" "ISCII,version=5" "ISCII,version=6" "ISCII,version=7"
          "ISCII,version=8" x11-compound-text)
echo
echo "== converters with states: ${#STATEFUL[@]} converters =="
python3 -I -B Verification/converter_cases.py "${STATEFUL[@]}" > $W/convert-states-cases1.txt
icu $W/icu_convert < $W/convert-states-cases1.txt > $W/convert-states-icu1.txt
python3 -I -B Verification/converter_cases.py --back $W/convert-states-icu1.txt > $W/convert-states-cases2.txt
cat $W/convert-states-cases1.txt $W/convert-states-cases2.txt > $W/convert-states-cases.txt
$VERIFY convert < $W/convert-states-cases.txt > $W/convert-states-swift.txt
icu $W/icu_convert < $W/convert-states-cases.txt > $W/convert-states-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-states-swift.txt $W/convert-states-icu.txt --show 10 | cut -c1-300
echo
echo "== the names of the converters: canonical names, aliases, the names in each standard, ucnv_open with options =="
oracle icu_converter_names.cpp "$ICUUC"
python3 -I -B Verification/converter_names_cases.py $ICU_DATA/mappings/convrtrs.txt > $W/converter-names-cases.txt
$VERIFY converter-names < $W/converter-names-cases.txt > $W/converter-names-swift.txt
icu $W/icu_converter_names < $W/converter-names-cases.txt > $W/converter-names-icu.txt
python3 -I -B Verification/compare_converter_names.py $W/converter-names-swift.txt $W/converter-names-icu.txt | cut -c1-300
echo
echo "== ucnv_getNextUChar: the inputs to Unicode of the cases above, one code point at a time, with 3 callbacks =="
oracle icu_next_uchar.cpp "$ICUUC"
awk -F'\t' '$2=="to" && $4=="0" && ($3=="?" || $3=="0" || $3==".") {print $1"\t"$3"\t"$5}' $W/convert-cases.txt $W/convert-states-cases.txt > $W/next-uchar-cases.txt
awk -F'\t' '$2=="to" && $4=="0" && $3=="?" && NR%7==0 {print $1"\t"$3"\t"$5}' $W/convert-tables-cases.txt >> $W/next-uchar-cases.txt
$VERIFY next-uchar < $W/next-uchar-cases.txt > $W/next-uchar-swift.txt
icu $W/icu_next_uchar < $W/next-uchar-cases.txt > $W/next-uchar-icu.txt
python3 -I -B Verification/compare_lines.py $W/next-uchar-swift.txt $W/next-uchar-icu.txt | cut -c1-300
echo
echo "== ICU4C's TestRoundTrippingAllUTF (nucnvtst.c, an exhaustive test): every code point, to bytes and back =="
$VERIFY full-roundtrip BOCU-1 SCSU UTF-8 CESU-8 UTF-16BE UTF-16LE UTF-16 UTF-32BE UTF-32LE UTF-32 UTF-7 "UTF-7,version=1" IMAP-mailbox-name
echo
echo "== ucnv_convert: from one charset to another =="
oracle icu_convert_between.cpp "$ICUUC"
python3 -I -B Verification/convert_between_cases.py $W/next-uchar-cases.txt > $W/convert-between-cases.txt
$VERIFY convert-between < $W/convert-between-cases.txt > $W/convert-between-swift.txt
icu $W/icu_convert_between < $W/convert-between-cases.txt > $W/convert-between-icu.txt
python3 -I -B Verification/compare_lines.py $W/convert-between-swift.txt $W/convert-between-icu.txt | cut -c1-300
echo
echo "== what each converter is: type, sizes, CCSID, platform, fixed width, ambiguity, substitution bytes, starters =="
oracle icu_converter_info.cpp "$ICUUC"
cut -f1 $W/unicode-set-cases.txt | sort -u > $W/converter-info-cases.txt
$VERIFY converter-info < $W/converter-info-cases.txt > $W/converter-info-swift.txt
icu $W/icu_converter_info < $W/converter-info-cases.txt > $W/converter-info-icu.txt
python3 -I -B Verification/compare_lines.py $W/converter-info-swift.txt $W/converter-info-icu.txt | cut -c1-300
echo
echo "== the converter selector (ucnvsel) of all converters, on ICU4C's ConverterSelectorTestUTF8.txt =="
oracle icu_converter_selector.cpp "$ICUUC"
$VERIFY converter-selector Tests/Golden/ConverterSelectorTestUTF8.txt > $W/converter-selector-swift.txt
icu $W/icu_converter_selector Tests/Golden/ConverterSelectorTestUTF8.txt > $W/converter-selector-icu.txt
python3 -I -B Verification/compare_lines.py $W/converter-selector-swift.txt $W/converter-selector-icu.txt | cut -c1-300
echo
echo "== the Unicode sets of all converters, roundtrip and with fallbacks =="
oracle icu_unicode_set.cpp "$ICUUC"
for NAME in "${TABLES[@]}" "${CONVERTERS[@]}" "${STATEFUL[@]}" gb18030; do printf '%s\t0\n%s\t1\n' "$NAME" "$NAME"; done > $W/unicode-set-cases.txt
$VERIFY unicode-set < $W/unicode-set-cases.txt > $W/unicode-set-swift.txt
icu $W/icu_unicode_set < $W/unicode-set-cases.txt > $W/unicode-set-icu.txt
python3 -I -B Verification/compare_lines.py $W/unicode-set-swift.txt $W/unicode-set-icu.txt | cut -c1-300
echo
echo "== the alias table, with ICU4C's cnvalias.icu =="
python3 -I -B Verification/converters_icu_data.py --aliases $ICU_DATA/mappings/convrtrs.txt ${ICU_CNV:-experiments/02-icu4c-manifest/work/build-full/data/out/build/icudt80l}/cnvalias.icu
echo
echo "== the tables of the converters with a mapping table, with ICU4C's .cnv files =="
python3 -I -B Verification/converters_icu_data.py $ICU_DATA/mappings ${ICU_CNV:-experiments/02-icu4c-manifest/work/build-full/data/out/build/icudt80l} --show 10
echo
echo "== converter monkey, tables: 200 random texts from each converter's own repertoire and 200 random byte sequences of its own (Verification/converter_monkey_cases.py), random callbacks and pieces =="
python3 -I -B Verification/converter_monkey_cases.py $ICU_DATA/mappings 200 > $W/convert-monkey-cases.txt
$VERIFY convert < $W/convert-monkey-cases.txt > $W/convert-monkey-swift.txt
icu $W/icu_convert < $W/convert-monkey-cases.txt > $W/convert-monkey-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-monkey-swift.txt $W/convert-monkey-icu.txt --show 10 | cut -c1-300
echo "== converter monkey, states: 150 random texts for each of ${#STATEFUL[@]} converters with states (Verification/converter_monkey_stateful.py), and ICU4C's bytes for them back, whole and changed =="
python3 -I -B Verification/converter_monkey_stateful.py $ICU_DATA/mappings 150 "${STATEFUL[@]}" > $W/convert-monkey-states1.txt
icu $W/icu_convert < $W/convert-monkey-states1.txt > $W/convert-monkey-states1-icu.txt
python3 -I -B Verification/converter_cases.py --back $W/convert-monkey-states1-icu.txt > $W/convert-monkey-states2.txt
cat $W/convert-monkey-states1.txt $W/convert-monkey-states2.txt > $W/convert-monkey-states.txt
$VERIFY convert < $W/convert-monkey-states.txt > $W/convert-monkey-states-swift.txt
icu $W/icu_convert < $W/convert-monkey-states.txt > $W/convert-monkey-states-icu.txt
python3 -I -B Verification/compare_conversions.py $W/convert-monkey-states-swift.txt $W/convert-monkey-states-icu.txt --show 10 | cut -c1-300
} | tee Verification/results/converters.txt
python3 -I -B Verification/write_goldens.py converters $W
# The cases of ICU4C's data-driven conversion test (testdata/conversion.txt), for its port.
python3 -I -B Verification/conversion_txt_cases.py $ICU_DATA/.. > Tests/Golden/conversion-txt.tsv
# ICU4C's test converters, made from its test data by the port of makeconv, for the ported tests.
python3 -I -B Verification/test_converters.py $ICU_DATA/../test/testdata > Tests/Golden/icu4c-test-converters.tsv
# The cases of the helpers of ICU4C's C tests of converters.
python3 -I -B Verification/c_test_cases.py $ICU_DATA/.. nucnvtst.c > Tests/Golden/c-test-cases.tsv
python3 -I -B Verification/c_test_cases.py $ICU_DATA/.. ncnvfbts.c 2>/dev/null > Tests/Golden/c-fallback-cases.tsv
python3 -I -B Verification/c_next_uchar_cases.py $ICU_DATA/.. > Tests/Golden/c-next-uchar-cases.tsv
python3 -I -B Verification/c_roundtrip_cases.py $ICU_DATA/.. > Tests/Golden/c-roundtrip-cases.tsv
python3 -I -B Verification/c_callback_cases.py $ICU_DATA/.. > Tests/Golden/c-callback-cases.tsv
python3 -I -B Verification/c_ncnvtst_cases.py $ICU_DATA/.. 2>/dev/null > Tests/Golden/c-ncnvtst-cases.tsv
}

lists() {
oracle icu_lists.cpp "$I18N"
{
echo "== lists: 9 styles, $(wc -l < Verification/list-cases.txt | tr -d ' ') cases (Verification/list-cases.txt) =="
$VERIFY lists Verification/list-cases.txt < $W/locales.txt > $W/lists-swift.txt
icu $W/icu_lists Verification/list-cases.txt < $W/locales.txt > $W/lists-icu.txt
python3 -I -B Verification/compare_lines.py $W/lists-swift.txt $W/lists-icu.txt --show 10
echo "== lists: the place of each item (FormattedList's element fields; decision 167), the same cases =="
$VERIFY lists Verification/list-cases.txt parts < $W/locales.txt > $W/lists-parts-swift.txt
icu $W/icu_lists Verification/list-cases.txt parts < $W/locales.txt > $W/lists-parts-icu.txt
python3 -I -B Verification/compare_lines.py $W/lists-parts-swift.txt $W/lists-parts-icu.txt --show 10
echo "== list monkey: $(wc -l < Verification/list-monkey-cases.txt | tr -d ' ') random lists (Verification/list_monkey_cases.py), 9 styles, the texts and the places of the items (known: the 7 identifiers of decision 93) =="
python3 -I -B Verification/list_monkey_cases.py 400 > Verification/list-monkey-cases.txt
$VERIFY lists Verification/list-monkey-cases.txt < $W/locales.txt > $W/list-monkey-swift.txt
icu $W/icu_lists Verification/list-monkey-cases.txt < $W/locales.txt > $W/list-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/list-monkey-swift.txt $W/list-monkey-icu.txt | head -2 | cut -c1-300
$VERIFY lists Verification/list-monkey-cases.txt parts < $W/locales.txt > $W/list-monkey-parts-swift.txt
icu $W/icu_lists Verification/list-monkey-cases.txt parts < $W/locales.txt > $W/list-monkey-parts-icu.txt
python3 -I -B Verification/compare_lines.py $W/list-monkey-parts-swift.txt $W/list-monkey-parts-icu.txt | head -2 | cut -c1-300
# The golden file of the Swift tests: ICU4C's lists in some locales.
printf "en\nes\nes-MX\nhe\nde\nja\nar\nen-IN\n" | icu $W/icu_lists Verification/list-cases.txt > Tests/Golden/lists-icu4c.txt
} | tee Verification/results/lists.txt
}

normalization() {
oracle icu_normalize.cpp "$ICUUC"
{
echo "== normalization: every code point alone, the texts of NormalizationTest.txt, of Verification/normalization-order-texts.txt and 20,000 random ones (Verification/normalization_monkey_texts.py), in NFC, NFD, NFKC, NFKD, FCD, FCC (the text, the quick check, isNormalized) =="
# And texts with marks in and out of canonical order, for FCD and FCC (decision 171).
# And random texts of the pools that composition and canonical order read (Verification/normalization_monkey_texts.py).
python3 -I -B Verification/normalization_monkey_texts.py 20000 > Verification/normalization-monkey-texts.txt
{ echo all; { grep -v "^#\|^@" Tests/Golden/NormalizationTest.txt | cut -d';' -f1-5 | tr ';' '\n'; grep -v "^#" Verification/normalization-order-texts.txt; grep -v "^#" Verification/normalization-monkey-texts.txt; } | grep -v '^$' | sort -u; } > $W/normalize-input.txt
$VERIFY normalize < $W/normalize-input.txt > $W/normalize-swift.txt
icu $W/icu_normalize < $W/normalize-input.txt > $W/normalize-icu.txt
echo "texts compared: $(wc -l < $W/normalize-swift.txt | tr -d ' '). Different: $(paste -d'|' $W/normalize-swift.txt $W/normalize-icu.txt | awk -F'|' '$1 != $2' | wc -l | tr -d ' ')"
paste -d'|' $W/normalize-swift.txt $W/normalize-icu.txt | awk -F'|' '$1 != $2' | head -5 | sed 's/|/   ICU4C: /'
} | tee Verification/results/normalization.txt
}

segmentation() {
oracle icu_segment.cpp "$I18N"
{
echo "== segmentation: grapheme clusters, words, sentences, $(wc -l < Verification/segment-texts.txt | tr -d ' ') texts (Verification/segment-texts.txt) =="
$VERIFY segment Verification/segment-texts.txt < $W/locales.txt > $W/segment-swift.txt
icu $W/icu_segment Verification/segment-texts.txt < $W/locales.txt > $W/segment-icu.txt
python3 -I -B Verification/compare_lines.py $W/segment-swift.txt $W/segment-icu.txt --show 10
printf "en\nen-US-POSIX\nel\nde\nar\nhe\nru\nhi\n" | icu $W/icu_segment Verification/segment-texts.txt > Tests/Golden/segment-icu4c.txt
# The scripts with dictionaries (overnight T6): Thai, Lao, Burmese, Khmer, Chinese, Japanese texts (Verification/segment_dictionary_texts.py).
python3 -I -B Verification/segment_dictionary_texts.py $ICU_DATA/../test/testdata work/cldr-production/common/main > Verification/segment-dictionary-texts.txt
echo "== segmentation with dictionaries: $(wc -l < Verification/segment-dictionary-texts.txt | tr -d ' ') texts of Thai, Lao, Burmese, Khmer, Chinese, Japanese (Verification/segment_dictionary_texts.py), en th lo km my ja zh zh-Hant =="
printf "en\nth\nlo\nkm\nmy\nja\nzh\nzh-Hant\n" | $VERIFY segment Verification/segment-dictionary-texts.txt > $W/segment-dictionary-swift.txt
printf "en\nth\nlo\nkm\nmy\nja\nzh\nzh-Hant\n" | icu $W/icu_segment Verification/segment-dictionary-texts.txt > $W/segment-dictionary-icu.txt
python3 -I -B Verification/compare_lines.py $W/segment-dictionary-swift.txt $W/segment-dictionary-icu.txt --show 10
# No sentence break after abbreviations (overnight T7): ss=standard in every locale with a list, some of their regions, ja (none).
python3 -I -B Verification/sentence_abbreviation_texts.py $ICU_DATA/brkitr > Verification/sentence-abbreviation-texts.txt
echo "== sentences after abbreviations (ss=standard): $(wc -l < Verification/sentence-abbreviation-texts.txt | tr -d ' ') texts (Verification/sentence_abbreviation_texts.py), 13 locales and en without it =="
# BCP 47 only (decision 214).
printf "de-u-ss-standard\nen-u-ss-standard\nes-u-ss-standard\nfr-u-ss-standard\nit-u-ss-standard\npt-u-ss-standard\nru-u-ss-standard\nen-GB-u-ss-standard\npt-PT-u-ss-standard\nde-AT-u-ss-standard\nfr-CA-u-ss-standard\nes-MX-u-ss-standard\nja-u-ss-standard\nen\n" > $W/abbreviation-locales.txt
$VERIFY segment Verification/sentence-abbreviation-texts.txt < $W/abbreviation-locales.txt | grep "	sentence	" > $W/segment-abbreviation-swift.txt
icu $W/icu_segment Verification/sentence-abbreviation-texts.txt < $W/abbreviation-locales.txt | grep "	sentence	" > $W/segment-abbreviation-icu.txt
python3 -I -B Verification/compare_lines.py $W/segment-abbreviation-swift.txt $W/segment-abbreviation-icu.txt --show 10
# ICU4C's monkey tests (rbbitst.cpp TestMonkey) on icu4s: random texts of the classes of the break properties, in en.
python3 -I -B Verification/segment_monkey_texts.py $ICU_DATA/unidata/ppucd.txt 2000 > Verification/segment-monkey-texts.txt
echo "== segmentation monkey: $(grep -cv '^#' Verification/segment-monkey-texts.txt | tr -d ' ') random texts (Verification/segment_monkey_texts.py), en =="
echo en | $VERIFY segment Verification/segment-monkey-texts.txt > $W/segment-monkey-swift.txt
echo en | icu $W/icu_segment Verification/segment-monkey-texts.txt > $W/segment-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/segment-monkey-swift.txt $W/segment-monkey-icu.txt --show 10
cp $W/segment-monkey-icu.txt Tests/Golden/segment-monkey-icu4c.txt
} | tee Verification/results/segmentation.txt
}

casemap() {
oracle icu_casemap.cpp "$I18N"
{
echo "== casemap: every code point alone in root; $(wc -l < Verification/casemap-texts.txt | tr -d ' ') texts (Verification/casemap-texts.txt) in every locale; 5 forms =="
echo und | $VERIFY casemap all > $W/casemap-all-swift.txt
echo und | icu $W/icu_casemap all > $W/casemap-all-icu.txt
python3 -I -B Verification/compare_lines.py $W/casemap-all-swift.txt $W/casemap-all-icu.txt --show 10
$VERIFY casemap Verification/casemap-texts.txt < $W/locales.txt > $W/casemap-swift.txt
icu $W/icu_casemap Verification/casemap-texts.txt < $W/locales.txt > $W/casemap-icu.txt
python3 -I -B Verification/compare_lines.py $W/casemap-swift.txt $W/casemap-icu.txt --show 10
printf "en\ntr\naz\nlt\nel\nnl\nhy\nde\n" | icu $W/icu_casemap Verification/casemap-texts.txt > Tests/Golden/casemap-icu4c.txt
# Random texts of the pools that the rules of context and language read (Verification/casemap_monkey_texts.py), in the
# locales whose rules differ.
python3 -I -B Verification/casemap_monkey_texts.py 3000 > Verification/casemap-monkey-texts.txt
echo "== casemap monkey: $(wc -l < Verification/casemap-monkey-texts.txt | tr -d ' ') random texts (Verification/casemap_monkey_texts.py), 10 locales, 5 forms =="
printf "und\nen\ntr\naz\nlt\nel\nnl\nhy\nde\nru\n" | $VERIFY casemap Verification/casemap-monkey-texts.txt > $W/casemap-monkey-swift.txt
printf "und\nen\ntr\naz\nlt\nel\nnl\nhy\nde\nru\n" | icu $W/icu_casemap Verification/casemap-monkey-texts.txt > $W/casemap-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/casemap-monkey-swift.txt $W/casemap-monkey-icu.txt --show 10
} | tee Verification/results/casemap.txt
}

collation() {
oracle icu_collation.cpp "$I18N"
{
echo "== collation: the sort keys of $(wc -l < Verification/collation-strings.txt | tr -d ' ') strings (Verification/collation-strings.txt), 8 sets of options, in every locale =="
$VERIFY collate Verification/collation-strings.txt < $W/locales.txt > $W/collate-swift.txt
icu $W/icu_collation Verification/collation-strings.txt < $W/locales.txt > $W/collate-icu.txt
python3 -I -B Verification/compare_lines.py $W/collate-swift.txt $W/collate-icu.txt --show 10
# Random FCD strings of the pools that tailorings and options read (Verification/collation_monkey_strings.py), in 60
# locales with tailorings.
python3 -I -B Verification/collation_monkey_strings.py 1500 > Verification/collation-monkey-strings.txt
echo "== collation monkey: $(wc -l < Verification/collation-monkey-strings.txt | tr -d ' ') random strings (Verification/collation_monkey_strings.py), 8 sets of options, $(wc -l < Verification/collation-monkey-locales.txt | tr -d ' ') locales =="
$VERIFY collate Verification/collation-monkey-strings.txt < Verification/collation-monkey-locales.txt > $W/collate-monkey-swift.txt
icu $W/icu_collation Verification/collation-monkey-strings.txt < Verification/collation-monkey-locales.txt > $W/collate-monkey-icu.txt
python3 -I -B Verification/compare_lines.py $W/collate-monkey-swift.txt $W/collate-monkey-icu.txt --show 10
echo "== collation types: the same, for $(wc -l < Verification/collation-type-locales.txt | tr -d ' ') identifiers with the keyword co (Verification/collation-type-locales.txt) =="
$VERIFY collate Verification/collation-strings.txt < Verification/collation-type-locales.txt > $W/collate-types-swift.txt
icu $W/icu_collation Verification/collation-strings.txt < Verification/collation-type-locales.txt > $W/collate-types-icu.txt
python3 -I -B Verification/compare_lines.py $W/collate-types-swift.txt $W/collate-types-icu.txt --show 10
echo "== collation keywords: the same, for $(wc -l < Verification/collation-keyword-locales.txt | tr -d ' ') identifiers with option keywords (-u-ks-, -u-kn-, ...; Verification/collation-keyword-locales.txt; decision 164) =="
$VERIFY collate Verification/collation-strings.txt < Verification/collation-keyword-locales.txt > $W/collate-keywords-swift.txt
icu $W/icu_collation Verification/collation-strings.txt < Verification/collation-keyword-locales.txt > $W/collate-keywords-icu.txt
python3 -I -B Verification/compare_lines.py $W/collate-keywords-swift.txt $W/collate-keywords-icu.txt --show 10
# Collation search (decision 169): the first, the last and every match of the cases of Verification/search-cases.txt in
# 5 sets of options, in every locale and the identifiers with the keyword co, against ICU4C's usearch (its default
# attributes); the known difference: Verification/known_search_differences.py.
echo "== collation search: $(grep -vc '^#' Verification/search-cases.txt | tr -d ' ') cases, 5 sets of options, in every locale and the identifiers with the keyword co =="
oracle icu_search.cpp "$I18N"
cat $W/locales.txt Verification/collation-type-locales.txt > $W/search-locales.txt
$VERIFY search Verification/search-cases.txt < $W/search-locales.txt > $W/search-swift.txt
icu $W/icu_search Verification/search-cases.txt < $W/search-locales.txt > $W/search-icu.txt
python3 -I -B Verification/known_search_differences.py $W/search-swift.txt $W/search-icu.txt

# ICU4C's other root, implicithan (decision 168): ICU4C with that root in ICU_DATA (its collation bundles are the same on both roots),
# the strings with Han characters of several blocks (Verification/collation-han-strings.txt).
mkdir -p $W/implicithan-data/icudt80l/coll && cp work/icu-collation/ucadata-implicithan.icu $W/implicithan-data/icudt80l/coll/ucadata.icu
echo "== collation on the root implicithan: $(wc -l < Verification/collation-han-strings.txt | tr -d ' ') strings, 8 sets of options, in every locale and the identifiers with the keyword co =="
cat $W/locales.txt Verification/collation-type-locales.txt > $W/collate-implicithan-locales.txt
$VERIFY collate Verification/collation-han-strings.txt implicithan < $W/collate-implicithan-locales.txt > $W/collate-implicithan-swift.txt
ICU_DATA=$W/implicithan-data icu $W/icu_collation Verification/collation-han-strings.txt < $W/collate-implicithan-locales.txt > $W/collate-implicithan-icu.txt
python3 -I -B Verification/compare_lines.py $W/collate-implicithan-swift.txt $W/collate-implicithan-icu.txt --show 10
printf "en\nde\nsv\nes\nja\nzh\nzh-Hant\nko\nth\ntr\n" | icu $W/icu_collation Verification/collation-strings.txt > Tests/Golden/collation-icu4c.txt
} | tee Verification/results/collation.txt
}

bidi() {
oracle icu_bidi.cpp "$ICUUC"
{
python3 -I -B Verification/bidi_texts.py 20000 > $W/bidi-texts.txt
echo "== bidi: the paragraphs, levels and visual order of $(wc -l < $W/bidi-texts.txt | tr -d ' ') random texts (Verification/bidi_texts.py), 3 directions =="
$VERIFY bidi < $W/bidi-texts.txt > $W/bidi-swift.txt
icu $W/icu_bidi < $W/bidi-texts.txt > $W/bidi-icu.txt
python3 -I -B Verification/compare_bidi.py $W/bidi-swift.txt $W/bidi-icu.txt --show 10
} | tee Verification/results/bidi.txt
}

properties() {
oracle icu_properties.cpp "$ICUUC"
{
echo "== properties: every code point in each of $(grep -cv '^#' DataBuild/properties.tsv) property kinds (DataBuild/properties.tsv) but the names of properties and of characters =="
$VERIFY properties > $W/properties-swift.txt
grep -v '^#' DataBuild/properties.tsv | awk -F'\t' '$3 != "names" && $3 != "charnames" {print $3 "\t" $4}' | icu $W/icu_properties > $W/properties-icu.txt
python3 -I -B Verification/compare_lines.py $W/properties-swift.txt $W/properties-icu.txt --show 10
# The character names (decision 177): every code point's name, alias and extended name, and the lookup of each of them
# and of a loose form (Verification/oracle/icu_names.cpp).
oracle icu_names.cpp "$ICUUC"
echo "== properties: the character names of every code point (name, alias, extended name, 4 lookups) =="
$VERIFY names > $W/names-swift.txt
icu $W/icu_names > $W/names-icu.txt
python3 -I -B Verification/compare_exact.py $W/names-swift.txt $W/names-icu.txt --show 10
} | tee Verification/results/properties.txt
}

unicodeset() {
oracle icu_unicodeset.cpp "$ICUUC"
{
python3 -I -B Verification/unicodeset_patterns.py > $W/unicodeset-patterns.txt
# The patterns of ICU4C's own UnicodeSet tests, for the parser of ICU4C 80 (decision 162).
python3 -I -B Verification/unicodeset_test_patterns.py $ICU_DATA/../test/intltest/usettest.cpp >> $W/unicodeset-patterns.txt
echo "== unicodeset: the pattern, ranges and strings of $(wc -l < $W/unicodeset-patterns.txt | tr -d ' ') patterns (Verification/unicodeset-patterns.txt and every property and value) =="
$VERIFY unicodeset < $W/unicodeset-patterns.txt > $W/unicodeset-swift.txt
icu $W/icu_unicodeset < $W/unicodeset-patterns.txt > $W/unicodeset-icu.txt
python3 -I -B Verification/compare_exact.py $W/unicodeset-swift.txt $W/unicodeset-icu.txt --inputs $W/unicodeset-patterns.txt --show 12
echo "== unicodeset monkey: $(wc -l < Verification/unicodeset-monkey-patterns.txt | tr -d ' ') random patterns (Verification/unicodeset_monkey_patterns.py: nested sets, operations, properties in every form, escapes, strings; some not valid) =="
python3 -I -B Verification/unicodeset_monkey_patterns.py 10000 > Verification/unicodeset-monkey-patterns.txt
$VERIFY unicodeset < Verification/unicodeset-monkey-patterns.txt > $W/unicodeset-monkey-swift.txt
icu $W/icu_unicodeset < Verification/unicodeset-monkey-patterns.txt > $W/unicodeset-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/unicodeset-monkey-swift.txt $W/unicodeset-monkey-icu.txt --inputs Verification/unicodeset-monkey-patterns.txt --show 10
# A UnicodeSet in Swift's Regex (decision 178): "<set>+" on the cases of Verification/regex-set-cases.txt, against ICU4C's
# regular expressions.
oracle icu_regex_sets.cpp "$I18N"
echo "== unicodeset: a set in Swift's Regex, $(grep -cv '^#' Verification/regex-set-cases.txt | tr -d ' ') cases, every match of <set>+ =="
$VERIFY regex-sets Verification/regex-set-cases.txt > $W/rs-swift.txt
icu $W/icu_regex_sets Verification/regex-set-cases.txt > $W/rs-icu.txt
python3 -I -B Verification/compare_exact.py $W/rs-swift.txt $W/rs-icu.txt --show 10
} | tee Verification/results/unicodeset.txt
}

idna() {
oracle icu_idna.cpp "$ICUUC"
{
python3 -I -B Verification/idna_inputs.py $ICU_DATA/../test/testdata/IdnaTestV2.txt > $W/idna-inputs.txt
echo "== idna: $(wc -l < $W/idna-inputs.txt | tr -d ' ') texts (the sources of IdnaTestV2.txt), 4 functions, 5 sets of options =="
$VERIFY idna < $W/idna-inputs.txt > $W/idna-swift.txt
icu $W/icu_idna < $W/idna-inputs.txt > $W/idna-icu.txt
python3 -I -B Verification/compare_exact.py $W/idna-swift.txt $W/idna-icu.txt --inputs $W/idna-inputs.txt --show 12
# Random domain names (Verification/idna_monkey_inputs.py): bidi, deviations, contextual rules, Punycode, separators.
python3 -I -B Verification/idna_monkey_inputs.py 8000 > Verification/idna-monkey-inputs.txt
echo "== idna monkey: $(wc -l < Verification/idna-monkey-inputs.txt | tr -d ' ') random names (Verification/idna_monkey_inputs.py), 4 functions, 5 sets of options =="
$VERIFY idna < Verification/idna-monkey-inputs.txt > $W/idna-monkey-swift.txt
icu $W/icu_idna < Verification/idna-monkey-inputs.txt > $W/idna-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/idna-monkey-swift.txt $W/idna-monkey-icu.txt --inputs Verification/idna-monkey-inputs.txt --show 12
} | tee Verification/results/idna.txt
}

spoof() {
oracle icu_spoof.cpp "$I18N"
{
python3 -I -B Verification/spoof_inputs.py 5000 > $W/spoof-inputs.txt
echo "== spoof: the checks, skeletons and bidi skeletons of 8,000 random identifiers, areConfusable and areBidiConfusable of 16,000 pairs (Verification/spoof_inputs.py) =="
$VERIFY spoof < $W/spoof-inputs.txt > $W/spoof-swift.txt
icu $W/icu_spoof < $W/spoof-inputs.txt > $W/spoof-icu.txt
python3 -I -B Verification/compare_exact.py $W/spoof-swift.txt $W/spoof-icu.txt --inputs $W/spoof-inputs.txt --show 12
} | tee Verification/results/spoof.txt
}

alphaindex() {
oracle icu_alphaindex.cpp "$I18N"
{
echo "== alphaindex: the labels of every locale, alone and with the labels of English, the buckets of $(wc -l < Verification/alphaindex-names.txt | tr -d ' ') names (Verification/alphaindex-names.txt) in both, and the names as records in sections =="
$VERIFY alphaindex Verification/alphaindex-names.txt < $W/locales.txt > $W/alphaindex-swift.txt
icu $W/icu_alphaindex Verification/alphaindex-names.txt < $W/locales.txt > $W/alphaindex-icu.txt
python3 -I -B Verification/compare_exact.py $W/alphaindex-swift.txt $W/alphaindex-icu.txt --show 10
echo "== alphaindex monkey: $(wc -l < Verification/alphaindex-monkey-names.txt | tr -d ' ') random names (Verification/alphaindex_monkey_names.py: many scripts, marks, digits, punctuation, empty), every identifier =="
python3 -I -B Verification/alphaindex_monkey_names.py 400 > Verification/alphaindex-monkey-names.txt
$VERIFY alphaindex Verification/alphaindex-monkey-names.txt < $W/locales.txt > $W/alphaindex-monkey-swift.txt
icu $W/icu_alphaindex Verification/alphaindex-monkey-names.txt < $W/locales.txt > $W/alphaindex-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/alphaindex-monkey-swift.txt $W/alphaindex-monkey-icu.txt --show 10
} | tee Verification/results/alphaindex.txt
}

dateparse() {
oracle icu_dateparse.cpp "$I18N"
{
printf 'en\nde\nfr\nes\nit\npt\nru\nuk\npl\ntr\nar\nfa\nhe\nhi\nth\nzh\nzh-Hant\nja\nko\nvi\n' > $W/dateparse-locales.txt
$VERIFY dateparse-texts 2026 gregorian < $W/locales.txt > $W/dateparse-inputs.txt
$VERIFY dateparse-texts 2027 $OTHER_CALENDARS < $W/dateparse-locales.txt >> $W/dateparse-inputs.txt
echo "== dateparse: $(wc -l < $W/dateparse-inputs.txt | tr -d ' ') texts (what DatePatternFormatter writes of 6 instants with 8 style pairs and 4 patterns, in every locale in the Gregorian calendar and in 20 locales in the other calendars, 3 seeded changes of each), strict parse (setLenient(false), the 4 leniencies off), in UTC, 2-digit years from 1950: success, parse position or error index, milliseconds =="
$VERIFY dateparse < $W/dateparse-inputs.txt > $W/dateparse-swift.txt
icu $W/icu_dateparse < $W/dateparse-inputs.txt > $W/dateparse-icu.txt
python3 -I -B Verification/compare_exact.py $W/dateparse-swift.txt $W/dateparse-icu.txt --show 25
} | tee Verification/results/dateparse.txt
}

numberparse() {
oracle icu_numberparse.cpp "$I18N"
{
$VERIFY numberparse-texts 2026 < $W/locales.txt > $W/numberparse-inputs.txt
echo "== numberparse: $(wc -l < $W/numberparse-inputs.txt | tr -d ' ') texts (what DecimalFormatter and PercentFormatter write of 21 numbers in every locale, 4 seeded changes of each, 28 fixed texts), strict parse (setLenient(false)): success, parse position or error index, value =="
$VERIFY numberparse < $W/numberparse-inputs.txt | python3 -I -B Verification/normalize_numberparse.py > $W/numberparse-swift.txt
icu $W/icu_numberparse < $W/numberparse-inputs.txt | python3 -I -B Verification/normalize_numberparse.py > $W/numberparse-icu.txt
python3 -I -B Verification/compare_exact.py $W/numberparse-swift.txt $W/numberparse-icu.txt --show 25
} | tee Verification/results/numberparse.txt
}

calendararithmetic() {
oracle icu_calendar_arithmetic.cpp "$I18N"
{
python3 -I -B Verification/calendar_arithmetic_cases.py ${MONKEY_SEED:-20261207} > $W/calendar-arithmetic-cases.txt
echo "== calendararithmetic: PlainDate's added and until (Temporal, decision 102) against ICU4C's Calendar::add and fieldDifference: $(wc -l < $W/calendar-arithmetic-cases.txt | tr -d ' ') cases in 16 calendars (Verification/calendar_arithmetic_cases.py); the kinds of difference in Verification/known-differences.md =="
$VERIFY calendar-arithmetic < $W/calendar-arithmetic-cases.txt > $W/calendar-arithmetic-swift.txt
icu $W/icu_calendar_arithmetic < $W/calendar-arithmetic-cases.txt > $W/calendar-arithmetic-icu.txt
python3 -I -B Verification/calendar_arithmetic_known.py $W/calendar-arithmetic-swift.txt $W/calendar-arithmetic-icu.txt $VERIFY_BIN --show 20
} | tee Verification/results/calendararithmetic.txt
}

icu4x() {
local ORACLE
ORACLE=$(bash Scripts/build-icu4x-oracle.sh) || { echo "the ICU4X oracle does not build (Scripts/build-icu4x-oracle.sh)"; return 0; }
{
echo "== icu4x: ICU4X 2.4.0 (the clone ~/Projects/dra8an/icu4x, Verification/oracle-icu4x) where it is the bar =="
python3 -I -B Verification/calendar_arithmetic_cases.py ${MONKEY_SEED:-20261207} > $W/icu4x-arithmetic-cases.txt
echo "-- date arithmetic (decision 102): added and until on $(wc -l < $W/icu4x-arithmetic-cases.txt | tr -d ' ') cases in 16 calendars (Verification/calendar_arithmetic_cases.py)"
$VERIFY calendar-arithmetic < $W/icu4x-arithmetic-cases.txt > $W/icu4x-arithmetic-swift.txt
$ORACLE arithmetic < $W/icu4x-arithmetic-cases.txt > $W/icu4x-arithmetic-icu4x.txt
python3 -I -B Verification/compare_exact.py $W/icu4x-arithmetic-swift.txt $W/icu4x-arithmetic-icu4x.txt --show 10
python3 -I -B Verification/icu4x_days_known.py --cases > $W/icu4x-days-cases.txt
echo "-- the days of the Chinese and Korean calendars, 1645-2100 (Verification/icu4x_days_known.py)"
$VERIFY calendar-arithmetic < $W/icu4x-days-cases.txt > $W/icu4x-days-swift.txt
$ORACLE arithmetic < $W/icu4x-days-cases.txt > $W/icu4x-days-icu4x.txt
python3 -I -B Verification/icu4x_days_known.py $W/icu4x-days-swift.txt $W/icu4x-days-icu4x.txt
python3 -I -B Verification/icu4x_decimal_random.py ${MONKEY_SEED:-20261207} 50000 > $W/icu4x-decimal-cases.txt
echo "-- DecimalNumber (decision 109): $(wc -l < $W/icu4x-decimal-cases.txt | tr -d ' ') random numbers through the operations of ICU4X's tests (Verification/icu4x_decimal_random.py)"
$VERIFY decimal < $W/icu4x-decimal-cases.txt > $W/icu4x-decimal-swift.txt
$ORACLE decimal < $W/icu4x-decimal-cases.txt > $W/icu4x-decimal-icu4x.txt
python3 -I -B Verification/compare_exact.py $W/icu4x-decimal-swift.txt $W/icu4x-decimal-icu4x.txt --show 10
echo "-- the field sets (decision 108): the pattern of each field set, every locale, Gregorian; with a zone also the text (Verification/fieldset_icu4x_compare.py)"
$VERIFY fieldset-patterns Verification/fieldset-cases.txt gregorian < $W/locales.txt > $W/icu4x-fieldsets-swift.txt
$ORACLE fieldsets Verification/fieldset-cases.txt gregorian < $W/locales.txt > $W/icu4x-fieldsets-icu4x.txt
python3 -I -B Verification/fieldset_icu4x_compare.py $W/icu4x-fieldsets-swift.txt $W/icu4x-fieldsets-icu4x.txt --show 0
} | tee Verification/results/icu4x.txt
}

spellout() {
oracle icu_spellout.cpp "$I18N"
{
echo "== spellout: every public rule set of URBNF_SPELLOUT and URBNF_ORDINAL in $(wc -l < $W/locales.txt | tr -d ' ') locales, on the $(wc -l < Verification/spellout-numbers.txt | tr -d ' ') numbers of Verification/spellout-numbers.txt (int64 or double); ICU4C's default locale root =="
$VERIFY spellout Verification/spellout-numbers.txt < $W/locales.txt > $W/spellout-swift-all.txt
icu $W/icu_spellout Verification/spellout-numbers.txt < $W/locales.txt > $W/spellout-icu-all.txt
python3 -I -B Verification/spellout_known.py $W/spellout-swift-all.txt $W/spellout-swift.txt
python3 -I -B Verification/spellout_known.py $W/spellout-icu-all.txt $W/spellout-icu.txt
python3 -I -B Verification/compare_exact.py $W/spellout-swift.txt $W/spellout-icu.txt --show 25
} | tee Verification/results/spellout.txt
}

charsetdetection() {
oracle icu_charsetdetection.cpp "$I18N"
{
python3 -I -B Verification/charset_inputs.py > $W/charset-inputs.txt
echo "== charsetdetection: detectAll of $(wc -l < $W/charset-inputs.txt | tr -d ' ') inputs (Verification/charset_inputs.py), 2 settings =="
$VERIFY charsetdetection < $W/charset-inputs.txt > $W/charset-swift.txt
icu $W/icu_charsetdetection < $W/charset-inputs.txt > $W/charset-icu.txt
python3 -I -B Verification/compare_exact.py $W/charset-swift.txt $W/charset-icu.txt --show 10
python3 -I -B Verification/charset_monkey_inputs.py $W/charset-inputs.txt 3000 > Verification/charset-monkey-inputs.txt
echo "== charsetdetection monkey: $(wc -l < Verification/charset-monkey-inputs.txt | tr -d ' ') mutated inputs (Verification/charset_monkey_inputs.py: cuts, changed and inserted bytes, two encodings joined, tags), 2 settings =="
$VERIFY charsetdetection < Verification/charset-monkey-inputs.txt > $W/charset-monkey-swift.txt
icu $W/icu_charsetdetection < Verification/charset-monkey-inputs.txt > $W/charset-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/charset-monkey-swift.txt $W/charset-monkey-icu.txt --show 10
# Which detected charsets open a converter, with the full data (decision 172); the list: Verification/charset-converters.txt.
oracle icu_charset_converters.cpp "$I18N"
echo "== charsetdetection: the converter of each of the 33 detected charsets (ucnv_open, ucnv_getName) =="
$VERIFY charset-converters | sort > $W/cc-swift.txt
icu $W/icu_charset_converters | sort > $W/cc-icu.txt
python3 -I -B Verification/compare_exact.py $W/cc-swift.txt $W/cc-icu.txt --show 10
cp $W/cc-swift.txt Verification/charset-converters.txt
} | tee Verification/results/charsetdetection.txt
}

translit() {
oracle icu_translit.cpp "$I18N"
{
icu $W/icu_translit ids > $W/translit-ids.txt
echo "== translit: $(wc -l < $W/translit-ids.txt | tr -d ' ') transliterators, forward and reverse, on $(grep -cv '^#' Verification/translit-texts.txt) texts (Verification/translit-texts.txt) =="
$VERIFY translit $W/translit-ids.txt Verification/translit-texts.txt > $W/translit-swift.txt
icu $W/icu_translit $W/translit-ids.txt Verification/translit-texts.txt > $W/translit-icu.txt
$VERIFY translit $W/translit-ids.txt Verification/translit-texts.txt reverse >> $W/translit-swift.txt
icu $W/icu_translit $W/translit-ids.txt Verification/translit-texts.txt reverse >> $W/translit-icu.txt
python3 -I -B Verification/compare_exact.py $W/translit-swift.txt $W/translit-icu.txt --show 10
# Random texts of the scripts the transliterators read (Verification/translit_monkey_texts.py).
python3 -I -B Verification/translit_monkey_texts.py 200 > Verification/translit-monkey-texts.txt
echo "== translit monkey: every transliterator, forward and reverse, on $(grep -cv '^#' Verification/translit-monkey-texts.txt) random texts (Verification/translit_monkey_texts.py) =="
{ $VERIFY translit $W/translit-ids.txt Verification/translit-monkey-texts.txt; $VERIFY translit $W/translit-ids.txt Verification/translit-monkey-texts.txt reverse; } > $W/translit-monkey-swift.txt 2> /dev/null
{ icu $W/icu_translit $W/translit-ids.txt Verification/translit-monkey-texts.txt; icu $W/icu_translit $W/translit-ids.txt Verification/translit-monkey-texts.txt reverse; } > $W/translit-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/translit-monkey-swift.txt $W/translit-monkey-icu.txt --show 4
echo
# CLDR's transform tests, when a CLDR checkout is next to the project (its common/testData; read only).
CLDR_CHECKOUT=${CLDR_CHECKOUT:-$HOME/Projects/dra8an/cldr}
if [ -d "$CLDR_CHECKOUT/common/testData/transforms" ]; then
    echo "== CLDR's transform tests ($CLDR_CHECKOUT/common/testData/transforms; Verification/cldr_transform_cases.py, compare_cldr_transforms.py) =="
    python3 -I -B Verification/cldr_transform_cases.py "$CLDR_CHECKOUT" $W/translit-ids.txt > $W/cldr-transform-cases.tsv 2> /dev/null
    python3 -I -B Verification/compare_cldr_transforms.py $W/cldr-transform-cases.tsv $VERIFY_BIN $ICU/lib $W/icu_translit $W | head -6 | cut -c1-300
    echo
fi
echo "== translit rule monkey: 3,000 random rule sets (Verification/translit_rule_monkey.py) on $(grep -cv '^#' Verification/translit-rule-monkey-texts.txt) texts: Transliterator(rules:) and ICU4C's createFromRules (known: a quantifier after a character above U+FFFF, an ante context with one before the key or a set, Hex-Any after a surrogate pair, a cursor before the replaced text) =="
python3 -I -B Verification/translit_rule_monkey.py 3000 > Verification/translit-rule-monkey.txt
$VERIFY translit-rules Verification/translit-rule-monkey.txt Verification/translit-rule-monkey-texts.txt > $W/translit-rules-swift.txt
icu $W/icu_translit rules Verification/translit-rule-monkey.txt Verification/translit-rule-monkey-texts.txt > $W/translit-rules-icu.txt
python3 -I -B Verification/compare_translit_rules.py $W/translit-rules-swift.txt $W/translit-rules-icu.txt Verification/translit-rule-monkey.txt
echo
echo "== translit rule monkey, extended: 3,000 more rule sets with the dot, the end anchor, functions, cursor offsets and reverse IDs (MONKEY_EXTENDED=1) =="
MONKEY_EXTENDED=1 python3 -I -B Verification/translit_rule_monkey.py 3000 > Verification/translit-rule-monkey-extended.txt
$VERIFY translit-rules Verification/translit-rule-monkey-extended.txt Verification/translit-rule-monkey-texts.txt > $W/translit-rules-ext-swift.txt
icu $W/icu_translit rules Verification/translit-rule-monkey-extended.txt Verification/translit-rule-monkey-texts.txt > $W/translit-rules-ext-icu.txt
python3 -I -B Verification/compare_translit_rules.py $W/translit-rules-ext-swift.txt $W/translit-rules-ext-icu.txt Verification/translit-rule-monkey-extended.txt
} | tee Verification/results/translit.txt
}

stringprep() {
oracle icu_stringprep.cpp "$ICUUC"
{
python3 -I -B Verification/stringprep_inputs.py 20000 > $W/stringprep-inputs.txt
echo "== stringprep: $(wc -l < $W/stringprep-inputs.txt | tr -d ' ') texts (Verification/stringprep_inputs.py: every code point, 20,000 random texts) in the 12 profiles =="
$VERIFY stringprep < $W/stringprep-inputs.txt > $W/stringprep-swift.txt
icu $W/icu_stringprep < $W/stringprep-inputs.txt > $W/stringprep-icu.txt
python3 -I -B Verification/compare_exact.py $W/stringprep-swift.txt $W/stringprep-icu.txt --show 10
} | tee Verification/results/stringprep.txt
}

gender() {
oracle icu_gender.cpp "$I18N"
{
echo "== gender: the gender of 18 lists of persons in every locale =="
$VERIFY gender < $W/locales.txt > $W/gender-swift.txt
icu $W/icu_gender < $W/locales.txt > $W/gender-icu.txt
python3 -I -B Verification/compare_exact.py $W/gender-swift.txt $W/gender-icu.txt --show 10
} | tee Verification/results/gender.txt
}

messageformat() {
oracle icu_messageformat.cpp "$I18N"
{
echo "== messageformat: $(grep -cv '^#' Verification/messageformat-cases.txt) cases (Verification/messageformat-cases.txt) in every locale =="
$VERIFY messageformat Verification/messageformat-cases.txt < $W/locales.txt > $W/messageformat-swift.txt
icu $W/icu_messageformat Verification/messageformat-cases.txt < $W/locales.txt > $W/messageformat-icu.txt
python3 -I -B Verification/compare_exact.py $W/messageformat-swift.txt $W/messageformat-icu.txt --show 12
printf "en\nde\nru\nar\n" | icu $W/icu_messageformat Verification/messageformat-cases.txt > Tests/Golden/messageformat-icu4c.txt
# Random patterns and arguments (Verification/messageformat_monkey_cases.py) in 6 locales.
python3 -I -B Verification/messageformat_monkey_cases.py 2000 > Verification/messageformat-monkey-cases.txt
echo "== messageformat monkey: $(grep -cv '^#' Verification/messageformat-monkey-cases.txt) random cases (Verification/messageformat_monkey_cases.py), 6 locales =="
printf "en\nde\nru\nar\nja\nfr\n" | $VERIFY messageformat Verification/messageformat-monkey-cases.txt > $W/messageformat-monkey-swift.txt
printf "en\nde\nru\nar\nja\nfr\n" | icu $W/icu_messageformat Verification/messageformat-monkey-cases.txt > $W/messageformat-monkey-icu.txt
python3 -I -B Verification/compare_exact.py $W/messageformat-monkey-swift.txt $W/messageformat-monkey-icu.txt --show 8
# In a time zone with summer time (decision 157): Europe/Berlin and America/Los_Angeles.
for zone in Europe/Berlin America/Los_Angeles; do
echo "== messageformat in the time zone $zone =="
$VERIFY messageformat Verification/messageformat-cases.txt $zone < $W/locales.txt > $W/messageformat-swift-zone.txt
icu $W/icu_messageformat Verification/messageformat-cases.txt $zone < $W/locales.txt > $W/messageformat-icu-zone.txt
python3 -I -B Verification/compare_exact.py $W/messageformat-swift-zone.txt $W/messageformat-icu-zone.txt --show 6
done
} | tee Verification/results/messageformat.txt
}

# ---------------------------------------------------------------------------------------------------- run
for COMPONENT in $COMPONENTS; do
    START=$SECONDS
    echo
    echo "######## $COMPONENT"
    $COMPONENT
    echo "######## $COMPONENT: $((SECONDS - START)) s"
done

# All the component results, in one file. A component that did not run this time keeps its last result.
{
echo "The library against ICU4C. Written by Scripts/verify-icu4c.sh; each part is Verification/results/<component>.txt."
echo "ICU4C: $(grep -o 'U_ICU_VERSION "[0-9.]*"' $ICU/include/unicode/uvernum.h | head -1). CLDR of the data build: $(cat work/cldr/commit.txt 2>/dev/null || echo unknown)"
for COMPONENT in $ALL; do
    echo
    echo "######## $COMPONENT"
    cat Verification/results/$COMPONENT.txt 2>/dev/null || echo "(not run yet)"
done
} > Verification/results.txt
echo
echo "Verification/results.txt: $(echo $ALL | wc -w | tr -d ' ') components; this run: $COMPONENTS"
if [ -s $W/crashes.txt ]; then
    echo
    echo "######## THE LIBRARY'S TOOL DID NOT END WELL $(wc -l < $W/crashes.txt | tr -d ' ') TIMES ($W/crashes.txt):"
    head -20 $W/crashes.txt
    exit 1
fi

"""Writes Tests/Golden/icu4x-datetime-fixtures.tsv: the cases of ICU4X's date-time test fixtures
(components/datetime/tests/fixtures/tests/*.json) that have "semantic" options, ICU4X's field sets, which icu4s's
DateTimeFormatter has (decision 108), for Tests/PortedTests/ICU4XDateTimeFixtureTests.swift. The cases with only the
older "components" or "length" options are left out: ICU4X's own test skips them too (datetime.rs).
    python3 -I -B Verification/icu4x_datetime_fixture_cases.py [<icu4x checkout>] > Tests/Golden/icu4x-datetime-fixtures.tsv
    python3 -I -B Verification/icu4x_datetime_fixture_cases.py --lengths [<icu4x checkout>] > Tests/Golden/icu4x-datetime-length-fixtures.tsv
The second form: the cases with "length" options (ICU4C's date and time styles) and no zone, for DatePatternFormatter
(a line: file, number, locale, date and time, date style, time style, the expected text; an empty style: none). The
files with zones are left out: ICU4X's test puts their cases in zones of its own making (Pacific Daylight Time in
January, UTC for "Z").
A line: the fixture file, the number of the case in it, the locale, the date and time (ISO 8601, with an offset for a
zone), the date fields, the length, the time precision, the year style, the alignment, the zone style (empty: none),
the expected text.
"""
import glob, json, os, sys

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Projects/dra8an/icu4x")
    folder = os.path.join(root, "components/datetime/tests/fixtures/tests")
    for path in sorted(glob.glob(os.path.join(folder, "*.json"))):
        cases = json.load(open(path, encoding="utf-8"))
        if not isinstance(cases, list): continue
        for number, case in enumerate(cases):
            semantic = case["input"].get("options", {}).get("semantic")
            if not semantic: continue
            for locale, expected in case["output"]["values"].items():
                # Some values have the pattern too: {"formatted": ..., "pattern": ...}; the text is what counts.
                if isinstance(expected, dict): expected = expected["formatted"]
                fields = [os.path.basename(path), str(number), locale, case["input"]["value"], semantic.get("dateFields", ""),
                          semantic.get("length", ""), semantic.get("timePrecision", ""), semantic.get("yearStyle", ""),
                          semantic.get("alignment", ""), semantic.get("zoneStyle", ""), expected]
                assert all("\t" not in f and "\n" not in f for f in fields), fields
                print("\t".join(fields))

def lengths(root):
    folder = os.path.join(root, "components/datetime/tests/fixtures/tests")
    for path in sorted(glob.glob(os.path.join(folder, "lengths*.json"))):
        if "zones" in os.path.basename(path): continue
        for number, case in enumerate(json.load(open(path, encoding="utf-8"))):
            length = case["input"].get("options", {}).get("length")
            value = case["input"]["value"]
            if not length or "+" in value[10:] or "-" in value[10:]: continue
            for locale, expected in case["output"]["values"].items():
                if isinstance(expected, dict): expected = expected["formatted"]
                print("\t".join([os.path.basename(path), str(number), locale, value, length.get("date") or "", length.get("time") or "", expected]))

if len(sys.argv) > 1 and sys.argv[1] == "--lengths":
    lengths(sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser("~/Projects/dra8an/icu4x"))
else:
    main()

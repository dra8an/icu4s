"""Writes Tests/Golden/icu4x-datetime-patterns.tsv: ICU4X's tests of single pattern fields
(components/datetime/tests/patterns/tests/time_zones.json and dayperiods.json), for
Tests/PortedTests/ICU4XDateTimeFixtureTests.swift.
    python3 -I -B Verification/icu4x_datetime_pattern_cases.py [<icu4x checkout>] > Tests/Golden/icu4x-datetime-patterns.tsv
A line: the file, the locale, the date and time (local, ISO 8601), the offset in seconds (empty: none), the zone
identifier (empty: none), the pattern, ICU4X's expected text, and ICU4C 80's text: from the oracles of
Scripts/verify-icu4c.sh (work/verify/icu_zones with the zone, icu_pattern in UTC for the day periods; they must be
built), "-" where ICU4C has nothing to compare (an offset without a zone identifier: ICU4C formats zones).
"""
import json, os, re, sys

def offset_seconds(text):
    sign = -1 if text[0] == "-" else 1
    hours, _, minutes = text[1:].partition(":")
    return sign * (int(hours) * 3600 + int(minutes or 0) * 60)

ICU = "experiments/02-icu4c-manifest/work/icu-full/lib"
# The offset of a zone that the case names without an offset: the fixed ones of the cases.
FIXED = {"Etc/GMT": 0, "Etc/GMT+7": -7 * 3600, "Etc/Unknown": 0, "EST6EDT": -5 * 3600}

def utc_seconds(local, offset):
    from datetime import datetime, timezone
    whole = datetime.strptime(local[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)
    return int(whole.timestamp()) - offset

def icu4c(locale, local, offset, zone, pattern):
    import subprocess, tempfile
    env = {"DYLD_LIBRARY_PATH": ICU}
    if zone:
        seconds = utc_seconds(local, int(offset) if offset != "" else FIXED.get(zone, 0))
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
            f.write(zone + "\n")
        out = subprocess.run(["work/verify/icu_zones", pattern, f.name, str(seconds)], input=locale + "\n", capture_output=True, text=True, env=env).stdout
        os.unlink(f.name)
    elif offset == "":
        out = subprocess.run(["work/verify/icu_pattern", "gregorian", pattern, str(utc_seconds(local, 0))], input=locale + "\n",
                             capture_output=True, text=True, env=env).stdout
    else:
        return "-"
    return out.rstrip("\n").split("\t")[-1] if out else "-"

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Projects/dra8an/icu4x")
    folder = os.path.join(root, "components/datetime/tests/patterns/tests")
    for case in json.load(open(os.path.join(folder, "time_zones.json"), encoding="utf-8")):
        m = re.fullmatch(r"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?)([+-]\d\d(?::\d\d)?|Z)?(?:\[([^\]]+)\])?", case["datetime"])
        local, offset, zone = m.group(1), m.group(2), m.group(3) or ""
        seconds = "" if offset is None else "0" if offset == "Z" else str(offset_seconds(offset))
        for pattern, expected in case["expectations"].items():
            print("\t".join(["time_zones.json", case["locale"], local, seconds, zone, pattern, expected,
                             icu4c(case["locale"], local, seconds, zone, pattern)]))
    for group in json.load(open(os.path.join(folder, "dayperiods.json"), encoding="utf-8")):
        for test in group["test_cases"]:
            for local in test["datetimes"]:
                for expectation in test["expectations"]:
                    for pattern in expectation["patterns"]:
                        print("\t".join(["dayperiods.json", group["locale"], local, "", "", pattern, expectation["expected"],
                                         icu4c(group["locale"], local, "", "", pattern)]))

main()

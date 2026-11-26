"""Runs the skeleton cases of CLDR's datetime.json (common/testData/datetime of a CLDR checkout: a classical skeleton, a
calendar, a locale, an instant in Etc/GMT or a zone, the expected text): each tool's best pattern for the skeleton
(icu4s-verify skeletons, icu_skeletons), then that pattern at the instant (pattern; with a zone field: zones, in the
case's zone), and compares icu4s
with ICU4C, and ICU4C with CLDR's text. The cases with date and time lengths only are counted as not run.

    python3 -I -B Verification/compare_cldr_datetime.py <cldr checkout> <icu4s-verify> <ICU4C lib> <oracle folder> <work folder>
"""
import calendar, collections, datetime, json, os, subprocess, sys

cldr, verify, lib, oracles, work = sys.argv[1:6]
env = dict(os.environ, DYLD_LIBRARY_PATH=lib)
cases = json.load(open(os.path.join(cldr, "common/testData/datetime/datetime.json"), encoding="utf-8"))


def seconds(text):
    stamp, zone = text.split("[")
    zone = zone.rstrip("]")
    moment = datetime.datetime.fromisoformat(stamp.replace("Z", "+00:00"))
    return str(int(moment.timestamp())), zone


def run(command, stdin_text):
    return subprocess.run(command, input=stdin_text.encode(), capture_output=True, env=env).stdout.decode("utf-8", "replace")


count = collections.Counter()
examples = []
for case in cases:
    skeleton = case.get("classicalSkeleton")
    if skeleton is None:
        count["not run (lengths)"] += 1
        continue
    locale, cal = case["locale"], case["calendar"]
    instant, zone = seconds(case["input"])
    open(work + "/cldr-dt-sk.txt", "w").write(skeleton + "\n")
    texts = []
    for tool in ([verify], [oracles + "/icu_skeletons"]):
        line = run(tool + (["skeletons"] if tool[0] == verify else []) + [cal, work + "/cldr-dt-sk.txt"], locale + "\n").split("\n")[0].split("\t")
        pattern = line[3] if len(line) > 3 else None
        if pattern is None:
            texts.append(None)
            continue
        # A skeleton with a zone goes through the zone tools (both in the case's zone, Etc/GMT too: the pattern tools
        # write a zone at offset 0 differently); the others through the pattern tools, in the case's calendar.
        if not any(letter in skeleton for letter in "zZvVOxX"):
            command = [verify, "pattern", cal, pattern, instant] if tool[0] == verify else [oracles + "/icu_pattern", cal, pattern, instant]
            fields = run(command, locale + "\n").split("\n")[0].split("\t")
            texts.append(fields[4] if len(fields) > 4 else None)
        else:
            open(work + "/cldr-dt-zone.txt", "w").write(zone + "\n")
            command = [verify, "zones", pattern, work + "/cldr-dt-zone.txt", instant] if tool[0] == verify else [oracles + "/icu_zones", pattern, work + "/cldr-dt-zone.txt", instant]
            fields = run(command, locale + "\n").split("\n")[0].split("\t")
            texts.append(fields[4] if len(fields) > 4 else None)
    ours, icu = texts
    count["cases"] += 1
    count["not run"] += ours is None or icu is None
    count["same"] += ours == icu and ours is not None
    count["icu=cldr"] += icu == case["expected"]
    if ours != icu and len(examples) < 8:
        examples.append("    %s %s %s %s: icu4s %r, ICU4C %r, CLDR %r" % (locale, cal, skeleton, case["input"], ours, icu, case["expected"]))
print("cases with a skeleton: %d (and %d with lengths only, not run). icu4s = ICU4C: %d. ICU4C = CLDR's text: %d. Not run: %d" % (
    count["cases"], count["not run (lengths)"], count["same"], count["icu=cldr"], count["not run"]))
for line in examples:
    print(line)

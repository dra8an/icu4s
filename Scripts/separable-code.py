"""The code that each small app keeps but never calls, for all the cases at once (overnight H0, 2026-11-24).

    python3 -I -B Scripts/separable-code.py [--build] [case ...]

It writes one package, work/separable, with one executable for each case (the cases of Scripts/bench-numbers.py and of
Scripts/dead-code.py, and those below), and builds it twice in release: as it ships, and with
`-Xfrontend -internalize-at-link`, which lets the linker drop the public code that nothing calls (a measuring aid only,
CLAUDE.md: swiftc marks every public, package and @usableFromInline symbol "no dead strip"). A function of the first
binary that is not in the second is code that the app keeps and never calls: a part that could be separated from what
the app uses. Each one is found in the object files, so it is counted for its module and source file.

--build: write and build the package (about 20 minutes); without it, only read the builds that are there.
Output: work/separable/results.json (per case: its code, the code never called, by module and by file, with the
functions), and a summary on standard output.
"""
import collections
import glob
import importlib.util
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.join(ROOT, "work", "separable")
FLAG = ["-Xswiftc", "-Xfrontend", "-Xswiftc", "-internalize-at-link"]
TOOL = os.path.join(ROOT, ".build", "debug", "icu4s-data")


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, "Scripts", file))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


bench = load("bench", "bench-numbers.py")
# dead-code.py runs its main when loaded: take its cases from its text.
DEAD_SOURCE = open(os.path.join(ROOT, "Scripts", "dead-code.py"), encoding="utf-8").read()
_namespace = {}
exec(DEAD_SOURCE[DEAD_SOURCE.index("EXTRA_CASES = {"):DEAD_SOURCE.index("\n}\n", DEAD_SOURCE.index("EXTRA_CASES = {")) + 3], _namespace)
EXTRA = dict(_namespace["EXTRA_CASES"])

# H0's own cases: the converters (question 54: an app that only decodes UTF-8 carried about 340 KB of converter code),
# a converter of a table by its name, a Gregorian date with arithmetic only (the calendar engines).
EXTRA.update({
    "utf8": (["Converters"], '''import Converters
print(try! Converter.utf8.decode([0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65]))
'''),
    "converter-table": (["Converters"], '''import Converters
let converter = Converter(named: "windows-1252", names: ConverterNames.table, tables: ConverterTables.table)!
print(try! converter.decode([0x47, 0x72, 0xFC, 0xDF, 0x65]))
'''),
    "plaindate": (["Dates"], '''import Dates
let day = try! PlainDate(year: 2024, month: 1, day: 31)
print(try! day.added(.forMonths(1)))
'''),
})


def cases():
    found = {}
    for name, (products, make, format_code) in bench.CASES.items():
        body = "" if make is None else bench.BODY.format(make=make, format=format_code)
        found[name] = (products, bench.TEMPLATE.format(name=name, imports="\n".join("import " + p for p in products), body=body))
    for name, (products, text) in EXTRA.items():
        found[name] = (products, bench.TEMPLATE.format(name=name, imports=text, body=""))
    return found


def target(name):
    return "C" + "".join(part.capitalize() for part in name.replace("_", "-").split("-"))


def write(selected):
    os.makedirs(os.path.join(WORK, "Sources", "SepData", "include"), exist_ok=True)
    open(os.path.join(WORK, "Sources", "SepData", "include", "SepData.h"), "w").write("\n")
    placeholder = os.path.join(WORK, "Sources", "SepData", "placeholder.c")
    if not os.path.exists(placeholder):
        open(placeholder, "w").write("// The data tool writes the data here.\n")
    lines = []
    for name, (products, text) in selected.items():
        folder = os.path.join(WORK, "Sources", target(name))
        os.makedirs(folder, exist_ok=True)
        open(os.path.join(folder, "main.swift"), "w", encoding="utf-8").write(text)
        deps = "".join('.product(name: "%s", package: "icu4s"), ' % p for p in ["Core"] + products)
        lines.append('        .executableTarget(name: "%s", dependencies: [%s"SepData"]),' % (target(name), deps))
    open(os.path.join(WORK, "Package.swift"), "w").write('''// swift-tools-version: 6.0
// The cases of Scripts/separable-code.py, one executable each (overnight H0).
import PackageDescription
let package = Package(
    name: "separable",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "../..")],
    targets: [
%s
        .target(name: "SepData"),
    ]
)
''' % "\n".join(lines))
    open(os.path.join(WORK, "icu-data.json"), "w").write('{"locales": ["de"]}\n')
    result = subprocess.run([TOOL, "update", "--package", WORK, "--data-target", "SepData"], capture_output=True, text=True)
    if result.returncode:
        sys.exit("the data tool failed:\n" + (result.stdout + result.stderr)[-3000:])


def build(scratch, flags):
    result = subprocess.run(["swift", "build", "-c", "release", "--scratch-path", scratch] + flags, cwd=WORK,
                            capture_output=True, text=True)
    if result.returncode:
        sys.exit("build failed:\n" + (result.stdout + result.stderr)[-3000:])


def bin_path(scratch, flags):
    out = subprocess.run(["swift", "build", "-c", "release", "--scratch-path", scratch, "--show-bin-path"] + flags,
                         cwd=WORK, capture_output=True, text=True).stdout
    return out.strip().splitlines()[-1]


def functions(binary):
    """The functions of the section __text and their sizes (the distance to the next symbol)."""
    out = subprocess.run(["nm", "-n", "--defined-only", binary], capture_output=True, text=True).stdout
    rows = [line.split(None, 2) for line in out.splitlines()]
    rows = [(int(a, 16), n) for a, t, n in rows if t in "tT"]
    return {rows[i][1]: rows[i + 1][0] - rows[i][0] for i in range(len(rows) - 1)}


def owners(scratch):
    """For each symbol of the object files of the build: module/file."""
    found = {}
    for obj in glob.glob(os.path.join(scratch, "out", "Intermediates.noindex", "*.build", "Release", "*-t.build",
                                      "Objects-normal", "*", "*.o")):
        module = os.path.basename(obj.split("/Objects-normal/")[0])[:-len("-t.build")]
        out = subprocess.run(["nm", "--defined-only", obj], capture_output=True, text=True).stdout
        for line in out.splitlines():
            parts = line.split()
            if len(parts) == 3 and parts[1] in "tTsSdD":
                place = module + "/" + os.path.basename(obj)[:-2] + ".swift"
                if parts[2] in found and found[parts[2]].split("/")[0] != module:
                    # The same symbol in several modules: a specialization of the standard library (or of a generic
                    # type) that each module emits again (B4); the linker keeps one.
                    place = "(emitted by several modules)/" + parts[2][:1]
                found[parts[2]] = place if parts[2] not in found or place.startswith("(") else found[parts[2]]
    return found


def main():
    arguments = sys.argv[1:]
    do_build = "--build" in arguments
    names = [a for a in arguments if not a.startswith("--")]
    every = cases()
    selected = {n: every[n] for n in (names or every)}
    ship, flagged = os.path.join(WORK, ".build-ship"), os.path.join(WORK, ".build-flag")
    if do_build:
        subprocess.run(["swift", "build", "--product", "icu4s-data"], cwd=ROOT, capture_output=True)
        write(selected)
        build(ship, [])
        build(flagged, FLAG)
    where = owners(ship)
    ship_bin, flag_bin = bin_path(ship, []), bin_path(flagged, FLAG)
    results = {}
    for name in selected:
        shipped = functions(os.path.join(ship_bin, target(name)))
        called = functions(os.path.join(flag_bin, target(name)))
        dead = {n: s for n, s in shipped.items() if n not in called}
        by_module, by_file = collections.Counter(), collections.Counter()
        listing = collections.defaultdict(list)
        for n, s in dead.items():
            place = where.get(n, "(stdlib or runtime)")
            by_module[place.split("/")[0]] += s
            by_file[place] += s
            listing[place].append((s, n))
        results[name] = {
            "code": sum(shipped.values()), "dead": sum(dead.values()), "called": sum(called.values()),
            "modules": dict(by_module), "files": dict(by_file),
            "functions": {p: sorted(v, reverse=True)[:60] for p, v in listing.items()},
        }
        print("== %-16s code %7.1f KB, never called %6.1f KB" % (name, sum(shipped.values()) / 1024, sum(dead.values()) / 1024))
        for module, size in by_module.most_common(6):
            print("      %7.1f KB  %s" % (size / 1024, module))
    json.dump(results, open(os.path.join(WORK, "results.json"), "w"), indent=0)


main()

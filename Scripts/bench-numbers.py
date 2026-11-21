"""The benchmark of number formatting: the size of an app for each formatter, and the speed of each formatter.

    python3 -I -B Scripts/bench-numbers.py [--internalize] [case ...]

--internalize builds with `-Xfrontend -internalize-at-link`: without it, swiftc marks every public function "no dead strip"
and an app ships all public code of each module it links (PROGRESS B6). Its results go to numbers-<commit>-internalize.txt.

It makes one small app for each case under work/bench/<case> (a copy of the template below), lets the data tool write its
data (the locale "de"), builds it clean in release, and measures:

  size      the app stripped (what ships), and its machine code (the section __text), and both less the reference app,
            which formats nothing: what the formatter costs
  speed     the time to make the formatter (the best of 5 rounds of 200), and to format a number (the best of 5 rounds
            of 20,000 numbers), in the release build

It writes Verification/benchmarks/numbers-<commit>.txt (the commit of the checkout; "+" after it when the checkout has
changes), so that 2 runs can be compared line by line. Run it before and after a change of the number code.
"""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.join(ROOT, "work", "bench")
TOOL = os.path.join(ROOT, ".build", "debug", "icu4s-data")

# Each case: the products it needs, the code that makes the formatter, the code that formats `n` (a DecimalNumber) with
# `f`. The reference formats nothing: every app has its code, so the difference is the formatter's.
CASES = {
    "reference": ([], None, None),
    "decimal": (["Numbers"], 'DecimalFormatter(locale: place)', "f.format(n)"),
    "percent": (["Numbers"], 'PercentFormatter(locale: place)', "f.format(n)"),
    "currency": (["Numbers", "Currencies"], 'CurrencyFormatter(currency: "EUR", locale: place)', "f.format(n)"),
    "compact": (["Numbers", "CompactNumbers"], 'CompactDecimalFormatter(locale: place)', "f.format(n)"),
    "scientific": (["Numbers"], 'ScientificFormatter(locale: place)', "f.format(n)"),
    "units": (["Numbers", "Units"], 'UnitsFormatter(unit: "meter", locale: place)', "f.format(n)"),
    # The lower layer: the formatter of a skeleton, with the number as a decimal text (it has no DecimalNumber).
    "skeleton": (["Numbers", "NumberSkeletons"], 'NumberFormat.tables.formatter(NumberOptions(skeleton: ".00 group-auto")!, inLocaleIdentifier: place)',
                 'f.format(decimal: n.description) ?? ""'),
}
ALL = ["decimal", "percent", "currency", "compact", "scientific", "units", "skeleton"]

TEMPLATE = '''// The benchmark app of Scripts/bench-numbers.py: case {name}.
import Core
{imports}

let place = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "de"
// What every app does, the reference too: a name of a region.
print(RegionNames.regions.names(inLocaleIdentifier: place)["JP"] ?? "?")
{body}
'''

BODY = '''
/// Keeps a value alive, so that the optimizer does not remove the work that made it.
@inline(never) func blackHole<T>(_ value: T) {{ withExtendedLifetime(value) {{}} }}

let make = {{ {make} }}
let f = make()
let format: (DecimalNumber) -> String = {{ n in {format} }}
print(format(DecimalNumber("1234.5")!))
if CommandLine.arguments.dropFirst().first == "bench" {{
    let clock = ContinuousClock()
    var create = Duration.seconds(1_000), each = Duration.seconds(1_000)
    var keep = 0
    for _ in 0..<5 {{
        create = min(create, clock.measure {{ for _ in 0..<200 {{ blackHole(make()) }} }})
    }}
    let numbers = (0..<20_000).map {{ DecimalNumber($0 * 7_919 - 50_000_000).multipliedPow10(-2) }}
    for _ in 0..<5 {{
        each = min(each, clock.measure {{ for n in numbers {{ keep &+= format(n).utf8.count }} }})
    }}
    print("create \\(create / 200)")
    print("format \\(each / 20_000)")
    blackHole(keep)
}}
'''


def run(arguments, cwd=None, check=True):
    result = subprocess.run(arguments, cwd=cwd, capture_output=True, text=True)
    if check and result.returncode != 0:
        sys.exit("failed: %s\n%s" % (" ".join(arguments), (result.stdout + result.stderr)[-3000:]))
    return result.stdout + result.stderr


def make_app(name):
    products, make, format_code = CASES[name]
    body = "" if make is None else BODY.format(make=make, format=format_code)
    imports = "\n".join("import " + p for p in products)
    return write_app(os.path.join(WORK, name), products, TEMPLATE.format(name=name, imports=imports, body=body))


def write_app(folder, products, source):
    """A small app in `folder` that links the products and runs `source`, with the data of the locale "de" (also used by
    Scripts/dead-code.py)."""
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(os.path.join(folder, "Sources", "Bench"))
    os.makedirs(os.path.join(folder, "Sources", "BenchICUData"))
    dependencies = ", ".join(['.product(name: "%s", package: "icu4s")' % p for p in ["Core"] + products] + ['"BenchICUData"'])
    with open(os.path.join(folder, "Package.swift"), "w") as f:
        f.write('''// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Bench",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "%s")],
    targets: [
        .executableTarget(name: "Bench", dependencies: [%s]),
        .target(name: "BenchICUData"),
    ]
)
''' % (os.path.relpath(ROOT, folder), dependencies))
    with open(os.path.join(folder, "Sources", "Bench", "main.swift"), "w") as f:
        f.write(source)
    with open(os.path.join(folder, "icu-data.json"), "w") as f:
        f.write('{"locales": ["de"]}\n')
    run([TOOL, "update", "--package", folder, "--data-target", "BenchICUData"])
    return folder


FLAGS = []


def measure(name, folder):
    shutil.rmtree(os.path.join(folder, ".build"), ignore_errors=True)
    run(["swift", "build", "-c", "release"] + FLAGS, cwd=folder)
    binary = run(["swift", "build", "-c", "release", "--show-bin-path"] + FLAGS, cwd=folder).strip().splitlines()[-1] + "/Bench"
    stripped = os.path.join(folder, "Bench.stripped")
    run(["strip", "-o", stripped, binary])
    text = int(re.search(r"Section __text: (\d+)", run(["size", "-m", stripped])).group(1))
    result = {"stripped": os.path.getsize(stripped), "text": text}
    if CASES[name][1] is not None:
        out = run([binary, "bench", "de"])
        for key in ("create", "format"):
            value = re.search(key + r" ([\d.e-]+) seconds", out)
            result[key] = float(value.group(1)) if value else None
    return result


def main():
    args = sys.argv[1:]
    if "--internalize" in args:
        args.remove("--internalize")
        FLAGS.extend(["-Xswiftc", "-Xfrontend", "-Xswiftc", "-internalize-at-link"])
    names = args or (["reference"] + ALL)
    if "reference" not in names:
        names = ["reference"] + names
    run(["swift", "build", "--product", "icu4s-data"], cwd=ROOT)
    commit = run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT).strip()
    dirty = run(["git", "status", "--porcelain", "--", "Sources", "Package.swift"], cwd=ROOT).strip()
    label = commit + ("+" if dirty else "") + (" with -internalize-at-link" if FLAGS else "")
    results = {}
    for name in names:
        print("case", name, flush=True)
        results[name] = measure(name, make_app(name))
    reference = results["reference"]
    lines = ["# The benchmark of number formatting (Scripts/bench-numbers.py) at %s" % label,
             "# stripped: the app as it ships; text: its machine code; +: less the reference app. create, format: in microseconds.",
             "%-12s %10s %10s %10s %10s %10s %10s" % ("case", "stripped", "+stripped", "text", "+text", "create", "format")]
    for name in names:
        r = results[name]
        def us(value):
            return "%.2f" % (value * 1e6) if value is not None else "-"
        lines.append("%-12s %10d %10d %10d %10d %10s %10s" % (name, r["stripped"], r["stripped"] - reference["stripped"], r["text"],
                                                           r["text"] - reference["text"], us(r.get("create")), us(r.get("format"))))
    out = "\n".join(lines) + "\n"
    os.makedirs(os.path.join(ROOT, "Verification", "benchmarks"), exist_ok=True)
    path = os.path.join(ROOT, "Verification", "benchmarks", "numbers-%s.txt" % label.replace("+", "-changed").replace(" with -internalize-at-link", "-internalize"))
    with open(path, "w") as f:
        f.write(out)
    print(out)
    print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()

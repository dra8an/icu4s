"""Builds and runs the example of each module's overview page, as the page shows it, and checks its output.

    python3 -I -B Scripts/check-doc-examples.py [Module ...]      # no module: all; about 3 minutes the first time

Each page `Sources/<Module>/<Module>.docc/<Module>.md` has one ```swift block under "## Overview". Its outputs are
the comments after the `print(...)` lines (`print(x)   // 5`), and the comment lines at the end of the block for a
print inside a loop. The script writes the package work/doc-examples (not in git): one executable per page whose
main.swift is the block as it is, with the products that the block imports and a data target that the data tool
fills; then it builds, runs each executable and compares its lines with the outputs. Exit code 1 when a page's
example does not build or prints something else (overnight D1, decision 179).
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "work", "doc-examples")
PRODUCTS = set(re.findall(r'\.library\(name: "([A-Za-z]+)"', open(os.path.join(ROOT, "Package.swift")).read()))


def example(module):
    """The page's code and its expected output lines."""
    text = open(os.path.join(ROOT, "Sources", module, module + ".docc", module + ".md"), encoding="utf-8").read()
    overview = text.split("## Overview", 1)[1]
    found = re.search(r"```swift\n(.*?)```", overview, re.S)
    if not found:
        return None
    code = found.group(1)
    # A page may show the app's icu-data.json (a ```json block after the example): its locales and keys are merged
    # into the configuration of the example package.
    configs = [json.loads(block) for block in re.findall(r"```json\n(.*?)```", overview, re.S)]
    expected, lines = [], code.rstrip("\n").split("\n")
    for line in lines:
        if "print(" in line and "   // " in line:
            expected.append(line.rsplit("   // ", 1)[1])
    while lines and lines[-1].startswith("// "):   # the outputs of a print in a loop, after the block's code
        lines.pop()
    tail = [line[3:] for line in code.rstrip("\n").split("\n")[len(lines):]]
    return code, expected + tail, configs


def main():
    modules = sys.argv[1:] or sorted(m for m in os.listdir(os.path.join(ROOT, "Sources"))
                                     if os.path.exists(os.path.join(ROOT, "Sources", m, m + ".docc", m + ".md")))
    examples = {m: e for m in modules if (e := example(m))}
    os.makedirs(os.path.join(BASE, "Sources", "DocExamplesData", "include"), exist_ok=True)
    placeholder = os.path.join(BASE, "Sources", "DocExamplesData", "placeholder.c")
    if not os.path.exists(placeholder):
        open(placeholder, "w").write("// The data tool writes the data here.\n")
    open(os.path.join(BASE, "Sources", "DocExamplesData", "include", "DocExamplesData.h"), "w").write("\n")
    targets = []
    configuration = {"locales": set(), "keys": {}}
    for _, _, configs in examples.values():
        for config in configs:
            configuration["locales"].update(config.get("locales", []))
            for key, values in config.get("keys", {}).items():
                configuration["keys"].setdefault(key, set()).update(values)
    written = {"keys": {k: sorted(v) for k, v in configuration["keys"].items()}}
    if configuration["locales"]:
        written["locales"] = sorted(configuration["locales"])
    open(os.path.join(BASE, "icu-data.json"), "w").write(json.dumps(written, ensure_ascii=False) + "\n")
    # The products that the data's hooks call (the likely regions, the dictionaries of words, the converters with states;
    # overnight 2026-12-01; the sets of property queries, overnight T13): when one example imports one, the shared data target names its engine, so every example
    # links it.
    hooked = set()
    for code, _, _ in examples.values():
        for imported in re.findall(r"^import (\w+)$", code, re.M):
            if imported in ("LikelySubtags", "SegmentationDictionaries", "SegmentationDictionariesCJ", "StatefulConverters", "UnicodePropertySource", "TimeZoneNames", "UnicodeConverters"):
                hooked.add(imported)
            if imported == "AllConverters":
                hooked.update(["StatefulConverters", "UnicodeConverters"])
            if imported == "SegmentationDictionariesCJ":
                hooked.add("SegmentationDictionaries")
    for module, (code, _, _) in examples.items():
        name = "Ex" + module
        os.makedirs(os.path.join(BASE, "Sources", name), exist_ok=True)
        open(os.path.join(BASE, "Sources", name, "main.swift"), "w", encoding="utf-8").write(code)
        imports = [i for i in re.findall(r"^import (\w+)$", code, re.M) if i in PRODUCTS]
        # The data's hook calls the engine of RuleNumbers when the data has a system written by rules, and all the
        # examples share one data target: each one links the product then.
        if configuration["keys"].get("numbering-system") and "RuleNumbers" not in imports:
            imports.append("RuleNumbers")
        imports += sorted(hooked - set(imports))
        deps = "".join('.product(name: "%s", package: "icu4s"), ' % i for i in imports)
        targets.append('        .executableTarget(name: "%s", dependencies: [%s"DocExamplesData"]),' % (name, deps))
    open(os.path.join(BASE, "Package.swift"), "w").write('''// swift-tools-version: 6.0
// The examples of the overview pages, one executable per page (Scripts/check-doc-examples.py writes this package).
import PackageDescription
let package = Package(
    name: "doc-examples",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "../..")],
    targets: [
%s
        .target(name: "DocExamplesData"),
    ]
)
''' % "\n".join(targets))
    tool = subprocess.run(["swift", "run", "--package-path", ROOT, "icu4s-data", "update", "--package", BASE,
                           "--data-target", "DocExamplesData"], capture_output=True, text=True)
    if tool.returncode:
        print("the data tool failed:\n" + (tool.stdout + tool.stderr)[-2000:])
        return 1
    build = subprocess.run(["swift", "build"], cwd=BASE, capture_output=True, text=True)
    failures = 0
    for module, (_, expected, _) in examples.items():
        binary = os.path.join(BASE, ".build", "debug", "Ex" + module)
        if not os.path.exists(binary):
            errors = [l for l in build.stdout.split("\n") if "/Ex%s/" % module in l and "error:" in l]
            print("FAILED: %s does not build: %s" % (module, " ".join(errors[:2]) or "see swift build in work/doc-examples"))
            failures += 1
            continue
        run = subprocess.run([binary], capture_output=True, text=True)
        got = run.stdout.rstrip("\n").split("\n") if run.stdout else []
        if run.returncode or got != expected:
            print("FAILED: %s prints %r, the page says %r" % (module, got, expected))
            failures += 1
    print("%d examples, %d failed" % (len(examples), failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

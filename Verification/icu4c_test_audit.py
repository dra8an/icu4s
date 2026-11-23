"""The audit of ICU4C's tests: one line for each test function that ICU4C registers in the test files of the
components of icu4s (the files that Verification/icu4c-tests.md lists), with what covers it here.

    python3 -I -B Verification/icu4c_test_audit.py <icu4c/source> > Verification/icu4c-test-audit.tsv

A test function is what ICU4C's test runner calls: TESTCASE_AUTO(x), TESTCASE(n, x) and CASE(n, x) in intltest,
addTest(root, &x, ...) and TESTCASE(x) in cintltst. The evidence, found by the script:
  - a Swift test function of the same name (Tests/PortedTests, Tests/LibraryTests), with or without "Test";
  - a file of Tests/Golden whose lines start with the name (the cases that a script took out of the function);
  - the name in a Swift test file (a test that runs the function's cases under another name).
What the script cannot find is read by hand and written in Verification/icu4c-test-audit-manual.tsv (file, function,
status, reason); a line there overrides the script.

The statuses:
  ported         a Swift test has the name of the function
  cases          the cases of the function run from a file of Tests/Golden
  covered        a Swift test that names the function runs it
  waiting        it needs a decision of the user (the reason says which)
  not applicable it tests a part of ICU4C that icu4s does not have, by design (the reason says which)
  missing        it could be ported and is not
"""
import os
import re
import sys
import collections

ICU = sys.argv[1]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(path):
    return open(path, encoding="utf-8", errors="replace").read()


def without_dead_code(text):
    """The text without comments and without the blocks that ICU4C's build leaves out (#if 0, and
    #ifdef U_ENABLE_GENERIC_ISO_2022, which ICU4C builds without), so that a test registered there is not counted."""
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    out, skipping, depth = [], False, 0
    for line in text.split("\n"):
        stripped = line.strip()
        if not skipping and re.match(r"#\s*(if\s+0\b|ifdef\s+U_ENABLE_GENERIC_ISO_2022\b)", stripped):
            skipping, depth = True, 1
            continue
        if skipping:
            if re.match(r"#\s*if", stripped):
                depth += 1
            elif re.match(r"#\s*endif", stripped):
                depth -= 1
                if depth == 0:
                    skipping = False
            elif depth == 1 and re.match(r"#\s*(else|elif)", stripped):
                skipping = False
            continue
        out.append(line)
    return "\n".join(out)


def registered(text):
    text = without_dead_code(text)
    # Macros are not tests: "#define TESTCASE(...)", and "#define TEST(x) addTest(root, &x, ...)" in usettest.c.
    text = re.sub(r"#define[^\n]*", "", text)
    names = []
    for pattern in (r"TESTCASE_AUTO(?:_CREATE_CLASS|_CLASS)?\s*\(\s*(\w+)\s*\)", r"TESTCASE\s*\(\s*\d+\s*,\s*(\w+)\s*\)",
                    r"\bCASE\s*\(\s*\d+\s*,\s*(\w+)\s*\)", r"addTest\s*\(\s*\w+\s*,\s*&?\s*(\w+)\s*,",
                    r"\bTESTCASE\s*\(\s*([A-Za-z_]\w*)\s*\)"):
        for name in re.findall(pattern, text):
            if name not in names:
                names.append(name)
    return names


# The test files of the components: those that icu4c-tests.md names in its tables, with the status of the row.
rows = {}
for line in read(os.path.join(ROOT, "Verification/icu4c-tests.md")).split("\n"):
    if not line.startswith("| `"):
        continue
    for name in re.findall(r"`(?:intltest/|cintltst/)?([a-z0-9_]+\.(?:cpp|c))`", line.split("|")[1]):
        rows.setdefault(name, line)

# The Swift tests: function names, and the text of each file.
swift_functions = collections.defaultdict(list)
swift_texts = {}
for folder in ("Tests/PortedTests", "Tests/LibraryTests"):
    for name in sorted(os.listdir(os.path.join(ROOT, folder))):
        text = read(os.path.join(ROOT, folder, name))
        swift_texts[folder + "/" + name] = text
        for function in re.findall(r"@Test(?:\([^)]*\))?\s+func\s+(\w+)\s*\(", text):
            swift_functions[function.lower()].append(folder.split("/")[1] + "/" + name)
            # One Swift test for several regressions: Test4070798_4071005 is Test4070798 and Test4071005.
            if re.fullmatch(r"[Tt]est\d+(?:_\d+)+", function):
                for number in function[4:].split("_"):
                    swift_functions["test" + number].append(folder.split("/")[1] + "/" + name)

# The case files: the first field of a line is the function, or "file:function". A file counts for an ICU4C test
# file when its name has the test file's name in it (dash for underscore), or when this table says so.
GOLDEN_SOURCES = {"c-next-uchar-cases.tsv": "nucnvtst.c", "c-roundtrip-cases.tsv": "nucnvtst.c",
                  "c-ncnvtst-cases.tsv": "ncnvtst.c", "c-callback-cases.tsv": "nccbtst.c"}
golden_cases = collections.Counter()
golden_files = collections.defaultdict(set)
for name in sorted(os.listdir(os.path.join(ROOT, "Tests/Golden"))):
    if not name.endswith((".tsv", ".txt")):
        continue
    for line in read(os.path.join(ROOT, "Tests/Golden", name)).split("\n"):
        first = re.split(r"[\t ]", line, maxsplit=1)[0]
        source, _, function = first.rpartition(":")
        if not re.fullmatch(r"[A-Za-z_]\w*", function):
            continue
        golden_cases[(source or name, function)] += 1
        golden_files[(source or name, function)].add(name)


def golden_match(function, file):
    stem = file.rsplit(".", 1)[0].replace("_", "-")
    keys = [key for key in golden_cases if key[1] == function and
            (key[0] == file or (key[0].endswith((".tsv", ".txt")) and (stem in key[0] or GOLDEN_SOURCES.get(key[0]) == file)))]
    return sum(golden_cases[k] for k in keys), sorted(set().union(*(golden_files[k] for k in keys))) if keys else []


manual = {}
manual_path = os.path.join(ROOT, "Verification/icu4c-test-audit-manual.tsv")
if os.path.exists(manual_path):
    for line in read(manual_path).split("\n"):
        if line and not line.startswith("#"):
            f = line.split("\t")
            manual[(f[0], f[1])] = (f[2], f[3] if len(f) > 3 else "")


def swift_match(function, file):
    """The Swift test files with a test of this name that also name the ICU4C file (a generic name such as
    testBasic is in several ICU4C files)."""
    stem = file.rsplit(".", 1)[0]
    for key in (function.lower(), "test" + function.lower(), function.lower().removeprefix("test")):
        found = [path for path in swift_functions.get(key, []) if stem in swift_texts.get("Tests/" + path, "")]
        if found:
            return found
    return None


print("suite\tfile\tfunction\tstatus\tevidence")
for suite in ("intltest", "cintltst"):
    for file in sorted(os.listdir(os.path.join(ICU, "test", suite))):
        if file not in rows or not file.endswith((".cpp", ".c")):
            continue
        for function in registered(read(os.path.join(ICU, "test", suite, file))):
            if (file, function) in manual:
                status, evidence = manual[(file, function)]
            elif (found := swift_match(function, file)):
                status, evidence = "ported", ", ".join(sorted(set(found)))
            elif (golden := golden_match(function, file))[0]:
                status, evidence = "cases", "%d cases in %s" % (golden[0], ", ".join(golden[1]))
            elif (mentions := [path for path, text in swift_texts.items()
                               if file.rsplit(".", 1)[0] in text and re.search(r"\b%s\b" % re.escape(function), text)]):
                status, evidence = "covered", "named in " + ", ".join(p.split("/", 1)[1] for p in mentions)
            else:
                status, evidence = "", ""
            print("\t".join((suite, file, function, status, evidence)))

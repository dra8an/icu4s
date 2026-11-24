"""Writes Tests/Golden/icu4x-currency-tests.json: the cases of ICU4X's tests of its CurrencyFormatter
(components/experimental/src/dimension/currency/format.rs), for Tests/PortedTests/CurrencyFormatterICU4XTests.swift.

    python3 -I -B Verification/icu4x_currency_cases.py [<icu4x checkout>]

Also the tests of its compact forms (compact_format.rs; their names start with "compact_format::").

Each case: the test's name, the constructor (symbol, symbol_narrow, name, code, no_currency, compact_...), the locale, the currency,
whether the options are accounting, the input, the text that ICU4X expects, and ICU4C's text for the same settings
(`icu4c`: ICU4C's skeleton, given to the oracle Verification/oracle/icu_formatters.cpp, built by
Scripts/verify-icu4c.sh numbers). The bar is ICU4C: the tests expect `icu4c`, and pin where ICU4X differs. Found on 2026-11-24, when icu4s's
CurrencyFormatter was seen to write "€5" where ICU4C and ICU4X write "€5.00": these tests had not been ported.
"""
import collections
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICU4X = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(ROOT), "icu4x")
SOURCES = [os.path.join(ICU4X, "components/experimental/src/dimension/currency/%s.rs" % f) for f in ("format", "compact_format")]


def rust_string(text):
    """A Rust string literal's contents: \\u{a0} and the escaped quote and backslash."""
    text = re.sub(r"\\u\{([0-9a-fA-F]+)\}", lambda m: chr(int(m.group(1), 16)), text)
    return text.replace('\\"', '"').replace("\\\\", "\\")


def skeleton(case):
    """ICU4C's skeleton for the settings of ICU4X's constructor: compact_long_name is "compact-long unit-width-full-name"."""
    words, kind = ["currency/" + case["currency"]], case["kind"]
    if kind.startswith("compact_long_"):
        words.append("compact-long"); kind = kind[len("compact_long_"):]
    elif kind.startswith("compact_"):
        words.append("compact-short"); kind = kind[len("compact_"):]
    words += {"symbol": [], "symbol_narrow": ["unit-width-narrow"], "name": ["unit-width-full-name"],
              "code": ["unit-width-iso-code"], "no_currency": ["unit-width-hidden"]}[kind]
    if case["accounting"]:
        words.append("sign-accounting")
    return " ".join(words)


def add_icu4c(cases):
    """ICU4C's text of each case, from the oracle, one run for each locale."""
    oracle = os.path.join(ROOT, "work/verify/icu_formatters")
    if not os.path.exists(oracle):
        raise SystemExit("no ICU4C oracle at %s: run Scripts/verify-icu4c.sh numbers first" % oracle)
    env = dict(os.environ, DYLD_LIBRARY_PATH=os.path.join(ROOT, "experiments/02-icu4c-manifest/work/icu-full/lib"))
    by_locale = collections.defaultdict(list)
    for i, case in enumerate(cases):
        by_locale[case["locale"]].append(i)
    with tempfile.TemporaryDirectory() as tmp:
        for locale, items in by_locale.items():
            path = os.path.join(tmp, "cases.txt")
            open(path, "w", encoding="utf-8").write("".join("c%d\t%s\t%s\n" % (i, skeleton(cases[i]), cases[i]["value"]) for i in items))
            out = subprocess.run([oracle, path], input=locale + "\n", capture_output=True, text=True, env=env, check=True).stdout
            for line in out.split("\n"):
                if line:
                    fields = line.split("\t")
                    cases[int(fields[1][1:])]["icu4c"] = fields[3]
    missing = [c for c in cases if "icu4c" not in c]
    if missing:
        raise SystemExit("ICU4C gave no text for %d cases: %s" % (len(missing), missing[:2]))


def main():
    cases = []
    for source in SOURCES:
        read(source, cases)
    add_icu4c(cases)
    out = os.path.join(ROOT, "Tests/Golden/icu4x-currency-tests.json")
    json.dump(cases, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("%d cases" % len(cases))


def read(source, cases):
    text = open(source, encoding="utf-8").read()
    # The tests of compact_format.rs have the names of those of format.rs (test_en_us): they get the file's name before.
    prefix = "" if source.endswith("/format.rs") else os.path.basename(source)[:-3] + "::"
    start = len(cases)
    for match in re.finditer(r"pub fn (test_\w+)\(\) \{(.*?)\n    \}\n", text, re.S):
        name, body = prefix + match.group(1), match.group(2)
        body = re.sub(r"//[^\n]*", "", body)
        # In the order of the text: a test may define the same names again (test_explicit_negative_pattern), and each
        # assertion takes the definitions before it.
        events = []
        for m in re.finditer(r"let (\w+)(?:: \w+)? = locale!\(\"([^\"]+)\"\)", body): events.append((m.start(), "locale", m.groups()))
        for m in re.finditer(r"let (\w+) = currency!\(\"([A-Z]{3})\"\)", body): events.append((m.start(), "currency", m.groups()))
        for m in re.finditer(r"let (\w+) = \"([A-Z]{3})\"\.parse\(\)", body): events.append((m.start(), "currency", m.groups()))
        for m in re.finditer(r"let (\w+) = \"([-0-9.]+)\"\.parse\(\)", body): events.append((m.start(), "value", m.groups()))
        for m in re.finditer(r"let (\w+) = CurrencyFormatterOptions \{[^}]*Accounting", body): events.append((m.start(), "accounting", m.groups()))
        for m in re.finditer(r"let (\w+)\s*=\s*CurrencyFormatter::try_new_(\w+)\(\s*(\w+),\s*(currency!\(\"[A-Z]{3}\"\)|\w+)(?:,\s*(\w+(?:::\w+\(\))?))?,?\s*\)", body):
            events.append((m.start(), "formatter", m.groups()))
        for m in re.finditer(r"assert_writeable_eq!\(\s*(\w+)\.format_fixed_decimal\(&(\w+)\),\s*\"((?:[^\"\\]|\\.)*)\"\s*,?\s*\)", body):
            events.append((m.start(), "assert", m.groups()))
        # let formatted_currency = fmt.format_fixed_decimal(&value); assert_writeable_eq!(formatted_currency, "...")
        for m in re.finditer(r"let (\w+) = (\w+)\.format_fixed_decimal\(&(\w+)\);", body):
            events.append((m.start(), "formatted", m.groups()))
        for m in re.finditer(r"assert_writeable_eq!\(\s*(\w+),\s*\"((?:[^\"\\]|\\.)*)\"\s*,?\s*\)", body):
            events.append((m.start(), "assert formatted", m.groups()))
        for m in re.finditer(r"check\(\s*CurrencyFormatter::try_new_(\w+)\(prefs, pte(?:, options)?\),\s*\"((?:[^\"\\]|\\.)*)\",\s*\)", body):
            events.append((m.start(), "check", m.groups()))
        locales, currencies, values, accounting, formatters, formatted = {}, {}, {}, set(), {}, {}
        for _, kind, groups in sorted(events):
            if kind == "locale": locales[groups[0]] = groups[1]
            elif kind == "currency": currencies[groups[0]] = groups[1]
            elif kind == "value": values[groups[0]] = groups[1]
            elif kind == "accounting": accounting.add(groups[0])
            elif kind == "formatter":
                var, how, prefs, code, options = groups
                currency = re.search(r"[A-Z]{3}", code).group(0) if code.startswith("currency!") else currencies.get(code)
                formatters[var] = (how, locales.get(prefs), currency, options in accounting)
            elif kind == "check":
                # test_pt_pt_escudo_compact: check(CurrencyFormatter::try_new_X(prefs, pte, options), "..."), whose
                # helper formats "1299".
                how, expected = groups
                cases.append({"test": name, "kind": how, "locale": locales["prefs"], "currency": currencies["pte"],
                              "accounting": False, "value": "1299", "expected": rust_string(expected)})
            elif kind == "formatted":
                formatted[groups[0]] = groups[1:]
            else:
                if kind == "assert formatted":
                    if groups[0] not in formatted:
                        raise SystemExit("%s: cannot resolve %s" % (name, groups[0]))
                    groups = formatted[groups[0]] + (groups[1],)
                var, value, expected = groups
                if var not in formatters or value not in values:
                    raise SystemExit("%s: cannot resolve %s(%s)" % (name, var, value))
                how, locale, currency, acc = formatters[var]
                cases.append({"test": name, "kind": how, "locale": locale, "currency": currency, "accounting": acc,
                              "value": values[value], "expected": rust_string(expected)})
    # The helper check(...) has one assertion and is called once for each case.
    found = text.count("assert_writeable_eq!(") + (len(re.findall(r"\bcheck\(\s*CurrencyFormatter", text)) - 1 if "fn check(" in text else 0)
    if found != len(cases) - start:
        raise SystemExit("%s: read %d of %d cases" % (source, len(cases) - start, found))


main()

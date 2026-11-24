"""Writes Tests/Golden/icu4x-currency-tests.json: the cases of ICU4X's tests of its CurrencyFormatter
(components/experimental/src/dimension/currency/format.rs), for Tests/PortedTests/CurrencyFormatterICU4XTests.swift.

    python3 -I -B Verification/icu4x_currency_cases.py [<icu4x checkout>]

Each case: the test's name, the constructor (symbol, symbol_narrow, name, code, no_currency), the locale, the currency,
whether the options are accounting, the input and the text that ICU4X expects. Found on 2026-11-24, when icu4s's
CurrencyFormatter was seen to write "€5" where ICU4C and ICU4X write "€5.00": these tests had not been ported.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICU4X = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(ROOT), "icu4x")
SOURCE = os.path.join(ICU4X, "components/experimental/src/dimension/currency/format.rs")


def rust_string(text):
    """A Rust string literal's contents: \\u{a0} and the escaped quote and backslash."""
    text = re.sub(r"\\u\{([0-9a-fA-F]+)\}", lambda m: chr(int(m.group(1), 16)), text)
    return text.replace('\\"', '"').replace("\\\\", "\\")


def main():
    text = open(SOURCE, encoding="utf-8").read()
    cases = []
    for match in re.finditer(r"pub fn (test_\w+)\(\) \{(.*?)\n    \}\n", text, re.S):
        name, body = match.group(1), match.group(2)
        body = re.sub(r"//[^\n]*", "", body)
        # In the order of the text: a test may define the same names again (test_explicit_negative_pattern), and each
        # assertion takes the definitions before it.
        events = []
        for m in re.finditer(r"let (\w+)(?:: \w+)? = locale!\(\"([^\"]+)\"\)", body): events.append((m.start(), "locale", m.groups()))
        for m in re.finditer(r"let (\w+) = currency!\(\"([A-Z]{3})\"\)", body): events.append((m.start(), "currency", m.groups()))
        for m in re.finditer(r"let (\w+) = \"([A-Z]{3})\"\.parse\(\)", body): events.append((m.start(), "currency", m.groups()))
        for m in re.finditer(r"let (\w+) = \"([-0-9.]+)\"\.parse\(\)", body): events.append((m.start(), "value", m.groups()))
        for m in re.finditer(r"let (\w+) = CurrencyFormatterOptions \{[^}]*Accounting", body): events.append((m.start(), "accounting", m.groups()))
        for m in re.finditer(r"let (\w+)\s*=\s*CurrencyFormatter::try_new_(\w+)\(\s*(\w+),\s*(currency!\(\"[A-Z]{3}\"\)|\w+)(?:,\s*(\w+(?:::\w+\(\))?))?\s*\)", body):
            events.append((m.start(), "formatter", m.groups()))
        for m in re.finditer(r"assert_writeable_eq!\(\s*(\w+)\.format_fixed_decimal\(&(\w+)\),\s*\"((?:[^\"\\]|\\.)*)\"\s*,?\s*\)", body):
            events.append((m.start(), "assert", m.groups()))
        locales, currencies, values, accounting, formatters = {}, {}, {}, set(), {}
        for _, kind, groups in sorted(events):
            if kind == "locale": locales[groups[0]] = groups[1]
            elif kind == "currency": currencies[groups[0]] = groups[1]
            elif kind == "value": values[groups[0]] = groups[1]
            elif kind == "accounting": accounting.add(groups[0])
            elif kind == "formatter":
                var, how, prefs, code, options = groups
                currency = re.search(r"[A-Z]{3}", code).group(0) if code.startswith("currency!") else currencies.get(code)
                formatters[var] = (how, locales.get(prefs), currency, options in accounting)
            else:
                var, value, expected = groups
                if var not in formatters or value not in values:
                    raise SystemExit("%s: cannot resolve %s(%s)" % (name, var, value))
                how, locale, currency, acc = formatters[var]
                cases.append({"test": name, "kind": how, "locale": locale, "currency": currency, "accounting": acc,
                              "value": values[value], "expected": rust_string(expected)})
    found = len(re.findall(r"assert_writeable_eq!\(\s*\w+\.format_fixed_decimal", text))
    if found != len(cases):
        raise SystemExit("read %d of %d cases" % (len(cases), found))
    out = os.path.join(ROOT, "Tests/Golden/icu4x-currency-tests.json")
    json.dump(cases, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("%d cases from %s" % (len(cases), SOURCE))


main()

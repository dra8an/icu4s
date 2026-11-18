"""The cases of ICU4C's number range test (icu4c/source/test/intltest/numbertest_range.cpp) that call the helper
assertFormatRange, as lines.

    python3 numbertest_range_cases.py <numbertest_range.cpp>

The helper formats 10 pairs of numbers with a range formatter of the fluent API of ICU4C. The script turns the settings
of the formatter into a number skeleton: the units, the unit width, the notation and the precision that the test uses.
A call with 2 different number formatters (numberFormatterFirst, numberFormatterSecond) is left out: the library has
one formatter for both numbers. Each line of the output: the test, the message, the locale, the skeleton, the collapse,
the identity fallback, the 2 numbers, the expected text.
"""
import re
import sys

PAIRS = [("1", "5"), ("4.9999999", "5.0000001"), ("5", "5"), ("0", "3"), ("0", "0"), ("3", "3000"), ("3000", "5000"),
         ("4999", "5001"), ("5000", "5000"), ("5e3", "5e6")]
UNITS = {"METER": "measure-unit/length-meter", "KILOMETER": "measure-unit/length-kilometer", "KELVIN": "measure-unit/temperature-kelvin",
         "FAHRENHEIT": "measure-unit/temperature-fahrenheit", "USD": "currency/USD", "PTE": "currency/PTE", "GBP": "currency/GBP",
         "CHF": "currency/CHF", "eur": "currency/EUR"}
SETTINGS = [(r"\.unit\((\w+)\)", lambda m: UNITS[m.group(1)]),
            (r"\.unitWidth\(UNUM_UNIT_WIDTH_FULL_NAME\)", lambda m: "unit-width-full-name"),
            (r"\.unitWidth\(UNUM_UNIT_WIDTH_ISO_CODE\)", lambda m: "unit-width-iso-code"),
            (r"\.roundingMode\(UNUM_ROUND_CEILING\)", lambda m: "rounding-mode-ceiling"),
            (r"\.roundingMode\(UNUM_ROUND_FLOOR\)", lambda m: "rounding-mode-floor"),
            (r"\.notation\(Notation::compactShort\(\)\)", lambda m: "compact-short"),
            (r"\.notation\(Notation::compactLong\(\)\)", lambda m: "compact-long"),
            (r"\.notation\(Notation::scientific\(\)\)", lambda m: "scientific"),
            (r"\.precision\(Precision::integer\(\)\)", lambda m: "precision-integer"),
            (r"\.precision\(Precision::fixedSignificantDigits\((\d+)\)\)", lambda m: "@" * int(m.group(1)))]
COLLAPSES = {"AUTO": "auto", "NONE": "none", "UNIT": "unit", "ALL": "all"}
FALLBACKS = {"SINGLE_VALUE": "single", "APPROXIMATELY_OR_SINGLE_VALUE": "approxOrSingle", "APPROXIMATELY": "approx", "RANGE": "range"}


def calls(body):
    """The text of each call assertFormatRange(...), with its parentheses balanced (strings skipped)."""
    for start in [m.end() for m in re.finditer(r"\bassertFormatRange\(", body)]:
        depth, index, quoted = 1, start, False
        while depth:
            char = body[index]
            if quoted:
                if char == "\\":
                    index += 1
                elif char == '"':
                    quoted = False
            elif char == '"':
                quoted = True
            elif char == "(":
                depth += 1
            elif char == ")":
                depth -= 1
            index += 1
        yield body[start:index - 1]


def strings(text):
    found = re.findall(r'u"((?:[^"\\]|\\.)*)"', text)
    return [re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), item) for item in found]


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    functions = re.split(r"^void\s+NumberRangeFormatterTest::(\w+)\(", source, flags=re.M)
    for name, body in zip(functions[1::2], functions[2::2]):
        for call in calls(body):
            locale = re.search(r'Locale\("([^"]*)"\)', call).group(1)
            settings = call[:call.index("Locale(")]
            if "numberFormatterFirst" in settings or "numberFormatterSecond" in settings:
                continue
            texts = strings(call)
            message, expected = texts[0], texts[-10:]
            skeleton = []
            # A formatter from a skeleton: the skeleton as it is.
            given = re.search(r'NumberFormatter::forSkeleton\(u"([^"]*)"', settings)
            if given:
                skeleton.append(given.group(1))
                settings = settings.replace(given.group(0), "NumberFormatter::with(")
            for pattern, value in SETTINGS:
                for match in re.finditer(pattern, settings):
                    skeleton.append(value(match))
            leftover = re.sub("|".join(pattern for pattern, _ in SETTINGS), "", settings)
            leftover = re.sub(r"\.collapse\(UNUM_RANGE_COLLAPSE_\w+\)|\.identityFallback\(UNUM_IDENTITY_FALLBACK_\w+\)", "", leftover)
            if re.search(r"\.\w+\(", re.sub(r"\.numberFormatterBoth\(\s*NumberFormatter::with\(\)?", "", leftover)):
                sys.exit("%s: a setting that the script does not know: %s" % (name, leftover))
            collapse = re.search(r"UNUM_RANGE_COLLAPSE_(\w+)", settings)
            fallback = re.search(r"UNUM_IDENTITY_FALLBACK_(\w+)", settings)
            for (first, second), text in zip(PAIRS, expected):
                print("\t".join([name, message, locale, " ".join(skeleton), COLLAPSES[collapse.group(1)] if collapse else "auto",
                                 FALLBACKS[fallback.group(1)] if fallback else "approx", first, second, text]))


main()

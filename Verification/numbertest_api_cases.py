"""The cases of ICU4C's number formatter test (icu4c/source/test/intltest/numbertest_api.cpp), as lines.

    python3 numbertest_api_cases.py <numbertest_api.cpp>

The test calls 3 helpers with a number skeleton, a locale and the expected texts:
assertFormatDescending (9 numbers from 87650 down to 0), assertFormatDescendingBig (9 numbers from
87650000 down to 0) and assertFormatSingle (one number). Each line of the output is one number of one
call: the test, the message of the call, the skeleton, the short skeleton, the locale, the number, the
expected text. A call with no skeleton (settings that a skeleton cannot say), or with a locale or a
number that is not a plain value in the C++ text, is counted on standard error and not written.
"""
import re
import sys

DESCENDING = ["87650", "8765", "876.5", "87.65", "8.765", "0.8765", "0.08765", "0.008765", "0"]
BIG = ["87650000", "8765000", "876500", "87650", "8765", "876.5", "87.65", "8.765", "0"]
LOCALES = {"Locale::getEnglish()": "en", "Locale::getUS()": "en-US", "Locale::getGerman()": "de", "Locale::getFrench()": "fr",
           "Locale::getGermany()": "de-DE", "Locale::getFrance()": "fr-FR", "Locale::getJapan()": "ja-JP", "Locale::getJapanese()": "ja",
           "Locale::getChina()": "zh-CN", "Locale::getChinese()": "zh", "Locale::getUK()": "en-GB", "Locale::getCanada()": "en-CA",
           "Locale::getCanadaFrench()": "fr-CA", "Locale::getItalian()": "it", "Locale::getItaly()": "it-IT", "Locale::getKorean()": "ko",
           "Locale::getKorea()": "ko-KR", "Locale::getRoot()": "und", "Locale::getTaiwan()": "zh-TW", "Locale::getSimplifiedChinese()": "zh-Hans",
           "Locale::getTraditionalChinese()": "zh-Hant", "ULOC_ENGLISH": "en", "ULOC_US": "en-US", "Locale::getPRC()": "zh-CN",
           "Locale::getSpanish()": "es"}


def arguments(text, start):
    """The arguments of a call, from the index after its "(": the texts between the commas at the top level."""
    parts, depth, at, begin = [], 0, start, start
    while True:
        c = text[at]
        if text.startswith("//", at):
            at = text.index("\n", at)
            continue
        if c == '"':
            at += 1
            while text[at] != '"':
                at += 2 if text[at] == "\\" else 1
        elif c == "'":
            at += 1
            while text[at] != "'":
                at += 2 if text[at] == "\\" else 1
        elif c in "({[":
            depth += 1
        elif c in ")}]":
            if depth == 0:
                parts.append(text[begin:at].strip())
                return parts
            depth -= 1
        elif c == "," and depth == 0:
            parts.append(text[begin:at].strip())
            begin = at + 1
        at += 1


def literal(text):
    """The value of one or more string literals side by side (u"..." u"..."), or None for another expression."""
    text = re.sub(r"//[^\n]*", "", text).strip()
    if text.startswith("UnicodeString(") and text.endswith(")"):
        text = text[len("UnicodeString("):-1].strip()
    pieces = re.findall(r'(?:u8|u|U)?"((?:[^"\\]|\\.)*)"', text)
    if not pieces or re.sub(r'(?:u8|u|U)?"(?:[^"\\]|\\.)*"', "", text).strip():
        return None
    def unescape(match):
        c = match.group(1)
        if c[0] == "u":
            return chr(int(c[1:], 16))
        if c[0] == "U":
            return chr(int(c[1:], 16))
        if c[0] == "x":
            return chr(int(c[1:], 16))
        return {"n": "\n", "t": "\t", "0": "\0"}.get(c, c)
    value = "".join(re.sub(r"\\(u[0-9A-Fa-f]{4}|U[0-9A-Fa-f]{8}|x[0-9A-Fa-f]{1,4}|.)", unescape, piece) for piece in pieces)
    # A pair of surrogates in 2 escapes is one character.
    return value.encode("utf-16", "surrogatepass").decode("utf-16")


def locale_of(text):
    if text in LOCALES:
        return LOCALES[text]
    match = re.fullmatch(r'Locale\("([A-Za-z]+)"(?:,\s*"([A-Za-z0-9]*)")?\)', text) or re.fullmatch(r'(?:Locale::createFromName|Locale::forLanguageTag|Locale)\("([A-Za-z0-9_-]+)"(?:,\s*status)?\)', text)
    if match:
        name = "-".join(part for part in match.groups() if part).replace("_", "-")
        return name if "@" not in name and "-u-" not in name else None
    match = re.fullmatch(r'"([A-Za-z0-9_-]+)"', text)
    return match.group(1).replace("_", "-") if match else None


def number_of(text):
    text = text.replace("(double)", "").replace("static_cast<double>", "").strip("() ")
    if re.fullmatch(r"-?[0-9]+(\.[0-9]*)?([eE][-+]?[0-9]+)?", text):
        return text.rstrip(".") if not text.endswith(".") else text[:-1]
    return {"uprv_getNaN()": "NaN", "uprv_getInfinity()": "Infinity", "-uprv_getInfinity()": "-Infinity", "-0.0": "-0.0"}.get(text)


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    functions = [(m.start(), m.group(1)) for m in re.finditer(r"^void NumberFormatterApiTest::(\w+)\(", source, re.M)]
    skipped = {"no skeleton": 0, "locale": 0, "number": 0, "text": 0}
    written = 0
    for call in re.finditer(r"\bassertFormat(Descending|DescendingBig|Single)\(", source):
        test = [name for start, name in functions if start < call.start()][-1]
        if test.startswith("assertFormat"):
            continue
        try:
            args = arguments(source, call.end())
        except (IndexError, ValueError):
            sys.stderr.write("a call that the script cannot read, at line %d\n" % (source.count("\n", 0, call.start()) + 1))
            continue
        if len(args) < (7 if call.group(1) == "Single" else 14):
            skipped["no skeleton"] += 1
            continue
        message, skeleton, concise, locale = literal(args[0]), literal(args[1]), literal(args[2]), locale_of(args[4])
        if skeleton is None or concise is None:
            skipped["no skeleton"] += 1
            continue
        if locale is None:
            skipped["locale"] += 1
            continue
        if call.group(1) == "Single":
            pairs = [(number_of(args[5]), literal(args[6]))]
        else:
            pairs = list(zip(DESCENDING if call.group(1) == "Descending" else BIG, [literal(arg) for arg in args[5:14]]))
        for number, expected in pairs:
            if number is None:
                skipped["number"] += 1
            elif expected is None:
                skipped["text"] += 1
            else:
                print("\t".join([test, message or "", skeleton, concise.lstrip("~"), locale, number, expected]))
                written += 1
    sys.stderr.write("written: %d numbers. Not written: %s\n" % (written, skipped))


main()

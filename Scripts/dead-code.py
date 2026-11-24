"""The code that an app ships but never calls, by module and by source file.

    python3 -I -B Scripts/dead-code.py [case ...]

Each case is a small app (made as Scripts/bench-numbers.py makes its apps, under work/deadcode/<case>). It is built twice
in release: as it ships, and with `-Xfrontend -internalize-at-link`, which lets the linker drop the public code that
nothing calls (swiftc marks all public code "no dead strip"; that flag cannot ship, decision 121). A function that is in
the first build and not in the second is dead code: the app carries it and never calls it. The size of a function is
the distance to the next symbol in the section __text. Each function is found in the object files of the build, so it
is counted for its module and its source file.

The cases: the reference (a region name only) and the number cases of bench-numbers.py, and these: date (a date with a
field set), zoned (a time with a zone name), list (a list of 3 items), nfc (a text in NFC), graphemes, words (the boundaries of a text), lines, lowercase, titlecase, collation (a comparison of 2 strings), bidi (a line in visual order), property (White_Space and the general category), unicodeset (a set from a pattern), idna (a name to ASCII), spoof (2 identifiers confusable), alphaindex (the bucket of a name), charset (detection), message (a plural message).
"""
import collections
import glob
import importlib.util
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("bench", os.path.join(ROOT, "Scripts", "bench-numbers.py"))
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
WORK = os.path.join(ROOT, "work", "deadcode")
FLAG = ["-Xswiftc", "-Xfrontend", "-Xswiftc", "-internalize-at-link"]

EXTRA_CASES = {
    "date": (["Dates", "DateTimeFormats"], '''import Dates
import DateTimeFormats
let day = try! PlainDate(year: .extended(2025), month: .new(1), day: 5, calendar: Gregorian())
print(DateTimeFormatter(.yearMonthDay(.long), locale: place).format(day))
'''),
    "list": (["Lists"], '''import Lists
print(ListPatternFormatter(locale: place).format(["a", "b", "c"]))
'''),
    "nfc": (["Normalization"], '''import Normalization
print(ComposingNormalizer.nfc().normalize("Cafe\\u{301}"))
'''),
    "graphemes": (["Segmentation"], '''import Segmentation
print(GraphemeClusterSegmenter().segment("a\\u{301}🇩🇪").count)
'''),
    "words": (["Segmentation"], '''import Segmentation
print(WordSegmenter(locale: place).segment("Hello, world.").count)
'''),
    "lines": (["Segmentation"], '''import Segmentation
print(LineSegmenter(locale: place).segment("Hello, world. A long line.").count)
'''),
    "lowercase": (["CaseMapping"], '''import CaseMapping
print(CaseMapper().lowercase("İSTANBUL", locale: place))
'''),
    "titlecase": (["CaseMapping"], '''import CaseMapping
print(TitlecaseMapper().titlecaseSegment("hello", locale: place))
'''),
    "collation": (["Collation"], '''import Collation
print(Collator(locale: place).compare("Äpfel", "Apfel"))
'''),
    "bidi": (["Bidi"], '''import Bidi
let text = BidiResolver().resolve("abc \\u{05D0}\\u{05D1} (1)", direction: .auto)
print(text.reordered(text.text.startIndex..<text.text.endIndex))
'''),
    "property": (["UnicodeProperties"], '''import UnicodeProperties
print(BinaryProperty.whiteSpace.contains(" "), EnumeratedProperty.generalCategory.value("A") == .uppercaseLetter)
'''),
    "unicodeset": (["UnicodeSets"], '''import UnicodeSets
print(try! UnicodeSet(pattern: "[[:L:]&[:Greek:]]").count)
'''),
    "idna": (["IDNA"], '''import IDNA
print(DomainNameConverter().toASCII("Bücher.example").text)
'''),
    "spoof": (["Spoof"], '''import Spoof
print(SpoofChecker().areConfusable("paypal", "p\\u{0430}ypal").rawValue)
'''),
    "alphaindex": (["AlphabeticIndexes"], '''import AlphabeticIndexes
print(AlphabeticIndex(locale: place).label(of: "Adam"))
'''),
    "charset": (["CharsetDetection"], '''import CharsetDetection
print(CharsetDetector().detect(Array("Grüße aus Köln".utf8))?.name ?? "")
'''),
    "message": (["MessageFormats"], '''import MessageFormats
print(try! MessageFormat("{n, plural, one {# file} other {# files}}", locale: "de").format(named: ["n": .double(3)]))
'''),
    "stringprep": (["StringPrep"], '''import StringPrep
print(try! StringPrepProfile.saslprep.prepare("user\\u{00A0}\\u{00AD}name"))
'''),
    "translit": (["Transliteration"], '''import Transliteration
print(try! Transliterator("Greek-Latin").transliterate("Ελληνικά Αθήνα"))
'''),
    "zoned": (["Dates", "DateTimeFormats"], '''import Dates
import DateTimeFormats
let now = ZonedDateTime(secondsSince1970: 1_704_445_623, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: place).format(now))
'''),
}


def source(name):
    if name in EXTRA_CASES:
        return EXTRA_CASES[name][0], bench.TEMPLATE.format(name=name, imports=EXTRA_CASES[name][1], body="")
    products, make, format_code = bench.CASES[name]
    body = "" if make is None else bench.BODY.format(make=make, format=format_code)
    return products, bench.TEMPLATE.format(name=name, imports="\n".join("import " + p for p in products), body=body)


def functions(binary):
    """The functions of the section __text and their sizes."""
    out = subprocess.run(["nm", "-n", "--defined-only", binary], capture_output=True, text=True).stdout
    rows = [line.split(None, 2) for line in out.splitlines()]
    rows = [(int(a, 16), n) for a, t, n in rows if t in "tT"]
    return {rows[i][1]: rows[i + 1][0] - rows[i][0] for i in range(len(rows) - 1)}


def build(folder, scratch, flags):
    bench.run(["swift", "build", "-c", "release", "--scratch-path", scratch] + flags, cwd=folder)
    return bench.run(["swift", "build", "-c", "release", "--scratch-path", scratch, "--show-bin-path"] + flags, cwd=folder).strip().splitlines()[-1]


def owners(scratch):
    """For each symbol of the package's object files: module/file."""
    found = {}
    for obj in glob.glob(os.path.join(scratch, "out", "Intermediates.noindex", "*.build", "Release", "*-t.build", "Objects-normal", "*", "*.o")):
        module = os.path.basename(obj.split("/Objects-normal/")[0])[:-len("-t.build")]
        out = subprocess.run(["nm", "--defined-only", obj], capture_output=True, text=True).stdout
        for line in out.splitlines():
            parts = line.split()
            if len(parts) == 3:
                found.setdefault(parts[2], module + "/" + os.path.basename(obj)[:-2] + ".swift")
    return found


def main():
    names = sys.argv[1:] or ["reference", "decimal", "currency", "date", "zoned"]
    subprocess.run(["swift", "build", "--product", "icu4s-data"], cwd=ROOT, capture_output=True)
    for name in names:
        products, text = source(name)
        folder = bench.write_app(os.path.join(WORK, name), products, text)
        shipped = functions(build(folder, os.path.join(folder, ".build-ship"), []) + "/Bench")
        scratch = os.path.join(folder, ".build-ship")
        called = functions(build(folder, os.path.join(folder, ".build-flag"), FLAG) + "/Bench")
        dead = {n: s for n, s in shipped.items() if n not in called}
        where = owners(scratch)
        by_module, by_file = collections.Counter(), collections.Counter()
        for n, s in dead.items():
            place = where.get(n, "(the standard library or the runtime)")
            by_module[place.split("/")[0]] += s
            by_file[place] += s
        print("== %s: code %.1f KB, of it never called %.1f KB (%d functions)" % (name, sum(shipped.values()) / 1024, sum(dead.values()) / 1024, len(dead)))
        for module, size in by_module.most_common(8):
            print("   %7.1f KB  %s" % (size / 1024, module))
        print("   largest files:")
        for place, size in by_file.most_common(12):
            print("   %7.1f KB  %s" % (size / 1024, place))
        sys.stdout.flush()


main()

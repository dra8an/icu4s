"""Writes the samples of ICU4C output that the tests use (Tests/Golden), for one component, from the files of a
run of Scripts/verify-icu4c.sh.

    python3 write_goldens.py <component> <work folder>

The components are those of Scripts/verify-icu4c.sh: dates, zones, numbers, units, names, converters.
"""
import glob
import sys

# The locales of the samples.
SAMPLE = set("und en en-GB de de-AT fr fr-CA fr-ML es es-MX es-419 es-PY ja zh zh-Hant zh-Hant-HK ar ar-EG he hi th ru ko pt pt-PT sv fa am cs id ckb-IR haw".split())
FEW = set("und en de fr ja zh ar he fa th am hi ru".split())


def lines_of(path, locales=None, keep=lambda line: True):
    return [line for line in open(path, encoding="utf-8") if (locales is None or line.split("\t", 1)[0] in locales) and keep(line)]


def write(target, lines):
    open(target, "w", encoding="utf-8").write("".join(lines))
    print("%s: %d lines" % (target, len(lines)))


def dates(work):
    write("Tests/Golden/date-names-icu4c.txt", lines_of(work + "/dates-icu.txt", SAMPLE))
    write("Tests/Golden/format-icu4c.txt", lines_of(work + "/format-icu.txt", SAMPLE))
    # The other calendars: one file, the date styles of a part of the sample locales.
    lines = []
    # The calendars only: format-zones-icu.txt is the full and long time styles of the zones component.
    for path in sorted(p for p in glob.glob(work + "/format-*-icu.txt") if not p.endswith("/format-zones-icu.txt")):
        lines += lines_of(path, FEW)
    write("Tests/Golden/format-calendars-icu4c.txt", lines)
    # The Islamic calendar by the moon: each 20th of the days.
    write("Tests/Golden/islamic-days-icu4c.txt", open(work + "/days-islamic-icu.txt", encoding="utf-8").readlines()[::20])
    # The Chinese calendar and the Korean one: each 30th of the days, and 150 days in leap months.
    for name in ("chinese", "dangi"):
        lines = open(work + "/days-%s-icu.txt" % name, encoding="utf-8").readlines()
        write("Tests/Golden/%s-days-icu4c.txt" % name, lines[::30] + [line for line in lines if "bis" in line][::19][:150])
    # The week fields: a part of the sample locales, 2 calendars.
    write("Tests/Golden/weeks-icu4c.txt", lines_of(work + "/weeks-gregorian-icu.txt", FEW) + lines_of(work + "/weeks-iso8601-icu.txt", FEW))
    write("Tests/Golden/skeletons-icu4c.txt", lines_of(work + "/skeletons-gregorian-icu.txt", SAMPLE))


def zones(work):
    write("Tests/Golden/zones-icu4c.txt", lines_of(work + "/zones-icu.txt", FEW))


def numbers(work):
    # Currencies: 40 currencies in the sample locales.
    some = set(open("Verification/currency-codes.txt").read().split()[::8]) | {"USD", "EUR", "JPY", "CHF", "PTE"}
    write("Tests/Golden/currencies-icu4c.txt", lines_of(work + "/currencies-icu.txt", SAMPLE, lambda line: line.split("\t")[1] in some))
    write("Tests/Golden/plurals-icu4c.txt", lines_of(work + "/plurals-icu.txt", SAMPLE))
    write("Tests/Golden/numbers-icu4c.txt", lines_of(work + "/numbers-icu.txt", set("en de ar".split())))
    write("Tests/Golden/patterns-icu4c.txt", lines_of(work + "/patterns-icu.txt", set("en fr hi ar es de-CH".split())))


def units(work):
    # Units: 5 locales, each 4th unit.
    some_units = set(open("Verification/units.txt").read().split()[::4])
    write("Tests/Golden/units-icu4c.txt", lines_of(work + "/units-icu.txt", set("en de ru ar ja".split()),
                                                   lambda line: line.split("\t")[1].split("|")[0] in some_units))
    write("Tests/Golden/compound-units-icu4c.txt", lines_of(work + "/cunits-icu.txt", set("en de ru ar fr pl".split())))
    # Mixed units and usage: 10 locales with different regions.
    write("Tests/Golden/unit-skeletons-icu4c.txt", lines_of(work + "/uskel-icu.txt", set("en en-GB en-CA de fr ja ar hi es-MX und".split())))


def names(work):
    write("Tests/Golden/regions-icu4c.tsv", lines_of(work + "/regions-icu.tsv", SAMPLE))
    # Display names: 5 locales, each 6th item and the identifiers with special parts.
    items = open("Verification/locale-name-items.txt", encoding="utf-8").read().split("\n")
    all_locales = set(open(work + "/locales.txt").read().split())
    some_items = {item for index, item in enumerate(items)
                  if item and (index % 6 == 0 or (item[0] in "lu" and item.split(" ")[-1] not in all_locales))}
    write("Tests/Golden/locale-names-icu4c.txt", lines_of(work + "/lnames-icu.txt", set("en ja ar pt-PT cs".split()),
                                                          lambda line: line.split("\t")[2] in some_items))


def converters(work):
    # Each 97th conversion.
    write("Tests/Golden/conversions-icu4c.txt", open(work + "/convert-icu.txt", encoding="utf-8").readlines()[::97])
    # The converters with a mapping table: each 2003rd conversion.
    write("Tests/Golden/conversions-tables-icu4c.txt", open(work + "/convert-tables-icu.txt", encoding="utf-8").readlines()[::2003])
    # The converters with states: each 401st conversion.
    write("Tests/Golden/conversions-states-icu4c.txt", open(work + "/convert-states-icu.txt", encoding="utf-8").readlines()[::401])


COMPONENTS = {"dates": dates, "zones": zones, "numbers": numbers, "units": units, "names": names, "converters": converters}

COMPONENTS[sys.argv[1]](sys.argv[2])

#!/usr/bin/env python3
"""Measures what the shared list of locales saves: the same data in the layout of experiment 07
(each table has its own locale records) and in the layout of this experiment.

Usage: measure.py <full pack> <tools/tables.py of experiment 07>
"""
import importlib.util
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402

spec = importlib.util.spec_from_file_location("tables_of_07", sys.argv[2])
old = importlib.util.module_from_spec(spec)
spec.loader.exec_module(old)

full = tables.read_pack(sys.argv[1])
FIVE = ["de", "en", "ja", "sv", "es-MX"]
KINDS = ["names/regions", "dates/names"]


def before(locales, calendars):
    """The bytes of each table in format 2, for the same data and the same cut."""
    sizes = {}
    for kind in KINDS:
        table = old.Table(kind)
        table.parents = dict(full.locales.parents)
        table.entries = {locale: dict(full.tables[kind].entries.get(locale, {})) for locale in full.locales.parents}
        table.calendars = set(full.tables[kind].calendars)
        table.fallbacks = dict(full.tables[kind].fallbacks)
        if kind == "dates/names" and calendars is not None:
            table = table.cut_calendars(calendars)
        if locales is not None:
            table = table.cut_locales(locales)[0]
        sizes[kind] = len(table.to_bytes())
    return sizes


def after(locales, calendars):
    cut, helpers = full.cut({"names/regions": {"locales": locales}, "dates/names": {"locales": locales, "calendars": calendars}})
    sizes = {kind: len(cut.tables[kind].to_bytes(cut.locales)) for kind in KINDS}
    return len(cut.locales.to_bytes()), sizes, len(cut.locales.parents), helpers


def show(title, locales, calendars):
    was = before(locales, calendars)
    list_size, now, count, helpers = after(locales, calendars)
    total_before, total_after = sum(was.values()), list_size + sum(now.values())
    print("-- %s" % title)
    print("   experiment 07 (a list in each table): regions %9s + dates %9s                  = %9s bytes" % (
        format(was[KINDS[0]], ","), format(was[KINDS[1]], ","), format(total_before, ",")))
    print("   this experiment (one list):           regions %9s + dates %9s + list %6s    = %9s bytes  (%+d)" % (
        format(now[KINDS[0]], ","), format(now[KINDS[1]], ","), format(list_size, ","), format(total_after, ","), total_after - total_before))
    print("   the list: %d locales, %d of them helper records" % (count, helpers))
    return list_size


print("the full data: %d locales, %d with region names, %d with date names" % (
    len(full.locales.parents), len(full.tables[KINDS[0]].entries), len(full.tables[KINDS[1]].entries)))
show("the full data", None, None)
five = show("5 locales (%s), Gregorian" % " ".join(FIVE), FIVE, ["gregorian"])
show("only de, Gregorian", ["de"], ["gregorian"])
show("root only, Gregorian", [], ["gregorian"])

print("-- what one more kind costs for the locales, in the cut to 5 locales")
cut, _ = full.cut({kind: {"locales": FIVE, "calendars": ["gregorian"] if kind == "dates/names" else None} for kind in KINDS})
was = before(FIVE, ["gregorian"])
for kind in KINDS:
    table = cut.tables[kind]
    indexes = 2 * len(table.entries) + (2 * len(table.entries)) % 4 + 4 * (len(table.entries) + 1)
    bits = (len(cut.locales.parents) + 7) // 8
    bits += -bits % 4
    print("   %-14s the indexes of its %d locales with data: %d bytes. The \"not complete\" bits: %d bytes" % (kind, len(table.entries), indexes, bits))
print("   the list itself, once for all kinds: %d bytes" % five)

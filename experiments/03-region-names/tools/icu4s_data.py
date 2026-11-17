#!/usr/bin/env python3
"""The data tool of experiment 03.

    generate  --cldr <common folder> --out <pack>          CLDR XML to the full pack
    info      <pack>                                       the size of each table
    emit      <pack> --api <full pack> --out <folder>      a C target: the tables, the locale anchors, the header
    symbols   <object files or apps> --out <json>          the requests in the symbols of the code
    recording <file> --out <json>                          the requests of a recorded run
    manifest  --out <json> [--symbols <json>] [--recording <json>] [--locales a,b]
    cut       <pack> --manifest <json> --out <pack>        the pack with only the data of the manifest
    dump      <pack> --locales <file> --out <tsv>          every name of the listed locales, resolved
"""
import argparse
import json
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ElementTree

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pack  # noqa: E402

# The registry: the symbol of each kind.
KIND_SYMBOLS = {"names/regions": "icu4s_names_regions_v1"}
SYMBOL_KINDS = {symbol: kind for kind, symbol in KIND_SYMBOLS.items()}
LOCALE_SYMBOL = "icu4s_locale_"
SKIPPED_DRAFTS = {"unconfirmed", "provisional"}   # as the data build of ICU does
INHERIT = "↑↑↑"                     # the CLDR marker for "use the value of the parent"


def locale_of_file(stem):
    return "und" if stem == "root" else stem.replace("_", "-")


def locale_symbol(locale):
    return LOCALE_SYMBOL + locale.replace("-", "_")


def swift_member(locale):
    return "root" if locale == "und" else locale.replace("-", "_")


# ---------------------------------------------------------------- generate

def generate(args):
    main = os.path.join(args.cldr, "main")
    explicit = {}
    supplemental = ElementTree.parse(os.path.join(args.cldr, "supplemental", "supplementalData.xml")).getroot()
    for group in supplemental.findall("parentLocales"):
        if group.get("component"):
            continue   # parents that are only for collation, plurals and so on
        for element in group.findall("parentLocale"):
            for child in element.get("locales").split():
                explicit[locale_of_file(child)] = locale_of_file(element.get("parent"))

    own = {}
    skipped = {"draft": 0, "alt": 0, "inherit": 0, "bad code": 0}
    for name in sorted(os.listdir(main)):
        if not name.endswith(".xml"):
            continue
        locale = locale_of_file(name[:-4])
        own[locale] = {}
        path = os.path.join(main, name)
        if b"<territories>" not in open(path, "rb").read():
            continue
        for element in ElementTree.parse(path).getroot().findall("./localeDisplayNames/territories/territory"):
            code = element.get("type")
            if element.get("alt"):
                skipped["alt"] += 1
            elif element.get("draft") in SKIPPED_DRAFTS:
                skipped["draft"] += 1
            elif element.text == INHERIT:
                skipped["inherit"] += 1
            elif not re.fullmatch(r"[A-Z]{2}|[0-9]{3}", code):
                skipped["bad code"] += 1
            else:
                own[locale][code] = element.text

    def parent_of(locale):
        if locale == "und":
            return None
        if locale in explicit:
            return explicit[locale]
        while "-" in locale:
            locale = locale.rsplit("-", 1)[0]
            if locale in own:
                return locale
        return "und"

    table = pack.Table("names/regions")
    for locale in own:
        table.parents[locale] = parent_of(locale)
    for parent in set(table.parents.values()) - {None}:
        if parent not in own:
            sys.exit("the parent %s has no file" % parent)

    # A locale keeps only the names that differ from what its parent gives.
    resolved = {}

    def resolve(locale):
        if locale not in resolved:
            parent = table.parents[locale]
            base = dict(resolve(parent)) if parent else {}
            table.names[locale] = {code: name for code, name in own[locale].items() if base.get(code) != name}
            base.update(own[locale])
            resolved[locale] = base
        return resolved[locale]

    for locale in own:
        resolve(locale)
    with open(args.out, "wb") as output:
        output.write(pack.write_pack([table]))
    values = sum(len(v) for v in own.values())
    print("CLDR: %d locale files, %d names read, skipped: %s" % (len(own), values, skipped))
    print("kept after removing names equal to the parent: %d" % sum(len(v) for v in table.names.values()))
    info_table(table)


def info_table(table):
    stats = table.stats()
    print("  %-16s %5d locales %7d names %9s bytes of text %9s bytes in total" % (
        table.kind, stats["locales"], stats["entries"], format(stats["pool"], ","), format(stats["bytes"], ",")))


def info(args):
    for table in pack.read_pack(open(args.pack, "rb").read()):
        info_table(table)


# ---------------------------------------------------------------- emit

def emit(args):
    tables = pack.read_pack(open(args.pack, "rb").read())
    api = pack.read_pack(open(args.api, "rb").read())
    os.makedirs(os.path.join(args.out, "include"), exist_ok=True)
    note = "// Generated by tools/icu4s_data.py. Do not edit.\n"

    # The header declares every kind and every locale of the full pack. It does not change with a cut.
    api_locales = sorted({locale for table in api for locale in table.parents})
    with open(os.path.join(args.out, "include", "CICU4SData.h"), "w") as header:
        header.write(note + "#ifndef CICU4SDATA_H\n#define CICU4SDATA_H\n#include <stdint.h>\n\n")
        header.write("#define ICU4S_NAME(name) __attribute__((swift_name(name)))\n\n")
        header.write("// A value below refers to the symbol of its data. Its function is inline, so the reference\n")
        header.write("// is in the object file of the code that uses the value, not in the library.\n\n")
        header.write("typedef struct ICU4S_NAME(\"ICUDisplayNames\") icu4s_display_names { const uint8_t * _Nonnull table; } icu4s_display_names;\n")
        header.write("extern const uint8_t icu4s_names_regions_v1[];\n")
        header.write("static inline icu4s_display_names icu4s_display_names_regions(void) ICU4S_NAME(\"getter:ICUDisplayNames.regions()\") "
                     "{ icu4s_display_names value = { icu4s_names_regions_v1 }; return value; }\n\n")
        header.write("typedef struct ICU4S_NAME(\"ICULocale\") icu4s_locale { const char * _Nonnull identifier; } icu4s_locale;\n")
        for locale in api_locales:
            symbol = locale_symbol(locale)
            header.write("extern const char %s[];\n" % symbol)
            header.write("static inline icu4s_locale %s_value(void) ICU4S_NAME(\"getter:ICULocale.%s()\") { icu4s_locale value = { %s }; return value; }\n"
                         % (symbol, swift_member(locale), symbol))
        header.write("\n#endif\n")

    for table in tables:
        data = table.to_bytes()
        symbol = KIND_SYMBOLS[table.kind]
        lines = [", ".join(str(byte) for byte in data[i:i + 24]) for i in range(0, len(data), 24)]
        with open(os.path.join(args.out, symbol[len("icu4s_"):-len("_v1")] + ".c"), "w") as source:
            source.write(note + "#include <stdint.h>\nconst uint8_t %s[%d] = {\n  %s\n};\n" % (symbol, len(data), ",\n  ".join(lines)))

    # A locale has an anchor when a table has data for it. The anchor is the identifier of the locale.
    with open(os.path.join(args.out, "locales.c"), "w") as source:
        source.write(note)
        for locale in sorted({locale for table in tables for locale in table.parents}):
            source.write("const char %s[] = \"%s\";\n" % (locale_symbol(locale), locale))
    print("wrote %s: %d tables, %d locale anchors, header with %d locales" % (
        args.out, len(tables), len({l for t in tables for l in t.parents}), len(api_locales)))


# ---------------------------------------------------------------- the sources of the manifest

def symbols(args):
    kinds, locales = set(), set()
    for path in args.files:
        listing = subprocess.run(["nm", "-u", path], capture_output=True, text=True).stdout
        for name in re.findall(r"\b_?(icu4s_[A-Za-z0-9_]+)", listing):
            if name in SYMBOL_KINDS:
                kinds.add(SYMBOL_KINDS[name])
            elif name.startswith(LOCALE_SYMBOL):
                locales.add(name[len(LOCALE_SYMBOL):].replace("_", "-"))
            else:
                sys.exit("unknown symbol %s in %s" % (name, path))
    result = {"source": "code", "kinds": sorted(kinds), "locales": sorted(locales)}
    json.dump(result, open(args.out, "w"), indent=2)
    print("code:      kinds: %s; locales: %s" % (", ".join(result["kinds"]) or "none", " ".join(result["locales"]) or "none"))


def recording(args):
    kinds, locales, read_from = set(), set(), set()
    for line in open(args.file, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        if fields[0] == "resolve":      # resolve, kind, the locale that the code asked for, the locale that the table gave
            kinds.add(fields[1])
            locales.add(fields[2])
        elif fields[0] == "read":       # read, kind, the locale that held the value, the key
            read_from.add(fields[2])
    result = {"source": "recording", "kinds": sorted(kinds), "locales": sorted(locales), "read from": sorted(read_from)}
    json.dump(result, open(args.out, "w"), indent=2)
    print("recording: kinds: %s; locales asked: %s; values came from: %s" % (
        ", ".join(result["kinds"]) or "none", " ".join(result["locales"]) or "none", " ".join(result["read from"]) or "none"))


def manifest(args):
    kinds, locales = {}, {}
    inputs = [json.load(open(path)) for path in (args.symbols, args.recording) if path]
    if args.locales:
        inputs.append({"source": "configuration", "kinds": [], "locales": args.locales.split(",")})
    for item in inputs:
        for kind in item["kinds"]:
            kinds.setdefault(kind, []).append(item["source"])
        for locale in item["locales"]:
            locales.setdefault(locale, []).append(item["source"])
    # Every kind gets every locale: the sources do not say which locale belongs to which kind.
    result = {"kinds": {kind: {"asked by": sources, "locales": dict(sorted(locales.items()))} for kind, sources in sorted(kinds.items())}}
    json.dump(result, open(args.out, "w"), indent=2)
    for kind, value in result["kinds"].items():
        print("  %s (asked by: %s)" % (kind, ", ".join(value["asked by"])))
        for locale, sources in value["locales"].items():
            print("      %-10s asked by: %s" % (locale, ", ".join(sources)))


# ---------------------------------------------------------------- cut

def match(table, locale):
    """The locale of the table that a lookup of this identifier starts from."""
    while locale not in table.parents:
        if "-" not in locale:
            return "und"
        locale = locale.rsplit("-", 1)[0]
    return locale


def cut(args):
    wanted = json.load(open(args.manifest))["kinds"]
    result = []
    for table in pack.read_pack(open(args.pack, "rb").read()):
        if table.kind not in wanted:
            print("  %-16s not in the manifest: left out" % table.kind)
            continue
        asked = sorted(wanted[table.kind]["locales"])
        starts = {locale: match(table, locale) for locale in asked}
        smaller = table.cut(starts.values())
        result.append(smaller)
        added = sorted(set(smaller.parents) - set(starts.values()))
        for locale, start in starts.items():
            if start != locale:
                print("  %-16s %s is not in the data: its lookup starts at %s" % (table.kind, locale, start))
        print("  %-16s asked: %s; added because a lookup can reach them: %s" % (table.kind, " ".join(asked), " ".join(added) or "none"))
        print("  before:", end="")
        info_table(table)
        print("  after: ", end="")
        info_table(smaller)
    with open(args.out, "wb") as output:
        output.write(pack.write_pack(result))


def dump(args):
    locales = open(args.locales).read().split()
    tables = pack.read_pack(open(args.pack, "rb").read())
    table = tables[0]
    codes = sorted({code for names in table.names.values() for code in names})
    with open(args.out, "w", encoding="utf-8") as output:
        for locale in locales:
            for code in codes:
                name, _ = table.lookup(match(table, locale), code)
                output.write("%s\t%s\t%s\n" % (locale, code, name if name is not None else code))
    print("wrote %s: %d locales, %d region codes" % (args.out, len(locales), len(codes)))


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
commands = parser.add_subparsers(dest="command", required=True)
p = commands.add_parser("generate"); p.add_argument("--cldr", required=True); p.add_argument("--out", required=True); p.set_defaults(run=generate)
p = commands.add_parser("info"); p.add_argument("pack"); p.set_defaults(run=info)
p = commands.add_parser("emit"); p.add_argument("pack"); p.add_argument("--api", required=True); p.add_argument("--out", required=True); p.set_defaults(run=emit)
p = commands.add_parser("symbols"); p.add_argument("files", nargs="+"); p.add_argument("--out", required=True); p.set_defaults(run=symbols)
p = commands.add_parser("recording"); p.add_argument("file"); p.add_argument("--out", required=True); p.set_defaults(run=recording)
p = commands.add_parser("manifest"); p.add_argument("--out", required=True); p.add_argument("--symbols"); p.add_argument("--recording"); p.add_argument("--locales"); p.set_defaults(run=manifest)
p = commands.add_parser("cut"); p.add_argument("pack"); p.add_argument("--manifest", required=True); p.add_argument("--out", required=True); p.set_defaults(run=cut)
p = commands.add_parser("dump"); p.add_argument("pack"); p.add_argument("--locales", required=True); p.add_argument("--out", required=True); p.set_defaults(run=dump)
arguments = parser.parse_args()
arguments.run(arguments)

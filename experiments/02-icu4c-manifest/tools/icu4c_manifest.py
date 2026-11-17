#!/usr/bin/env python3
"""The manifest tool of experiment 02, for ICU4C data.

    collect  <trace> --data <icu4c/source/data> --out <manifest.json>
        Reads a recording of the data accesses of an app, and writes the manifest:
        the kinds of data, their locales and their keys.

    filters  <manifest.json> --level files|keys --out <filters.json>
        Writes the filter file that the data build of ICU4C reads.
        files: whole data files, selected by kind and locale.
        keys:  as files, and inside each resource file only the tables and keys of the manifest.

    sizes    <data build folder> --data <icu4c/source/data> [--manifest <manifest.json>]
        Prints the size of each kind in a built data folder (.../data/out/build/icudtNNl).
"""
import argparse
import json
import os
import re
import sys

# The registry: one entry for each data tree of ICU4C.
#   kind      the name of the kind in this project
#   category  the name of the same data in the ICU4C data build
#   extra     files of the tree that are not locales, with their own category
TREES = {
    "region": {"kind": "names/regions", "category": "region_tree", "extra": {}},
    "lang": {"kind": "names/languages", "category": "lang_tree", "extra": {}},
    "curr": {"kind": "currencies", "category": "curr_tree", "extra": {"supplementalData": "curr_supplemental"}},
    "zone": {"kind": "zones/names", "category": "zone_tree", "extra": {"tzdbNames": "zone_supplemental"}},
    "unit": {"kind": "units", "category": "unit_tree", "extra": {}},
    "rbnf": {"kind": "numbers/spellout", "category": "rbnf_tree", "extra": {}},
    "coll": {"kind": "collation", "category": "coll_tree", "extra": {"ucadata": "coll_ucadata"}},
    "brkitr": {"kind": "break", "category": "brkitr_tree", "extra": {}},
    "locales": {"kind": "locale", "category": "locales_tree", "extra": {}},
}

# In a resource file, the depth at which the key of a table is. The default is 1: the whole table.
# Example: /calendar/gregorian is one calendar, so a cut at depth 2 keeps one calendar.
# /Countries/DE is one value, so the cut stays at depth 1 and keeps all regions.
KEY_DEPTH = {"calendar": 2, "NumberElements": 2, "collations": 2}

# The name of each table, for the manifest. A table with no name here keeps its own name.
PARTS = {
    "calendar": "dates", "NumberElements": "numbers", "Countries": "regions", "Currencies": "currencies",
    "zoneStrings": "zone names", "collations": "collation rules", "listPattern": "lists", "fields": "relative time",
}

GENERATED = {"pool", "res_index"}


def stems(folder):
    return {name[:-4] for name in os.listdir(folder) if name.endswith(".txt")} if os.path.isdir(folder) else set()


def split_file(name):
    """'icudt80l-coll/de.res' gives ('coll', 'de', 'res'). '/de.res' gives ('', 'de', 'res')."""
    tree = ""
    match = re.match(r"^(?:icudt\d+[lbe])?-?([a-z]*)/(.+)$", name)
    if match:
        tree, name = match.group(1), match.group(2)
    stem, _, extension = name.rpartition(".")
    return tree, stem, extension


def collect(args):
    locales_in = {tree: stems(os.path.join(args.data, tree)) for tree in TREES}
    misc = stems(os.path.join(args.data, "misc"))
    manifest = {"source": "recording " + os.path.basename(args.trace), "kinds": {}, "unknown": []}

    def entry(kind, category):
        return manifest["kinds"].setdefault(kind, {"category": category, "locales": set(), "files": set(), "tables": set()})

    for line in open(args.trace, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        event, tree, stem, extension = fields[0], *split_file(fields[1])
        if stem in GENERATED:
            continue
        if tree == "" and extension == "res" and stem in misc:
            target = entry("core/" + stem, "misc")
            target["files"].add(stem)
        elif (tree or "locales") in TREES and extension in ("res", "icu"):
            info = TREES[tree or "locales"]
            if stem in info["extra"]:
                target = entry(info["kind"] + "/" + stem, info["extra"][stem])
                target["files"].add(stem)
            elif stem == "root" or stem in locales_in[tree or "locales"]:
                target = entry(info["kind"], info["category"])
                if stem != "root":
                    target["locales"].add(stem)
            else:
                manifest["unknown"].append(fields[1])
                continue
        else:
            manifest["unknown"].append(fields[1])
            continue
        if event == "resource":
            parts = [re.sub(r"\[\d+\]$", "", part) for part in fields[2].split("/") if part]
            if parts and not parts[0].startswith("%%"):
                depth = KEY_DEPTH.get(parts[0], 1)
                if len(parts) >= depth:
                    target["tables"].add("/" + "/".join(parts[:depth]))

    for value in manifest["kinds"].values():
        for key in ("locales", "files", "tables"):
            value[key] = sorted(value[key])
    manifest["kinds"] = dict(sorted(manifest["kinds"].items()))
    manifest["unknown"] = sorted(set(manifest["unknown"]))
    if manifest["unknown"]:
        sys.exit("The recording names data that the registry does not know: %s" % ", ".join(manifest["unknown"]))
    json.dump(manifest, open(args.out, "w"), indent=2, ensure_ascii=False)
    print_manifest(manifest)


def print_manifest(manifest):
    for kind, value in manifest["kinds"].items():
        details = []
        if value["locales"]:
            details.append("locales: " + " ".join(value["locales"]))
        named = [PARTS.get(table.split("/")[1], table.split("/")[1]) + ("/" + "/".join(table.split("/")[2:]) if table.count("/") > 1 else "")
                 for table in value["tables"]]
        if named:
            details.append("tables: " + ", ".join(named))
        print("  %-28s %s" % (kind, "; ".join(details)))


def filters(args):
    manifest = json.load(open(args.manifest, encoding="utf-8"))
    feature = {}
    resource = []
    misc_files = []
    for kind, value in manifest["kinds"].items():
        category = value["category"]
        if category == "misc":
            misc_files += value["files"]
        elif category.endswith("_tree"):
            # root is always part of a locale filter. includeChildren is off: only the locales of the manifest.
            feature[category] = {"filterType": "locale", "includelist": value["locales"] or ["root"], "includeChildren": False}
        else:
            feature[category] = "include"
        if args.level == "keys" and value["tables"] and category != "misc":
            resource.append({"categories": [category], "rules": ["+" + table for table in value["tables"]]})
    if misc_files:
        feature["misc"] = {"includelist": sorted(misc_files)}
        if args.level == "keys":
            for kind, value in manifest["kinds"].items():
                if value["category"] == "misc" and value["tables"]:
                    resource.append({"categories": ["misc"], "files": {"includelist": value["files"]},
                                     "rules": ["+" + table for table in value["tables"]]})
    if args.level == "files":
        # In the additive strategy, a resource file is empty unless a rule adds its content.
        resource = [{"categories": sorted(feature), "rules": ["+/"]}]
    result = {"strategy": "additive", "featureFilters": feature, "resourceFilters": resource}
    json.dump(result, open(args.out, "w"), indent=2)
    print("wrote %s: %d categories, %d resource rules" % (args.out, len(feature), sum(len(r["rules"]) for r in resource)))


def sizes(args):
    locales_in = {tree: stems(os.path.join(args.data, tree)) for tree in TREES}
    misc = stems(os.path.join(args.data, "misc"))
    totals = {}
    for folder, _, names in os.walk(args.build):
        tree = os.path.relpath(folder, args.build)
        tree = "" if tree == "." else tree.split(os.sep)[0]
        for name in names:
            stem, _, extension = name.rpartition(".")
            size = os.path.getsize(os.path.join(folder, name))
            if tree == "" and stem in misc and extension == "res":
                kind = "core (supplemental files)"
            elif (tree or "locales") in TREES and extension in ("res", "icu"):
                kind = TREES[tree or "locales"]["kind"]
            elif extension == "cnv" or stem == "cnvalias":
                kind = "converters"
            elif tree == "brkitr":
                kind = "break"
            elif tree == "translit":
                kind = "transforms"
            else:
                kind = "other (normalization, names, string prep)"
            count, total = totals.get(kind, (0, 0))
            totals[kind] = (count + 1, total + size)
    for kind, (count, total) in sorted(totals.items(), key=lambda item: -item[1][1]):
        print("  %-42s %5d files %12s bytes" % (kind, count, format(total, ",")))
    print("  %-42s %5d files %12s bytes" % ("TOTAL", sum(c for c, _ in totals.values()), format(sum(t for _, t in totals.values()), ",")))


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
commands = parser.add_subparsers(dest="command", required=True)
p = commands.add_parser("collect")
p.add_argument("trace")
p.add_argument("--data", required=True)
p.add_argument("--out", required=True)
p.set_defaults(run=collect)
p = commands.add_parser("filters")
p.add_argument("manifest")
p.add_argument("--level", choices=["files", "keys"], required=True)
p.add_argument("--out", required=True)
p.set_defaults(run=filters)
p = commands.add_parser("sizes")
p.add_argument("build")
p.add_argument("--data", required=True)
p.set_defaults(run=sizes)
arguments = parser.parse_args()
arguments.run(arguments)

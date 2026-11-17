#!/usr/bin/env python3
"""The ICU4C side of experiment 05: between the data manifest and the data build of ICU4C.

    from-recording <recording> --data <icu4c/source/data> --out <manifest>
        Writes a manifest from a recording of the data accesses of an ICU4C app.

    filters <manifest> --out <filters.json>
        Writes the filter file that the data build of ICU4C reads.

ICU4C keeps several kinds in one resource file, and its filter works on a whole tree of files.
So this adapter can ship more than the manifest asks for. It never ships less.
The supplemental files of ICU4C (the core data) always ship: the manifest does not list them.
"""
import argparse
import json
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "manifest"))
import manifest as M  # noqa: E402

OTHER = "x-icu4c/other"   # tables of ICU4C that have no standard kind yet
PATTERN_TABLES = ("DateTimeSkeletons", "availableFormats", "appendItems")
NOT_A_NUMBERING_SYSTEM = {"default", "native", "traditional", "finance", "minimumGroupingDigits", "minimalPairs"}
# kind -> (tree of ICU4C, rules for the resource filter); keys are handled in the code below
WHOLE_TREE = {
    "names/regions": "region", "currencies": "curr", "zones/names": "zone", "units": "unit",
    "numbers/spellout": "rbnf", "break/rules": "brkitr",
}
TABLES = {
    "names/languages": ("lang", ["Languages", "Languages%long", "Languages%short", "Languages%variant", "Languages%menu"]),
    "names/scripts": ("lang", ["Scripts", "Scripts%stand-alone", "Scripts%short", "Scripts%variant"]),
    "dates/relative": ("locales", ["fields"]),
    "numbers": ("locales", ["NumberElements"]),
    "lists": ("locales", ["listPattern"]),
}
CATEGORY = {"locales": "locales_tree", "lang": "lang_tree", "region": "region_tree", "curr": "curr_tree", "zone": "zone_tree",
            "unit": "unit_tree", "rbnf": "rbnf_tree", "coll": "coll_tree", "brkitr": "brkitr_tree"}
DEPENDS = {"currencies": ["curr_supplemental"], "collation": ["coll_ucadata"]}
NOT_LOCALES = {"curr": {"supplementalData"}, "zone": {"tzdbNames"}, "coll": {"ucadata"}}


def stems(folder):
    return {name[:-4] for name in os.listdir(folder) if name.endswith(".txt")} if os.path.isdir(folder) else set()


def classify(tree, parts):
    """The kind and the keys of one read of a resource path in a locale file of a tree."""
    top = parts[0] if parts else None
    if tree == "locales":
        if top == "calendar":
            sub = parts[2] if len(parts) > 2 else ""
            kind = ("dates/intervals" if sub == "intervalFormats"
                    else "dates/patterns" if sub.startswith("DateTimePatterns") or sub in PATTERN_TABLES else "dates/names")
            return kind, ({"calendar": [parts[1]]} if len(parts) > 1 else {})
        if top == "NumberElements":
            system = parts[1] if len(parts) > 1 else None
            return "numbers", ({"numbering-system": [system]} if system and system not in NOT_A_NUMBERING_SYSTEM else {})
        for kind, (kind_tree, tables) in TABLES.items():
            if kind_tree == "locales" and top in tables:
                return kind, {}
        return (OTHER, {"locales-table": [top]}) if top else (None, {})
    if tree == "lang":
        for kind, (kind_tree, tables) in TABLES.items():
            if kind_tree == "lang" and top in tables:
                return kind, {}
        return (OTHER, {"lang-table": [top]}) if top else (None, {})
    if tree == "coll":
        named = len(parts) > 1 and parts[0] == "collations" and parts[1] != "default"
        return "collation", ({"type": [parts[1]]} if named else {})
    for kind, kind_tree in WHOLE_TREE.items():
        if kind_tree == tree:
            return kind, {}
    return None, {}


def from_recording(args):
    locales_in = {tree: stems(os.path.join(args.data, tree)) for tree in CATEGORY}
    misc = stems(os.path.join(args.data, "misc"))
    result = M.new()
    # A key counts only when every read of the kind names it. Other reads do not narrow the kind.
    for line in open(args.recording, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        if fields[0] != "resource":
            continue   # an open with no read does not say which kind was used
        match = re.match(r"^(?:icudt\d+[lbe])?-?([a-z]*)/(.+)\.res$", fields[1])
        if not match:
            sys.exit("the recording names a file that this adapter does not know: %s" % fields[1])
        tree, stem = match.group(1) or "locales", match.group(2)
        if (tree == "locales" and stem in misc) or stem in NOT_LOCALES.get(tree, ()) or stem in ("pool", "res_index"):
            continue   # core data and the dependencies of a kind: the cut adds them
        if tree not in CATEGORY or (stem != "root" and stem not in locales_in[tree]):
            sys.exit("the recording names a file that this adapter does not know: %s" % fields[1])
        parts = [re.sub(r"\[\d+\]$", "", part) for part in fields[2].split("/") if part and not part.startswith("%%")]
        kind, keys = classify(tree, parts)
        if kind is None:
            continue
        locale = [] if stem == "root" else [stem]
        M.add(result, "recording", kind=kind, own_locales=locale, keys=keys)
    M.save(result, args.out)
    print(M.describe(M.load(args.out)))


def icu_locale(locale):
    return locale.replace("-", "_")


def filters(args):
    manifest = M.load(args.manifest)
    tree_locales, tree_rules, extra = {}, {}, {"misc"}
    for kind, entry in manifest["kinds"].items():
        keys = entry.get("keys", {})
        if kind in WHOLE_TREE:
            tree, rules = WHOLE_TREE[kind], ["+/"]
        elif kind in TABLES:
            tree, rules = TABLES[kind][0], ["+/" + table for table in TABLES[kind][1]]
        elif kind in ("dates/names", "dates/patterns", "dates/intervals"):
            tree = "locales"
            rules = ["+/calendar/" + calendar for calendar in keys["calendar"]] if "calendar" in keys else ["+/calendar"]
        elif kind == "collation":
            tree = "coll"
            rules = ["+/collations/default"] + ["+/collations/" + name for name in keys["type"]] if "type" in keys else ["+/collations"]
        elif kind == OTHER:
            for key, tree in (("locales-table", "locales"), ("lang-table", "lang")):
                if key in keys:
                    tree_rules.setdefault(tree, []).extend("+/" + table for table in keys[key])
                    tree_locales.setdefault(tree, set()).update(M.effective_locales(manifest, kind))
            continue
        elif M.is_private(kind):
            continue   # a private kind of another tool
        else:
            sys.exit("the ICU4C adapter has no rule for the kind %s" % kind)
        tree_rules.setdefault(tree, []).extend(rules)
        tree_locales.setdefault(tree, set()).update(M.effective_locales(manifest, kind))
        extra.update(DEPENDS.get(kind, []))

    feature = {category: "include" for category in sorted(extra)}
    resource = [{"categories": sorted(extra), "rules": ["+/"]}]
    for tree in sorted(tree_rules):
        locales = tree_locales[tree]
        if M.ALL in locales:
            feature[CATEGORY[tree]] = "include"
        else:
            listed = sorted(icu_locale(locale) for locale in locales if locale != "und")
            feature[CATEGORY[tree]] = {"filterType": "locale", "includelist": listed or ["root"], "includeChildren": False}
        rules = sorted(set(tree_rules[tree]))
        resource.append({"categories": [CATEGORY[tree]], "rules": ["+/"] if "+/" in rules else rules})
    json.dump({"strategy": "additive", "featureFilters": feature, "resourceFilters": resource}, open(args.out, "w"), indent=2)
    print("wrote %s: %d categories of ICU4C" % (args.out, len(feature)))


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
commands = parser.add_subparsers(dest="command", required=True)
p = commands.add_parser("from-recording"); p.add_argument("recording"); p.add_argument("--data", required=True); p.add_argument("--out", required=True); p.set_defaults(run=from_recording)
p = commands.add_parser("filters"); p.add_argument("manifest"); p.add_argument("--out", required=True); p.set_defaults(run=filters)
arguments = parser.parse_args()
arguments.run(arguments)

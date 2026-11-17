#!/usr/bin/env python3
"""The Swift side of experiment 05: between the data manifest and the pack of experiment 03.

    from-requests --out <manifest> [--symbols <json>] [--recording <json>]
        Writes a manifest from the requests that the tool of experiment 03 collected:
        from the symbols of the code, and from a recorded run.

    cut <pack> --manifest <manifest> --out <pack>
        Writes the pack with only the data of the manifest.

Experiment 03 has one table, the region names. A kind of the manifest that has no table
yet is named in the output and left out.
"""
import argparse
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "manifest"))
sys.path.insert(0, os.path.join(HERE, "..", "03-region-names", "tools"))
import manifest as M  # noqa: E402
import pack           # noqa: E402


def from_requests(args):
    result = M.new()
    for path in (args.symbols, args.recording):
        if path:
            requests = json.load(open(path))
            for kind in requests["kinds"]:
                M.add(result, requests["source"], kind=kind)
            # These 2 sources know the locales of the app, not which kind each locale is for.
            M.add(result, requests["source"], locales=requests["locales"])
    M.save(result, args.out)
    print(M.describe(M.load(args.out)))


def start(table, locale):
    while locale not in table.parents:
        if "-" not in locale:
            return "und"
        locale = locale.rsplit("-", 1)[0]
    return locale


def cut(args):
    manifest = M.load(args.manifest)
    tables = {table.kind: table for table in pack.read_pack(open(args.pack, "rb").read())}
    result = []
    for kind in manifest["kinds"]:
        if M.is_private(kind):
            continue
        if kind not in tables:
            print("  %-18s no table yet in this experiment: left out" % kind)
            continue
        table = tables[kind]
        asked = sorted(M.effective_locales(manifest, kind))
        chosen = list(table.parents) if M.ALL in asked else [start(table, locale) for locale in asked] + ["und"]
        smaller = table.cut(chosen)
        result.append(smaller)
        print("  %-18s asked: %s; %d locales and %s bytes, from %d locales and %s bytes" % (
            kind, " ".join(asked), len(smaller.parents), format(smaller.stats()["bytes"], ","), len(table.parents), format(table.stats()["bytes"], ",")))
    with open(args.out, "wb") as output:
        output.write(pack.write_pack(result))


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
commands = parser.add_subparsers(dest="command", required=True)
p = commands.add_parser("from-requests"); p.add_argument("--out", required=True); p.add_argument("--symbols"); p.add_argument("--recording"); p.set_defaults(run=from_requests)
p = commands.add_parser("cut"); p.add_argument("pack"); p.add_argument("--manifest", required=True); p.add_argument("--out", required=True); p.set_defaults(run=cut)
arguments = parser.parse_args()
arguments.run(arguments)

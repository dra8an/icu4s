#!/usr/bin/env python3
"""The data manifest, format 1: read, check, write and merge.

The format is specified in the document "Data manifest format". This file is the
one implementation of it. Every tool that makes or uses a manifest goes through it.

    manifest.py check <file>...                 says if each file is a valid manifest
    manifest.py show  <file>                    prints what the manifest ships
    manifest.py merge <file>... --out <file>    merges manifests
    manifest.py write <file> --out <file>       writes the file again in the one written form

As a module: load, loads, dump, save, new, add, effective_locales, merge, ManifestError.
"""
import json
import re
import sys

VERSION = 1
ALL = "*"
PRIVATE = "x-"

# The kinds of version 1: does the kind depend on the locale, and its keys.
KINDS = {
    "names/regions": (True, ()),
    "names/languages": (True, ()),
    "names/scripts": (True, ()),
    "dates/names": (True, ("calendar",)),
    "dates/patterns": (True, ("calendar",)),
    "dates/intervals": (True, ("calendar",)),
    "dates/relative": (True, ()),
    "numbers": (True, ("numbering-system",)),
    "numbers/spellout": (True, ()),
    "plurals": (True, ()),
    "numbers/compact": (True, ()),
    "currencies": (True, ("currency",)),
    "units": (True, ("unit",)),
    "lists": (True, ()),
    "zones/names": (True, ("zone",)),
    "zones/rules": (False, ("zone",)),
    "collation": (True, ("type",)),
    "break/rules": (True, ()),
    "break/dictionaries": (False, ("script",)),
    "converters": (False, ("encoding",)),
}
SOURCES = ("code", "recording", "localizations", "configuration")


class ManifestError(Exception):
    pass


def is_private(kind):
    return kind.startswith(PRIVATE)


def locale_dependent(kind):
    return True if is_private(kind) else KINDS[kind][0]


def canonical_locale(identifier):
    """'de_at' and 'DE-AT' give 'de-AT'. 'root' gives 'und'. '*' stays."""
    if identifier == ALL:
        return ALL
    parts = re.split(r"[-_]", identifier)
    if not parts[0] or not all(re.fullmatch(r"[A-Za-z0-9]{1,8}", part) for part in parts):
        raise ManifestError("not a locale: %r" % identifier)
    result = [parts[0].lower()]
    if result[0] == "root":
        result[0] = "und"
    for part in parts[1:]:
        if len(part) == 4 and part.isalpha():
            result.append(part.title())
        elif len(part) == 2 or (len(part) == 3 and part.isdigit()):
            result.append(part.upper())
        else:
            result.append(part.lower())
    return "-".join(result)


def _sources(value, where):
    if not isinstance(value, list) or not all(isinstance(item, str) and item for item in value):
        raise ManifestError("%s: the sources must be a list of names" % where)
    return sorted(set(value))


def _locales(value, where):
    if not isinstance(value, dict):
        raise ManifestError("%s: the locales must be an object" % where)
    result = {}
    for identifier, sources in value.items():
        locale = canonical_locale(identifier)
        result[locale] = sorted(set(result.get(locale, [])) | set(_sources(sources, "%s, locale %s" % (where, identifier))))
    return result


def normalize(value):
    """Checks a manifest and gives it back in its normal form. Unknown fields are left out."""
    if not isinstance(value, dict) or "manifest" not in value:
        raise ManifestError("not a manifest: the field 'manifest' is missing")
    version = value["manifest"]
    if not isinstance(version, int) or isinstance(version, bool) or version < 1:
        raise ManifestError("the version must be a number from 1")
    if version > VERSION:
        raise ManifestError("this is a manifest of version %d, and this tool knows version %d" % (version, VERSION))
    result = {"manifest": VERSION, "locales": _locales(value.get("locales", {}), "manifest"), "kinds": {}}
    kinds = value.get("kinds", {})
    if not isinstance(kinds, dict):
        raise ManifestError("the kinds must be an object")
    for kind, entry in kinds.items():
        where = "kind %s" % kind
        if not is_private(kind) and kind not in KINDS:
            raise ManifestError("%s: not a kind of version %d" % (where, VERSION))
        if not isinstance(entry, dict):
            raise ManifestError("%s: must be an object" % where)
        out = {"sources": _sources(entry.get("sources", []), where)}
        if "locales" in entry:
            if not locale_dependent(kind):
                raise ManifestError("%s: this kind does not depend on the locale" % where)
            out["locales"] = _locales(entry["locales"], where)
        if "keys" in entry:
            if not isinstance(entry["keys"], dict):
                raise ManifestError("%s: the keys must be an object" % where)
            out["keys"] = {}
            for key, values in entry["keys"].items():
                if not is_private(kind) and key not in KINDS[kind][1]:
                    raise ManifestError("%s: %r is not a key of this kind" % (where, key))
                if not isinstance(values, list) or not all(isinstance(item, str) and item for item in values):
                    raise ManifestError("%s, key %s: the values must be a list of names" % (where, key))
                out["keys"][key] = sorted(set(values))
        result["kinds"][kind] = out
    return result


def loads(text):
    try:
        return normalize(json.loads(text))
    except json.JSONDecodeError as error:
        raise ManifestError("not JSON: %s" % error)


def load(path):
    with open(path, encoding="utf-8") as file:
        return loads(file.read())


def dump(manifest):
    """The one written form: sorted names, sorted lists, 2 spaces, one final line break."""
    return json.dumps(normalize(manifest), indent=2, sort_keys=True, ensure_ascii=False) + "\n"


def save(manifest, path):
    with open(path, "w", encoding="utf-8") as file:
        file.write(dump(manifest))


def new():
    return {"manifest": VERSION, "locales": {}, "kinds": {}}


def add(manifest, source, kind=None, locales=(), own_locales=None, keys=None):
    """Adds a request. locales go to the app, own_locales to the kind."""
    for locale in locales:
        entry = manifest["locales"].setdefault(canonical_locale(locale), [])
        if source not in entry:
            entry.append(source)
    if kind is not None:
        entry = manifest["kinds"].setdefault(kind, {"sources": []})
        if source not in entry["sources"]:
            entry["sources"].append(source)
        if own_locales is not None:
            own = entry.setdefault("locales", {})
            for locale in own_locales:
                sources = own.setdefault(canonical_locale(locale), [])
                if source not in sources:
                    sources.append(source)
        for key, values in (keys or {}).items():
            listed = entry.setdefault("keys", {}).setdefault(key, [])
            listed.extend(value for value in values if value not in listed)
    return manifest


def effective_locales(manifest, kind):
    """The locales that a kind gets, with their sources."""
    if not locale_dependent(kind):
        return {}
    entry = manifest["kinds"][kind]
    return entry["locales"] if "locales" in entry else manifest["locales"]


def _join(a, b):
    result = {locale: list(sources) for locale, sources in a.items()}
    for locale, sources in b.items():
        result[locale] = sorted(set(result.get(locale, [])) | set(sources))
    return result


def merge(a, b):
    """A manifest that ships what a ships and what b ships.

    It adds no kind and no locale of a kind. Inside one kind, the key values of both go to the
    locales of both, so the result can ship a key value for a locale that neither asked for.
    """
    a, b = normalize(a), normalize(b)
    result = {"manifest": VERSION, "locales": _join(a["locales"], b["locales"]), "kinds": {}}
    for kind in sorted(set(a["kinds"]) | set(b["kinds"])):
        holders = [manifest for manifest in (a, b) if kind in manifest["kinds"]]
        entry = {"sources": sorted({source for manifest in holders for source in manifest["kinds"][kind]["sources"]})}
        if locale_dependent(kind):
            locales = {}
            for manifest in holders:
                locales = _join(locales, effective_locales(manifest, kind))
            if set(locales) != set(result["locales"]):
                entry["locales"] = locales
        listed = [manifest["kinds"][kind].get("keys", {}) for manifest in holders]
        keys = {key: sorted({value for item in listed for value in item[key]})
                for key in set().union(*listed) if all(key in item for item in listed)}
        if keys:
            entry["keys"] = keys
        result["kinds"][kind] = entry
    return normalize(result)


def ships(manifest):
    """What a manifest ships, as a set: (kind, locale or None, key or None, value or '*')."""
    result = set()
    for kind, entry in manifest["kinds"].items():
        locales = sorted(effective_locales(manifest, kind)) if locale_dependent(kind) else [None]
        keys = entry.get("keys", {})
        for locale in locales:
            result.add((kind, locale, None, None))
            for key, values in keys.items():
                for value in values:
                    result.add((kind, locale, key, value))
    return result


def describe(manifest):
    lines = []
    for kind, entry in manifest["kinds"].items():
        parts = []
        if locale_dependent(kind):
            locales = effective_locales(manifest, kind)
            parts.append("locales: " + (" ".join(sorted(locales)) or "none (root only)"))
        for key, values in sorted(entry.get("keys", {}).items()):
            parts.append("%s: %s" % (key, " ".join(values)))
        lines.append("  %-18s %s   (asked by: %s)" % (kind, "; ".join(parts), ", ".join(entry["sources"]) or "nobody"))
    return "\n".join(lines) if lines else "  (no kinds)"


def main(arguments):
    if len(arguments) < 2 or arguments[0] not in ("check", "show", "merge", "write"):
        sys.exit(__doc__)
    command, rest = arguments[0], arguments[1:]
    out = None
    if "--out" in rest:
        out = rest[rest.index("--out") + 1]
        rest = rest[:rest.index("--out")]
    try:
        if command == "check":
            for path in rest:
                load(path)
                print("%s: valid" % path)
        elif command == "show":
            print(describe(load(rest[0])))
        elif command == "write":
            save(load(rest[0]), out)
        elif command == "merge":
            result = load(rest[0])
            for path in rest[1:]:
                result = merge(result, load(path))
            save(result, out)
            print(describe(result))
    except ManifestError as error:
        sys.exit("error: %s" % error)


if __name__ == "__main__":
    main(sys.argv[1:])

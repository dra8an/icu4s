"""The kind transliteration: ICU4C 80's transliterators (decision 142), from ICU4C's own data as its runtime reads it
(work/icu-translit/translit.jsonl, written by DataBuild/tools/translit_export.cpp: the registry of root.txt with the
rules as genrb stripped them, the locale bundle el, the AnyTransliterators), and the likely scripts of languages (CLDR's
likelySubtags.xml, for ICU4C's uscript_getCode of a locale). Root only; keys of 4 bytes, the FNV-1a hash (31 bits) of a
name, so that a lookup by an identifier is one hash. Every value starts with its name, which the reader checks.

    "id:<identifier in lower case>"   -> "id\\t<identifier>\\t<f|i|a>\\t<F|R>\\t<rules key in hex, or the alias>"
                                         (f a visible rule file, i an internal one, a an alias; the direction of the rules)
    "rules:<hex of the rules' hash>"  -> "rules\\t<hex>\\t<rules>"   (the rules of a file, once for all its identifiers)
    "any:<identifier in lower case>"  -> "any\\t<identifier>\\t<target>\\t<variant>\\t<UScriptCode of the target>"
    "anytarget:<target in lower case>" -> "anytarget\\t<target>"   (its special inverse is Null)
    "bundle:<locale>:<resource>"      -> "bundle\\t<locale>:<resource>\\t<items separated by tabs>"
    "bundles"                         -> "bundles\\t<the locales with a bundle, separated by tabs>"
    "parents"                         -> "parents\\t<child=parent ...>"   (CLDR's parent locales)
    "deps:<identifier in lower case>" -> "deps\\t<identifier>\\t<hexadecimal keys ...>\\t<property kinds ...>"
                                         (the values it needs, and the property kinds that it reads; not in a cut)
    "set:<property expression>"       -> "set\\t<expression>\\t<the set as a pattern without properties>"
                                         (each "[:Greek:]", "\\p{Lu}" of the rules, resolved: decision 144)
    "scripts"                         -> "scripts\\t\\t<code>=<names>;..."   (the names of the scripts, short name first,
                                         separated by "|": ICU4C's uscript_getCode and uscript_getName without the
                                         property names)
    "likely"                          -> "likely\\t<language[_REGION][=<script code>] ...>"   (no script: Latn)
"""
import json
import os
import re

import kind_properties
import tables

EXPORT = "work/icu-translit/translit.jsonl"
# For each identifier, forward and reverse: the names of the values that making it reads (written by
# "icu4s-verify translit-deps"; the cut of a manifest's identifiers keeps them).
DEPENDENCIES = "DataBuild/transliteration-deps.txt"
# The property expressions of the rules with their sets (written by "icu4s-verify translit-sets"; decision 144).
SETS = "DataBuild/transliteration-sets.txt"
# The values that every cut keeps (read when the data is opened, or by the special inverses).
ALWAYS = ["likely", "bundles", "parents", "scripts"]


fnv = tables.transliteration_key


class Transliteration:
    kind = "transliteration"

    def __init__(self, cldr):
        self.cldr = cldr

    def read(self, locale, root):
        pass

    def finish(self, locales):
        entries = {}

        def put(name, value):
            key = fnv(name)
            assert key not in entries, ("a hash collision", name)
            entries[key] = value.encode("utf-8")

        rules = {}
        bundles = []
        for line in open(EXPORT, encoding="utf-8"):
            d = json.loads(line)
            if "type" in d:
                if "-t-" in d["id"]:
                    continue        # ICU4C's registry skips the BCP 47 identifiers
                if d["type"] == "alias":
                    payload = d["text"]
                else:
                    rk = "%08x" % fnv("rules:" + d["text"])
                    rules.setdefault(rk, d["text"])
                    assert rules[rk] == d["text"]
                    payload = rk
                put("id:" + d["id"].lower(), "\t".join(["id", d["id"], d["type"][0], d["direction"], payload]))
            elif "any" in d:
                put("any:" + d["any"].lower(), "\t".join(["any", d["any"], d["target"], d["variant"], str(d["script"])]))
                if fnv("anytarget:" + d["target"].lower()) not in entries:
                    put("anytarget:" + d["target"].lower(), "\t".join(["anytarget", d["target"]]))
            elif "bundle" in d:
                name = "%s:%s" % (d["bundle"], d["key"])
                put("bundle:" + name, "\t".join(["bundle", name] + d["items"]))
                if d["bundle"] not in bundles:
                    bundles.append(d["bundle"])
        for rk, text in sorted(rules.items()):
            put("rules:" + rk, "\t".join(["rules", rk, text]))
        # The locale bundles of ICU4C's transliterator data (el, en; root aside): a spec is a locale when its fallback
        # reaches one of them or root (TransliteratorSpec); en has no rules, but it makes "en..." a locale.
        sources = "experiments/02-icu4c-manifest/work/src/icu4c/source/data/translit"
        for name in sorted(os.listdir(sources)):
            if name.endswith(".txt") and "_" not in name and name != "root.txt" and name[:-4] not in bundles:
                bundles.append(name[:-4])
        put("bundles", "\t".join(["bundles"] + bundles))
        # CLDR's parent locales (the default component), for ICU4C's resource fallback (uresbund.cpp getParentLocaleID).
        supplemental = open(os.path.join(self.cldr, "supplemental", "supplementalData.xml"), encoding="utf-8").read()
        block = re.search(r"<parentLocales>(.*?)</parentLocales>", supplemental, re.S).group(1)
        parents = []
        for parent, children in re.findall(r'<parentLocale parent="([^"]+)"[^>]*locales="([^"]+)"', block):
            parents += ["%s=%s" % (child, parent) for child in children.split()]
        put("parents", "\t".join(["parents", " ".join(parents)]))
        xml = open(os.path.join(self.cldr, "supplemental", "likelySubtags.xml"), encoding="utf-8").read()
        scripts = {}
        for source, target in re.findall(r'<likelySubtag from="([^"]+)" to="([^"]+)"', xml):
            parts = source.split("_")
            if len(parts) > 2 or (len(parts) == 2 and len(parts[1]) == 4):
                continue        # only language and language_REGION
            scripts[source] = target.split("_")[1]
        # language_REGION only where its script is not the language's (the reader looks up language_REGION first).
        # Languages whose likely script is Latin: only those with locale data in CLDR, or that are a source or a target of
        # an identifier ("Any" is the language Anyin for ICU4C's uscript_getCode); the others are as unknown.
        known = {name.split("_")[0] for name in os.listdir(os.path.join(self.cldr, "main"))}
        for line in open(EXPORT, encoding="utf-8"):
            d = json.loads(line)
            for name in [d.get("id", ""), d.get("any", "")] + d.get("available", []):
                for spec in re.split(r"[-/]", name):
                    known.add(spec.split("_")[0].lower())
        likely = []
        for source, script in scripts.items():
            if "_" in source and source.split("_")[0] != "und" and scripts.get(source.split("_")[0]) == script:
                continue
            if script == "Latn" and source.split("_")[0] not in known and source.split("_")[0] != "und":
                continue
            likely.append(source if script == "Latn" else source + "=" + script)
        put("likely", "\t".join(["likely", " ".join(likely)]))
        # The names of the scripts (UCHAR_SCRIPT, 0x100A), from the export of the properties.
        script_names = []
        for line in kind_properties.read_export()["properties/names"][3].split("\n"):
            fields = line.split("\t")
            if len(fields) == 4 and fields[0] == "V" and fields[1] == "4106":
                script_names.append((int(fields[2]), fields[3]))
        put("scripts", "\t".join(["scripts", "", ";".join("%d=%s" % item for item in sorted(script_names))]))
        for line in open(SETS, encoding="utf-8"):
            expression, pattern = line.rstrip("\n").split("\t", 1)
            put("set:" + expression, "\t".join(["set", expression, pattern]))
        deps = {}
        for line in open(DEPENDENCIES, encoding="utf-8"):
            fields = line.rstrip("\n").split("\t")
            deps.setdefault(fields[1].lower(), (fields[1], set()))[1].update(name for name in fields[2:] if name)
        for key, (identifier, names) in sorted(deps.items()):
            values = sorted(name for name in names if not name.startswith("property:"))
            properties = sorted(name[len("property:"):] for name in names if name.startswith("property:"))
            put("deps:" + key, "\t".join(["deps", identifier, " ".join("%x" % fnv(name) for name in values), " ".join(properties)]))
        table = tables.Table(self.kind)
        table.entries = {"und": entries}
        print("transliteration: %d entries, %d rule texts, %d bytes" % (len(entries), len(rules), sum(len(v) for v in entries.values())))
        return table


class UnicodeSetPatterns:
    """The kind unicodeset/patterns (decision 144): the sets of the patterns that an app writes as literals
    (UnicodeSet(pattern: "[[:L:]&[:Greek:]]")), each resolved by the data tool when it makes the app's data, so that the
    app needs no property for them. The pack has the kind with no values: the data tool computes them for the patterns
    of the manifest (key "pattern"). Root only; keys of 4 bytes, the FNV-1a hash (31 bits) of the pattern, as the kind
    transliteration.

    "<pattern>" -> "<pattern>\\t<the set as a pattern without properties>"
    """
    kind = "unicodeset/patterns"

    def read(self, locale, root):
        pass

    def finish(self, locales):
        return tables.Table(self.kind)

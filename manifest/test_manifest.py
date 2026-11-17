#!/usr/bin/env python3
"""Tests of manifest.py. Run: python3 -I -B test_manifest.py"""
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import manifest as M  # noqa: E402

EXAMPLE = """{
  "manifest": 1,
  "locales": {"de": ["code"], "ja": ["code", "recording"], "sv": ["configuration"]},
  "kinds": {
    "names/regions": {"sources": ["code"]},
    "dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian"]}},
    "collation": {"sources": ["recording"], "locales": {"sv": ["recording"]}, "keys": {"type": ["standard"]}}
  }
}"""
checks = 0


def check(condition, what):
    global checks
    checks += 1
    if not condition:
        sys.exit("FAILED: %s" % what)


def refused(text, what):
    try:
        M.loads(text)
    except M.ManifestError:
        return check(True, what)
    check(False, what + " (was accepted)")


# The example of the document.
example = M.loads(EXAMPLE)
check(sorted(M.effective_locales(example, "names/regions")) == ["de", "ja", "sv"], "a kind gets the locales of the app")
check(sorted(M.effective_locales(example, "collation")) == ["sv"], "an own list replaces the locales of the app")
check(M.loads(M.dump(example)) == example, "writing and reading gives the same manifest")
check(M.dump(example) == M.dump(M.loads(M.dump(example))), "the written form is stable")
check(M.dump(example).endswith("}\n"), "one final line break")

# The form of the names.
check(M.canonical_locale("de_at") == "de-AT" and M.canonical_locale("ZH-hant-hk") == "zh-Hant-HK", "the case of a locale")
check(M.canonical_locale("root") == "und" and M.canonical_locale("es_419") == "es-419" and M.canonical_locale("*") == "*", "root, digits and all")
check(M.loads('{"manifest": 1, "locales": {"de_AT": ["code"], "de-at": ["recording"]}}')["locales"] == {"de-AT": ["code", "recording"]},
      "two spellings of one locale are one locale")

# What a tool must refuse, and what it must accept.
refused('{"locales": {}}', "no version")
refused('{"manifest": 2}', "a higher version")
refused('{"manifest": 1, "kinds": {"names/planets": {}}}', "an unknown kind")
refused('{"manifest": 1, "kinds": {"names/regions": {"keys": {"calendar": ["gregorian"]}}}}', "a key that the kind does not have")
refused('{"manifest": 1, "kinds": {"converters": {"locales": {"de": ["code"]}}}}', "locales for a kind that has none")
refused('{"manifest": 1, "locales": {"d e": ["code"]}}', "a bad locale")
check(M.loads('{"manifest": 1, "future": true, "kinds": {"names/regions": {"sources": ["code"], "size": 9}}}')["kinds"]
      == {"names/regions": {"sources": ["code"]}}, "an unknown field is ignored")
check("x-icu4c/other" in M.loads('{"manifest": 1, "kinds": {"x-icu4c/other": {"keys": {"table": ["fields"]}}}}')["kinds"], "a private kind is accepted")
check(M.loads('{"manifest": 1, "locales": {"de": ["plugin:v2"]}}')["locales"] == {"de": ["plugin:v2"]}, "an unknown source is accepted")

# The merge of the document.
other = M.loads('{"manifest": 1, "locales": {"fr": ["code"]}, "kinds": {"lists": {"sources": ["code"]}, '
                '"dates/names": {"sources": ["code"]}, "collation": {"sources": ["code"], "keys": {"type": ["phonebook"]}}}}')
merged = M.merge(example, other)
check(sorted(merged["locales"]) == ["de", "fr", "ja", "sv"], "the locales of the app are the locales of both")
check(sorted(M.effective_locales(merged, "names/regions")) == ["de", "ja", "sv"], "a kind of one manifest keeps its locales")
check(sorted(M.effective_locales(merged, "lists")) == ["fr"], "a kind of the other manifest keeps its locales")
check(sorted(M.effective_locales(merged, "dates/names")) == ["de", "fr", "ja", "sv"], "a kind of both gets the locales of both")
check("locales" not in merged["kinds"]["dates/names"], "no own list when it equals the locales of the app")
check(sorted(M.effective_locales(merged, "collation")) == ["fr", "sv"], "an own list joins with the locales of the other app")
check("keys" not in merged["kinds"]["dates/names"], "a key that one side does not list means all values")
check(merged["kinds"]["collation"]["keys"] == {"type": ["phonebook", "standard"]}, "a key that both list gets the values of both")


# The merge on random manifests: order does not matter, twice is once, it ships all that the 2 ship,
# and it adds no kind and no locale. It can add a key value for a locale: one kind has one list of
# locales and one list of values for each key, so the values of both manifests go to the locales of both.
def random_manifest(rng):
    value = M.new()
    for locale in rng.sample(["de", "ja", "sv", "fr", "es-MX", "zh-Hant", "und"], rng.randint(0, 4)):
        M.add(value, rng.choice(M.SOURCES), locales=[locale])
    for kind in rng.sample(sorted(M.KINDS), rng.randint(0, 6)):
        dependent, keys = M.KINDS[kind]
        own = rng.sample(["de", "ja", "sv", "en"], rng.randint(0, 3)) if dependent and rng.random() < 0.4 else None
        chosen = {key: rng.sample(["a", "b", "c", "d"], rng.randint(1, 3)) for key in keys if rng.random() < 0.5}
        M.add(value, rng.choice(M.SOURCES), kind=kind, own_locales=own, keys=chosen)
    return M.normalize(value)


def covers(manifest):
    """What ships, with 'all values' written out, so that 2 manifests can be compared."""
    result = set()
    for kind, entry in manifest["kinds"].items():
        locales = sorted(M.effective_locales(manifest, kind)) if M.locale_dependent(kind) else [None]
        for locale in locales:
            for key in M.KINDS[kind][1] or (None,):
                for value in (entry.get("keys", {}).get(key) or ["a", "b", "c", "d"]) if key else [None]:
                    result.add((kind, locale, key, value))
        result.add((kind, "und", None, None))   # the root always ships with a kind
    return result


rng = random.Random(49)
for _ in range(2000):
    a, b = random_manifest(rng), random_manifest(rng)
    ab = M.merge(a, b)
    check(M.dump(ab) == M.dump(M.merge(b, a)), "the order of a merge does not matter")
    check(covers(M.merge(a, a)) == covers(a), "a merge with itself ships the same")
    check(M.dump(M.merge(ab, a)) == M.dump(ab), "merging again changes nothing")
    check(covers(ab) >= covers(a) | covers(b), "a merge ships all that the 2 ship")
    pairs = lambda m: {(kind, locale) for kind, locale, _, _ in covers(m)}
    check(pairs(ab) == pairs(a) | pairs(b), "a merge adds no kind and no locale of a kind")
    check(set(ab["kinds"]) == set(a["kinds"]) | set(b["kinds"]), "a merge has the kinds of both")

print("%d checks passed" % checks)

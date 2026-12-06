"""The kind locales/transforms (question 25, decision 215): CLDR's likely subtags and aliases, for `Locale.maximized()`,
`minimized()` and `canonicalized()` (the module LocaleTransforms; as ICU4X's LocaleExpander and LocaleCanonicalizer,
and ICU4C's addLikelySubtags, minimizeSubtags and canonicalize). Both are values of the root ("und"); all numbers are
little-endian.

Key 0, the likely subtags (supplemental/likelySubtags.xml, all of CLDR's 7,868 rules, as ICU4C 80 has them):
    u8 count, the scripts: 4 bytes each ("Latn"); a script is its 1-based index in this list (0: none)
    u8 count, the regions: 3 bytes each ("US" and a 0, or "419"); a region is its 1-based index
    the rule of "und": 3 bytes of language, a script, a region
    the 676 languages of 2 letters (aa ... zz): 2 bytes each, a script and a region (0, 0: no rule)
    the languages of 3 letters: a bit for each of the 17,576 (aaa ... zzz, in 275 words of 64 bits), the number of bits
        set before each word (275 × u16), then 2 bytes for each set bit, a script and a region
    5 lists of the other rules, each a u16 count and sorted records of 5 bytes (a language is 3 bytes, padded with 0):
        language and script -> region          (3 + 1, 1)
        language and region -> script          (3 + 1, 1)
        script -> language and region          (1, 3 + 1)
        region -> language and script          (1, 3 + 1)
        script and region -> language          (1 + 1, 3)
    In CLDR's rules a language's result has the same language, so a rule of a language stores only its script and region.

Key 1, the aliases (supplemental/supplementalMetadata.xml): 5 lists (languages, scripts, regions, variants,
subdivisions), each a u16 count, a u16 offset of each rule into the list's text, and the text: each rule "type
replacement\\n" in BCP 47 form, sorted by type. A language rule's type is a language identifier ("sgn-BR",
"und-aaland", "en-GB-oed"); rules whose type is not one in BCP 47 ("i-ami", "sgn-BE-FR") cannot match an identifier of
BCP 47 and are left out, and so are the region rules of 3 letters ("AFG"). A region rule may have several replacements ("CS" is "RS ME").
"""
import os
import re
import struct

import tables


def language_bytes(language):
    return language.encode("ascii") + b"\0" * (3 - len(language))


def is_bcp47_language_id(subtags):
    """The subtags of a unicode_language_id (BCP 47): a language, then a script, a region and variants, each if there."""
    if not subtags or not (2 <= len(subtags[0]) <= 3 or 5 <= len(subtags[0]) <= 8) or not subtags[0].isalpha():
        return False
    i = 1
    if i < len(subtags) and len(subtags[i]) == 4 and subtags[i].isalpha():
        i += 1
    if i < len(subtags) and (len(subtags[i]) == 2 and subtags[i].isalpha() or len(subtags[i]) == 3 and subtags[i].isdigit()):
        i += 1
    while i < len(subtags) and subtags[i].isalnum() and (5 <= len(subtags[i]) <= 8 or len(subtags[i]) == 4 and subtags[i][0].isdigit()):
        i += 1
    return i == len(subtags)


def canonical_case(subtags):
    """BCP 47's case: the language and variants in small letters, a script in title case, a region in capitals."""
    out = [subtags[0].lower()]
    for subtag in subtags[1:]:
        if len(subtag) == 4 and subtag.isalpha():
            out.append(subtag.title())
        elif len(subtag) == 2 or len(subtag) == 3 and subtag.isdigit():
            out.append(subtag.upper())
        else:
            out.append(subtag.lower())
    return out


def likely_table(path):
    text = re.sub(r"<!--.*?-->", "", open(path, encoding="utf-8").read(), flags=re.S)
    rules = re.findall(r'<likelySubtag from="([^"]+)" to="([^"]+)"', text)
    scripts, regions = set(), set()
    parsed = []
    for source, target in rules:
        source, target = source.split("_"), target.split("_")
        for part in source[1:] + target[1:]:
            (scripts if len(part) == 4 else regions).add(part)
        parsed.append((source, target))
    scripts, regions = sorted(scripts), sorted(regions)
    assert len(scripts) < 256 and len(regions) < 256
    script_number = {s: i + 1 for i, s in enumerate(scripts)}
    region_number = {r: i + 1 for i, r in enumerate(regions)}
    two = [b"\0\0"] * 676
    three = {}
    und = None
    lists = [[] for _ in range(5)]
    for source, (language, script, region) in parsed:
        shape = ["L" if source[0] != "und" else "und"] + ["S" if len(p) == 4 else "R" for p in source[1:]]
        value = bytes([script_number[script], region_number[region]])
        if shape == ["und"]:
            und = language_bytes(language) + value
        elif shape == ["L"]:
            assert source[0] == language
            if len(language) == 2:
                two[(ord(language[0]) - 97) * 26 + ord(language[1]) - 97] = value
            else:
                three[(ord(language[0]) - 97) * 676 + (ord(language[1]) - 97) * 26 + ord(language[2]) - 97] = value
        elif shape == ["L", "S"]:
            lists[0].append(language_bytes(source[0]) + bytes([script_number[source[1]], region_number[region]]))
        elif shape == ["L", "R"]:
            lists[1].append(language_bytes(source[0]) + bytes([region_number[source[1]], script_number[script]]))
        elif shape == ["und", "S"]:
            lists[2].append(bytes([script_number[source[1]]]) + language_bytes(language) + bytes([region_number[region]]))
        elif shape == ["und", "R"]:
            lists[3].append(bytes([region_number[source[1]]]) + language_bytes(language) + bytes([script_number[script]]))
        elif shape == ["und", "S", "R"]:
            lists[4].append(bytes([script_number[source[1]], region_number[source[2]]]) + language_bytes(language))
        else:
            raise ValueError("a likely subtags rule of an unknown shape: %s" % "_".join(source))
    out = bytearray([len(scripts)]) + b"".join(s.encode("ascii") for s in scripts)
    out += bytes([len(regions)]) + b"".join(r.encode("ascii") + b"\0" * (3 - len(r)) for r in regions)
    out += und
    out += b"".join(two)
    words = [0] * 275
    for n in three:
        words[n >> 6] |= 1 << (n & 63)
    counts, total = [], 0
    for word in words:
        counts.append(total)
        total += bin(word).count("1")
    out += b"".join(struct.pack("<Q", w) for w in words) + b"".join(struct.pack("<H", c) for c in counts)
    out += b"".join(three[n] for n in sorted(three))
    for records in lists:
        records.sort()
        out += struct.pack("<H", len(records)) + b"".join(records)
    return bytes(out), len(rules)


def alias_table(path):
    # Without XML comments: CLDR keeps some rules commented out ("Special case <languageAlias type="sr" replacement="sh"
    # ...>"), which would loop with "sh" -> "sr-Latn".
    text = re.sub(r"<!--.*?-->", "", open(path, encoding="utf-8").read(), flags=re.S)
    sections = {"languageAlias": {}, "scriptAlias": {}, "territoryAlias": {}, "variantAlias": {}, "subdivisionAlias": {}}
    for name, attributes in re.findall(r"<(languageAlias|scriptAlias|territoryAlias|variantAlias|subdivisionAlias) ([^>]*)/>", text):
        kind = re.search(r'type="([^"]*)"', attributes).group(1)
        replacement = re.search(r'replacement="([^"]*)"', attributes).group(1)
        if name == "languageAlias":
            subtags = kind.split("_")
            if not is_bcp47_language_id(subtags):
                continue
            kind = "-".join(canonical_case(subtags))
            replacement = "-".join(canonical_case(replacement.split("_")))
        elif name == "territoryAlias" and not (len(kind) == 2 and kind.isalpha() or len(kind) == 3 and kind.isdigit()):
            continue    # a region of 3 letters ("AFG") is not a region subtag of BCP 47
        elif name == "variantAlias":
            kind, replacement = kind.lower(), replacement.lower()
        sections[name].setdefault(kind, replacement)    # the first rule of a type, as CLDR lists it
    out = bytearray()
    for name in ["languageAlias", "scriptAlias", "territoryAlias", "variantAlias", "subdivisionAlias"]:
        rules = sorted(sections[name].items())
        body, offsets = bytearray(), []
        for kind, replacement in rules:
            offsets.append(len(body))
            body += ("%s %s\n" % (kind, replacement)).encode("ascii")
        assert len(body) < 65536
        out += struct.pack("<H", len(rules)) + b"".join(struct.pack("<H", o) for o in offsets) + body
    return bytes(out), {name: len(rules) for name, rules in sections.items()}


class Locales:
    kind = "locales/transforms"

    def __init__(self, cldr_root):
        self.supplemental = os.path.join(cldr_root, "supplemental")

    def read(self, locale, root):
        pass

    def finish(self, locales):
        likely, count = likely_table(os.path.join(self.supplemental, "likelySubtags.xml"))
        aliases, counts = alias_table(os.path.join(self.supplemental, "supplementalMetadata.xml"))
        table = tables.Table(self.kind)
        table.entries = {"und": {0: likely, 1: aliases}}
        print("locales/transforms: %d likely subtags in %d bytes, aliases %s in %d bytes" % (count, len(likely), counts, len(aliases)))
        return table

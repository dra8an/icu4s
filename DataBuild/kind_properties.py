"""The Unicode properties of ICU4C 80 (decision 132), from Scripts/get-icu-properties.sh (work/icu-properties/properties.txt,
ICU4C's own API, so that the values have ICU4C's numbers). A kind for each property, so that an app gets only the
properties that it uses: "properties/<ICU4C's short name>" (properties/Alpha, properties/gc), and properties/nv (numeric
values), properties/scx (script extensions), properties/names (the names of properties and values). Root only, key 0.

The list of the kinds, with their codes and their names in Swift, is DataBuild/properties.tsv (in git):
    python3 -I -B DataBuild/kind_properties.py list > DataBuild/properties.tsv

Values:
  binary  an inversion list: u32 count, then the boundaries (u32): the first code point of each range that has the
          property, then the first one after it, and so on; then u32 count of strings and the strings (the properties
          of strings, as Basic_Emoji: each a u8 length and UTF-8 bytes).
  age     a CompactTrie of the age of each code point (major << 8 | minor; 0 for unassigned).
  int     a CompactTrie (DataBuild/compact_trie.py) of the value of each code point (0 where the property's value is 0),
          or, when it is at most half the trie's bytes, a sorted list of ranges (decision 173): u32 FFFFFFFF, u32 count,
          then u32 (first code point << 11 | value) for each range.
  nv      a CompactTrie of 1 + the index of the value, then the values as float64 (u32 count first).
  scx     a CompactTrie of (offset << 8 | count) into its buffer of 16-bit script codes.
  charnames  the character names (properties/na, decision 177), from Scripts/get-icu-names.sh (work/icu-names/names.txt,
          ICU4C's u_charName): u32 count of words, u32 offset of every 16th word in the word bytes, u32 length of the word
          bytes and the words (u8 length, ASCII); u32 count of groups and for each (u32 code point >> 5, u32 offset in the group bytes);
          u32 length of the group bytes and the groups: u32 the bits of the 32 code points that have a name, then for
          each of them u8 the length of its tokens and the tokens (a word's number < 0xC0 in 1 byte, else 0xC0 | high,
          low; the word "-" is a hyphen with no spaces, the other words are joined by spaces); u32 count of aliases and
          for each (u32 code point, u8 length, the bytes), padded to 4; u32 count of ranges of code points with no name
          whose label has another category than the reader's rule (assigned, with no name in ICU4C's data) and for each
          (u32 first, u32 last, u32 the category: ICU4C's charCatNames); u32 count of algorithmic ranges and for each
          (u32 first, u32 last, u8 type 0: the prefix and the code point in hexadecimal, 1: a Hangul syllable, u8 count of
          hexadecimal digits, u8 length of the prefix, the prefix), padded to 4.
  names   sorted binary tables of the names (names_table below, overnight T14), made from lines of UTF-8 text
          "P\\t<UProperty>\\t<names>" and "V\\t<UProperty>\\t<value>\\t<names>" (read_export keeps them); names are ICU4C's
          aliases, short name first, separated by "|".
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import compact_trie  # noqa: E402

EXPORT = "work/icu-properties/properties.txt"
LIST = os.path.join(HERE, "properties.tsv")
FIRST_CODE = 100


def swift_name(long_name):
    """lowerCamel of ICU4C's long name: ASCII_Hex_Digit -> asciiHexDigit, ID_Continue -> idContinue."""
    parts = [p for p in long_name.replace("-", "_").split("_") if p]
    first = parts[0].lower() if parts[0].isupper() or len(parts[0]) <= 1 else parts[0][0].lower() + parts[0][1:]
    return first + "".join(p[0].upper() + p[1:] for p in parts[1:])


def read_export(path=EXPORT):
    """{kind name: (type, UProperty, names, payload)} in the order of the export, and the names lines."""
    result, names = {}, []
    if not os.path.exists(path):
        raise SystemExit("no %s: run Scripts/get-icu-properties.sh first" % path)
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        kind = fields[0]
        if kind in ("binary", "int", "numeric", "scx", "mask", "string", "age"):
            number, aliases = int(fields[1]), fields[2]
            names.append("P\t%d\t%s" % (number, aliases))
            short = aliases.split("|")[0] or aliases.split("|")[1]
            if kind == "binary":
                result["properties/" + short] = ("binary", number, aliases, fields[3] + "\t" + fields[4])
            elif kind == "age":
                result["properties/age"] = ("age", number, aliases, fields[3])
            elif kind == "int":
                result["properties/" + short] = ("int", number, aliases, fields[5])
            elif kind == "numeric":
                result["properties/nv"] = ("numeric", number, aliases, fields[3])
            elif kind == "scx":
                result["properties/scx"] = ("scx", number, aliases, fields[3])
        elif kind == "value":
            names.append("V\t%s\t%s\t%s" % (fields[1], fields[2], fields[3]))
    result["properties/names"] = ("names", -1, "names", "\n".join(names) + "\n")
    # The character names (decision 177): ICU4C's UCHAR_NAME, from work/icu-names/names.txt.
    result["properties/na"] = ("charnames", 0x4005, "na|Name", None)
    return result


NAMES_EXPORT = "work/icu-names/names.txt"
# ICU4C's categories of the labels of code points with no name (unames.cpp charCatNames), in its order.
CATEGORY_LABELS = ["unassigned", "uppercase letter", "lowercase letter", "titlecase letter", "modifier letter", "other letter",
                   "non spacing mark", "enclosing mark", "combining spacing mark", "decimal digit number", "letter number",
                   "other number", "space separator", "line separator", "paragraph separator", "control", "format",
                   "private use area", "surrogate", "dash punctuation", "start punctuation", "end punctuation",
                   "connector punctuation", "other punctuation", "math symbol", "currency symbol", "modifier symbol",
                   "other symbol", "initial punctuation", "final punctuation", "noncharacter", "lead surrogate", "trail surrogate"]
ALGORITHMIC_PREFIXES = ("CJK UNIFIED IDEOGRAPH-", "CJK COMPATIBILITY IDEOGRAPH-", "EGYPTIAN HIEROGLYPH-", "TANGUT IDEOGRAPH-",
                        "KHITAN SMALL SCRIPT CHARACTER-", "NUSHU CHARACTER-")


def names_bytes(path=NAMES_EXPORT):
    """The value of properties/na (see "charnames" above)."""
    import re
    names, aliases, algorithmic, labels = {}, {}, [], []   # algorithmic: [first, last, type, digits, prefix]
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        cp, name, alias = fields[:3]
        c = int(cp, 16)
        if len(fields) > 3:
            # A code point with no name and the category of its label (its ranges: labels).
            category = CATEGORY_LABELS.index(fields[3])
            if labels and labels[-1][1] == c - 1 and labels[-1][2] == category:
                labels[-1][1] = c
            else:
                labels.append([c, c, category])
            continue
        if alias:
            aliases[c] = alias
        if not name:
            continue
        prefix = next((p for p in ALGORITHMIC_PREFIXES if name.startswith(p) and name[len(p):] == "%04X" % c), None)
        if prefix is not None or name.startswith("HANGUL SYLLABLE "):
            kind, digits = (1, 0) if prefix is None else (0, len(name) - len(prefix))
            prefix = prefix or "HANGUL SYLLABLE "
            if algorithmic and algorithmic[-1][1] == c - 1 and algorithmic[-1][2:] == [kind, digits, prefix]:
                algorithmic[-1][1] = c
            else:
                algorithmic.append([c, c, kind, digits, prefix])
            continue
        names[c] = name

    def tokens(name):
        # Words split at spaces, and at hyphens between letters or digits ("-" between 2 tokens); a word that starts or
        # ends with a hyphen ("-UM") stays whole.
        out = []
        for space_word in name.split(" "):
            assert space_word and space_word != "-", name
            whole = space_word.startswith("-") or space_word.endswith("-") or "--" in space_word
            for i, part in enumerate([space_word] if whole else space_word.split("-")):
                if i:
                    out.append("-")
                out.append(part)
        return out

    # Spaces are implicit between words; "-" joins 2 words with no spaces.
    from collections import Counter
    counts = Counter(t for name in names.values() for t in tokens(name))
    words = [w for w, _ in counts.most_common()]
    number = {w: i for i, w in enumerate(words)}
    assert len(words) <= 0x3FFF
    word_bytes, offsets = b"", []
    for i, w in enumerate(words):
        if i % 16 == 0:
            offsets.append(len(word_bytes))
        assert len(w) < 256
        word_bytes += bytes([len(w)]) + w.encode("ascii")
    out = struct.pack("<I", len(words)) + b"".join(struct.pack("<I", o) for o in offsets) + struct.pack("<I", len(word_bytes)) + word_bytes
    out += b"\0" * (-len(out) % 4)
    groups, group_bytes = [], b""
    for group in sorted(set(c >> 5 for c in names)):
        groups.append((group, len(group_bytes)))
        bits, body = 0, b""
        for k in range(32):
            c = group << 5 | k
            if c in names:
                bits |= 1 << k
                encoded = b""
                for t in tokens(names[c]):
                    i = number[t]
                    encoded += bytes([i]) if i < 0xC0 else bytes([0xC0 | (i >> 8), i & 0xFF])
                assert len(encoded) < 256, names[c]
                body += bytes([len(encoded)]) + encoded
        group_bytes += struct.pack("<I", bits) + body
        group_bytes += b"\0" * (-len(group_bytes) % 4)
    out += struct.pack("<I", len(groups)) + b"".join(struct.pack("<2I", g, o) for g, o in groups) + struct.pack("<I", len(group_bytes)) + group_bytes
    alias_bytes = b"".join(struct.pack("<IB", c, len(a)) + a.encode("ascii") for c, a in sorted(aliases.items()))
    out += struct.pack("<I", len(aliases)) + alias_bytes
    out += b"\0" * (-len(out) % 4)
    out += struct.pack("<I", len(labels)) + b"".join(struct.pack("<3I", first, last, category) for first, last, category in labels)
    out += struct.pack("<I", len(algorithmic))
    for first, last, kind, digits, prefix in algorithmic:
        out += struct.pack("<2I3B", first, last, kind, digits, len(prefix)) + prefix.encode("ascii")
        out += b"\0" * (-len(out) % 4)
    return out


def property_list():
    """[(code, kind, type, UProperty, long name, Swift name)] from DataBuild/properties.tsv."""
    rows = []
    for line in open(LIST, encoding="utf-8"):
        if line.startswith("#"):
            continue
        code, kind, type_, number, long_name, swift = line.rstrip("\n").split("\t")
        rows.append((int(code), kind, type_, int(number), long_name, swift))
    return rows


def ranges(text):
    for part in text.split(",") if text else []:
        span, _, value = part.partition(":")
        start, end = (int(x, 16) for x in span.split("-"))
        yield start, end, value


def best_trie(values, buffer=()):
    """The smallest CompactTrie of the values: 4-bit entries when there are at most 16 values, 8-bit entries when there
    are at most 256 (decision 145), else 16-bit entries; each with the shifts that give the fewest bytes."""
    distinct = len(set(values.values()) | {0})
    if distinct <= 16:
        return compact_trie.pack_trie(values, list(buffer), small=True)
    return min((compact_trie.pack_trie(values, list(buffer), False, top, data, nibbles=False, bytes_=distinct <= 256)
                for top in (9, 10, 11, 12) for data in (3, 4, 5, 6) if data < top), key=len)


# Properties whose value is always a trie, never a list of ranges: SpoofBidi reads properties/gc as a trie
# (BidiSkeleton.generalCategories), as it does not link UnicodeProperties, whose CodePointMap reads both forms (the code
# review of 2026-11-29; with CLDR 49 gc is a trie anyway).
TRIE_ONLY = {"properties/gc"}


def value_bytes(type_, payload, kind=None):
    if type_ == "binary":
        code_points, strings = payload.split("\t")
        bounds = []
        for start, end, _ in ranges(code_points):
            bounds += [start, end + 1]
        out = struct.pack("<I%dI" % len(bounds), len(bounds), *bounds)
        texts = ["".join(chr(int(c, 16)) for c in item.split(" ")).encode("utf-8") for item in strings.split(",")] if strings else []
        out += struct.pack("<I", len(texts))
        for text in texts:
            assert len(text) < 256
            out += bytes([len(text)]) + text
        return out
    if type_ == "charnames":
        return names_bytes()
    if type_ == "age":
        values = {}
        for start, end, value in ranges(payload):
            major, minor = (int(x) for x in value.split("."))
            for cp in range(start, end + 1):
                values[cp] = major << 8 | minor
        return best_trie(values)
    if type_ == "int":
        values = {}
        for start, end, value in ranges(payload):
            for cp in range(start, end + 1):
                values[cp] = int(value)
        trie = best_trie(values)
        # Or a sorted list of ranges, when that is at most half the trie (decision 173): u32 FFFFFFFF (a trie starts with
        # its limit, a multiple of 512), u32 count, then u32 (first code point << 11 | value) for each range, the ranges
        # of value 0 too; 2 ranges next to each other never have the same value.
        entries, previous_end = [], -1
        for start, end, value in ranges(payload):
            if start != previous_end + 1:
                entries.append((previous_end + 1, 0))
            if not entries or entries[-1][1] != int(value):
                entries.append((start, int(value)))
            previous_end = end
        if previous_end < 0x10FFFF:
            entries.append((previous_end + 1, 0))
        merged = []
        for start, value in entries:
            if not merged or merged[-1][1] != value:
                merged.append((start, value))
        assert all(value < 2048 for _, value in merged)
        listed = struct.pack("<2I", 0xFFFFFFFF, len(merged)) + b"".join(struct.pack("<I", start << 11 | value) for start, value in merged)
        return listed if 2 * len(listed) <= len(trie) and kind not in TRIE_ONLY else trie
    if type_ == "numeric":
        table, values = [], {}
        for start, end, value in ranges(payload):
            number = float(value)
            if number not in table:
                table.append(number)
            for cp in range(start, end + 1):
                values[cp] = table.index(number) + 1
        trie = best_trie(values)
        return struct.pack("<I", len(trie)) + trie + struct.pack("<I%dd" % len(table), len(table), *table)
    if type_ == "scx":
        lists, buffer, values = {}, [], {}
        for start, end, value in ranges(payload):
            scripts = tuple(int(s) for s in value.split(" "))
            if scripts not in lists:
                lists[scripts] = len(buffer)
                buffer += list(scripts)
            for cp in range(start, end + 1):
                values[cp] = lists[scripts] << 8 | len(scripts)
        return best_trie(values, buffer)
    if type_ == "names":
        return names_table(payload)
    raise ValueError(type_)


def loose(name):
    """UAX44-LM3, as PropertyNames.loose: without spaces, "_" and "-", ASCII capitals in lower case."""
    return "".join(c for c in name if c not in " _-").translate({c: c + 32 for c in range(0x41, 0x5B)})


def names_table(text):
    """The value of properties/names (the review of 2026-12-02, overnight T14): binary tables, read in place by
    PropertyNames with binary searches (it parsed these lines into 4 dictionaries, 19 KB of code). Little-endian; the
    names are "short|long|alias..." in a pool of UTF-8 at the end (offsets u16 into it):
      u32 count of properties, u32 count of values, u32 count of property names, u32 count of value names
      properties (sorted by UProperty), 16 bytes: i32 UProperty, u16 offset, u8 length, u8 0, u16 first value,
          u16 count of values, u16 first value name, u16 count of value names
      values (by property, then value), 8 bytes: i32 value, u16 offset, u8 length, u8 0
      property names (sorted by their loose form, UAX44-LM3), 4 bytes: u16 offset, u8 length of the alias, u8 property
      value names (by property, then their loose form), 6 bytes: u16 offset, u8 length of the alias, u8 0, u16 value
    The aliases are inside the pool's names. A loose form that two lines give keeps the later line's meaning, as the
    dictionaries did."""
    properties, values, property_by_name, value_by_name = {}, {}, {}, {}
    for line in text.split("\n"):
        fields = line.split("\t")
        if fields[0] == "P" and len(fields) >= 3:
            number = int(fields[1])
            properties[number] = fields[2]
            for alias in fields[2].split("|"):
                if alias:
                    property_by_name[loose(alias)] = (number, alias)
        elif fields[0] == "V" and len(fields) >= 4:
            number, value = int(fields[1]), int(fields[2])
            values[(number, value)] = fields[3]
            properties.setdefault(number, "")
            for alias in fields[3].split("|"):
                if alias:
                    value_by_name[(number, loose(alias))] = (value, alias)
    pool, at = bytearray(), {}

    def put(names):
        data = names.encode("utf-8")
        if data not in at:
            at[data] = len(pool)
            pool.extend(data)
        assert len(data) < 256 and at[data] + len(data) <= 0xFFFF
        return at[data], len(data)

    numbers = sorted(properties)
    row_of_property = {number: i for i, number in enumerate(numbers)}
    value_keys = sorted(values)
    row_of_value = {key: i for i, key in enumerate(value_keys)}
    name_keys = sorted(value_by_name, key=lambda k: (k[0], k[1].encode("utf-8")))
    out = struct.pack("<4I", len(numbers), len(value_keys), len(property_by_name), len(name_keys))
    for number in numbers:
        rows = [i for i, key in enumerate(value_keys) if key[0] == number]
        names_ = [i for i, key in enumerate(name_keys) if key[0] == number]
        out += struct.pack("<iHBBHHHH", number, *put(properties[number]), 0, rows[0] if rows else 0, len(rows),
                           names_[0] if names_ else 0, len(names_))
    for key in value_keys:
        out += struct.pack("<iHBB", key[1], *put(values[key]), 0)
    for name in sorted(property_by_name, key=lambda n: n.encode("utf-8")):
        number, alias = property_by_name[name]
        out += struct.pack("<HBB", *alias_in(properties[number], alias, put), row_of_property[number])
    for key in name_keys:
        value, alias = value_by_name[key]
        assert row_of_value[(key[0], value)] <= 0xFFFF
        out += struct.pack("<HBBH", *alias_in(values[(key[0], value)], alias, put), 0, row_of_value[(key[0], value)])
    return out + bytes(pool)


def alias_in(names, alias, put):
    """The offset and length of an alias in the pool, inside its names ("short|long|...")."""
    offset, _ = put(names)
    parts, at = names.encode("utf-8").split(b"|"), 0
    for part in parts:
        if part == alias.encode("utf-8"):
            return offset + at, len(part)
        at += len(part) + 1
    raise ValueError(alias)


class Property:
    """One kind of properties (build.py makes one for each line of DataBuild/properties.tsv)."""
    _export = None

    def __init__(self, kind, type_):
        self.kind = kind
        self.type = type_

    def read(self, locale, root):
        pass

    def finish(self, locales):
        import tables
        if Property._export is None:
            Property._export = read_export()
        type_, number, aliases, payload = Property._export[self.kind]
        table = tables.Table(self.kind)
        table.entries = {"und": {0: value_bytes(type_, payload, self.kind)}}
        return table


def kinds():
    return [Property(kind, type_) for _, kind, type_, _, _, _ in property_list()]


def symbol(kind):
    return "icu4s_" + kind.replace("/", "_") + "_v1"


def type_name(long_name):
    """The name of the C value of a property in Swift: Property + UpperCamel of the long name."""
    if long_name == "names":
        return "PropertyNameData"   # not PropertyNames: the Swift class of the names
    name = swift_name(long_name)
    return "Property" + name[0].upper() + name[1:]


def c_values():
    """The C values of build.py's VALUES, one for each property kind."""
    return [(type_name(long_name), "icu4s_property_" + kind.split("/", 1)[1].lower(), "table", "Unicode property " + long_name,
             [("table", kind)]) for _, kind, _, _, long_name, _ in property_list()]


def registry_swift():
    """Sources/DataKit/RegistryProperties.swift."""
    rows = property_list()
    lines = ["// Generated by `python3 -I -B DataBuild/kind_properties.py swift` from DataBuild/properties.tsv: the kinds of the",
             "// Unicode properties (decision 132), which Registry adds to its lists. Do not edit by hand.", "",
             "extension Registry {", "    /// Each kind: its code, its type (binary, int, numeric, scx, names) and ICU4C's UProperty.",
             "    public static let propertyKinds: [(kind: String, code: Int, type: String, property: Int)] = ["]
    lines += ['        ("%s", %d, "%s", %d),' % (kind, code, type_, number) for code, kind, type_, number, _, _ in rows]
    lines += ["    ]", "", "    static var propertyKindCodes: [String: Int] { Dictionary(uniqueKeysWithValues: propertyKinds.map { ($0.kind, $0.code) }) }",
              "    static var propertyKeySizes: [String: Int] { Dictionary(uniqueKeysWithValues: propertyKinds.map { ($0.kind, 2) }) }",
              '    static var propertySymbols: [String: String] { Dictionary(uniqueKeysWithValues: propertyKinds.map { ($0.kind, "icu4s_" + $0.kind.replacingOccurrences(of: "/", with: "_") + "_v1") }) }',
              "    static var propertyKindSet: Set<String> { Set(propertyKinds.map(\\.kind)) }",
              "    static var propertyManifestKinds: [String: (localeDependent: Bool, keys: [String])] { Dictionary(uniqueKeysWithValues: propertyKinds.map { ($0.kind, (false, [])) }) }",
              "}"]
    return "\n".join(lines) + "\n"


# The type of the values of each enumerated property (decision 146): UpperCamel of its long name, except the properties
# that share their values (the 3 combining classes, the 4 quick checks).
SHARED_VALUE_TYPES = {"properties/ccc": "CanonicalCombiningClass", "properties/lccc": "CanonicalCombiningClass",
                      "properties/tccc": "CanonicalCombiningClass", "properties/NFD_QC": "NormalizationQuickCheck",
                      "properties/NFKD_QC": "NormalizationQuickCheck", "properties/NFC_QC": "NormalizationQuickCheck",
                      "properties/NFKC_QC": "NormalizationQuickCheck"}
SWIFT_KEYWORDS = {"associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init", "inout",
                  "internal", "let", "open", "operator", "private", "protocol", "public", "rethrows", "static", "struct",
                  "subscript", "typealias", "var", "break", "case", "continue", "default", "defer", "do", "else",
                  "fallthrough", "for", "guard", "if", "in", "repeat", "return", "switch", "where", "while", "as", "any",
                  "catch", "false", "is", "nil", "super", "self", "Self", "throw", "throws", "true", "try", "some"}


def value_type(kind, long_name):
    if kind in SHARED_VALUE_TYPES:
        return SHARED_VALUE_TYPES[kind]
    name = swift_name(long_name)
    return name[0].upper() + name[1:]


def value_types():
    """{type: (doc, [(constant, value, short name, long name)])} from ICU4C's names of the values of the enumerated
    properties; a value without a name has no constant (its raw value still works)."""
    rows = [r for r in property_list() if r[2] == "int"]
    names = {}
    for line in read_export()["properties/names"][3].split("\n"):
        fields = line.split("\t")
        if len(fields) == 4 and fields[0] == "V":
            names.setdefault(int(fields[1]), []).append((int(fields[2]), fields[3]))
    types = {}
    for _, kind, _, number, long_name, _ in rows:
        type_ = value_type(kind, long_name)
        entry = types.setdefault(type_, ([], {}))
        entry[0].append(long_name)
        for value, aliases in names.get(number, []):
            parts = aliases.split("|")
            long_value = parts[1] if len(parts) > 1 and parts[1] else parts[0]
            if not long_value:
                continue
            constant = swift_name(long_value)
            assert constant.replace("_", "a").isalnum() and not constant[0].isdigit(), constant
            known = entry[1].get(constant)
            assert known is None or known[0] == value, (type_, constant, known, value)
            entry[1][constant] = (value, parts[0], long_value)
    return {t: (props, sorted(((c,) + v for c, v in consts.items()), key=lambda x: (x[1], x[0]))) for t, (props, consts) in types.items()}


def values_header():
    """Sources/CData/include/PropertyValues.h: the values of each enumerated property as an open C enum with ICU4C's
    numbers (decision 146). Swift imports them as non-frozen enums (Script.greek; a switch needs @unknown default, so
    a value of a later Unicode does not break code), with no symbol in the library: an app pays only for what it uses."""
    out = ["// Generated by `python3 -I -B DataBuild/kind_properties.py swift` from ICU4C's names of the values of the enumerated",
           "// properties (decision 146). Do not edit by hand. Each enum has ICU4C's numbers; a value without a name has no",
           "// constant (the raw value still works).", "", "#pragma once", "#include <stdint.h>"]
    for type_, (props, constants) in sorted(value_types().items()):
        c_name = "icu4s_value_" + swift_name(type_)
        out += ["", "/// The values of %s." % ", ".join(props),
                "typedef enum __attribute__((enum_extensibility(open))) __attribute__((swift_name(\"%s\"))) %s : int32_t {" % (type_, c_name)]
        for constant, value, short, long_value in constants:
            label = long_value if short in ("", long_value) else "%s (%s)" % (long_value, short)
            out.append("    %s_%s __attribute__((swift_name(\"%s\"))) = %d,   // %s" % (c_name, constant, constant, value, label))
        out.append("} %s;" % c_name)
    out += property_enum()
    return "\n".join(out) + "\n"


def property_enum():
    """The properties themselves as an open C enum with ICU4C's UProperty numbers (Property.generalCategory; decision
    151): every property that the names data has, so that PropertyNames and CodePointSet.property are typed."""
    out = ["", "/// The Unicode properties, with ICU4C's numbers (UProperty).",
           "typedef enum __attribute__((enum_extensibility(open))) __attribute__((swift_name(\"Property\"))) icu4s_property : int32_t {"]
    seen = {}
    for line in read_export()["properties/names"][3].split("\n"):
        fields = line.split("\t")
        if len(fields) != 3 or fields[0] != "P":
            continue
        number, parts = int(fields[1]), fields[2].split("|")
        long_name = parts[1] if len(parts) > 1 and parts[1] else parts[0]
        if not parts[0]:
            long_name = "posix_" + long_name   # alnum, blank, graph, print, xdigit: as DataBuild/properties.tsv
        constant = swift_name(long_name)
        assert constant.isalnum() and constant not in seen, (constant, number)
        seen[constant] = number
        label = long_name if parts[0] in ("", long_name) else "%s (%s)" % (long_name, parts[0])
        # Not icu4s_property_<name>: those are the C values of the data (build.py).
        out.append("    icu4s_uproperty_%s __attribute__((swift_name(\"%s\"))) = %d,   // %s" % (constant, constant, number, label))
    out.append("} icu4s_property;")
    return out


def module_swift():
    """Sources/UnicodeProperties/Properties.generated.swift: an accessor for each property, each reading only its own
    data symbol, so that the data tool gives an app only the properties that it calls."""
    rows = property_list()
    out = ["// Generated by `python3 -I -B DataBuild/kind_properties.py swift` from DataBuild/properties.tsv (decision 132). Do",
           "// not edit by hand. Each accessor reads only the data symbol of its property: it is emitted into the app that",
           "// calls it (decision 112), so that the app links only the data of the properties that it uses.", "", "import Core", ""]
    for _, kind, _, _, long_name, _ in rows:
        out.append("extension %s: @unchecked @retroactive Sendable {}" % type_name(long_name))
    groups = [("binary", "BinaryProperty", "CodePointSet", "The binary properties of ICU4C (u_hasBinaryProperty): the code points that have the property."),
              ("int", "EnumeratedProperty", "CodePointMap", "The enumerated properties of ICU4C (u_getIntPropertyValue): the value of each code point, with ICU4C's numbers.")]
    for type_, enum, result, doc in groups:
        out += ["", "/// " + doc, "public enum %s {" % enum]
        for code, kind, t, number, long_name, swift in rows:
            if t != type_:
                continue
            map_ = "CodePointMap(%s.table.table, %s.table.locales, kind: %d, name: \"%s\", property: %d)" % (type_name(long_name), type_name(long_name), code, kind, number)
            if t == "int":
                # A typed map (decision 146): the values of the property as its type.
                result_type = "PropertyMap<%s>" % value_type(kind, long_name)
                body = "PropertyMap(%s)" % map_
            else:
                result_type = result
                body = "%s(%s.table.table, %s.table.locales, kind: %d, name: \"%s\", property: %d)" % (result, type_name(long_name), type_name(long_name), code, kind, number)
            out += ["    /// %s (%s; ICU4C's UProperty %d)." % (long_name, kind.split("/", 1)[1], number),
                    "    public static var %s: %s { @_alwaysEmitIntoClient get { %s } }"
                    % (swift if swift != "default" else "`default`", result_type, body)]
        out.append("}")
    # The types of the values are C enums of Sources/CData/include/PropertyValues.h (decision 146). The other properties
    # are made with init(), as the other modules' types (decisions 112, 151).
    # The character names' init is in the module UnicodeNames (decision 177).
    extra = {r[2]: r for r in rows if r[2] in ("numeric", "scx", "names", "age")}
    # The names' init goes to the module UnicodePropertyNames, the catalog and `all` to UnicodePropertySource (the review
    # of 2026-12-02, item 9): an app that only reads properties carries neither.
    header = lambda what: ["// Generated by `python3 -I -B DataBuild/kind_properties.py swift` from DataBuild/properties.tsv (decision 132). Do",
                           "// not edit by hand. " + what, ""]
    names_out = header("The names' data, read only by an app that calls PropertyNames().") + ["import Core", "import CData"]
    source_out = header("Each kind of property by its code, for the properties of the app's data at run time.") + [
        "import Core", "import CData", "import UnicodeProperties"]
    for type_, result, convenience in [("numeric", "NumericValues", ""), ("scx", "ScriptExtensions", ""), ("names", "PropertyNames", "convenience "), ("age", "CharacterAges", "")]:
        code, kind, _, number, long_name, _ = extra[type_]
        target = names_out if type_ == "names" else out
        target += ["", "extension %s {" % result,
                "    /// The data of the kind %s." % kind,
                "    @_alwaysEmitIntoClient",
                "    public %sinit() { self.init(%s.table.table, %s.table.locales, kind: %d, name: \"%s\") }" % (convenience, type_name(long_name), type_name(long_name), code, kind),
                "}"]
    properties_out, out = out, source_out
    out += ["", "extension PropertySource {",
            "    /// Each kind of property by its code: ICU4C's UProperty, the kind and its type (for the properties of",
            "    /// `shipped`, which the hook of the app's data lists by their codes).",
            "    package static let catalog: [Int: (property: Int, kind: String, type: String)] = ["]
    for code, kind, type_, number, long_name, _ in rows:
        out.append('        %d: (%d, "%s", "%s"),' % (code, number, kind, type_))
    out += ["    ]", "}"]
    out += ["", "extension PropertySource {",
            "    // Decision 177.",
            "    /// Every property of the data but the character names (properties/na, 338 KB: the module UnicodeNames): an",
            "    /// app that calls this ships all of them (about 509 KB).",
            "    public static var all: PropertySource {",
            "        @_alwaysEmitIntoClient get {",
            "            PropertySource(["]
    for code, kind, type_, number, long_name, _ in rows:
        if type_ == "charnames":
            continue
        out.append('                (%d, %d, "%s", "%s", %s.table.table, %s.table.locales),' % (number, code, kind, type_, type_name(long_name), type_name(long_name)))
    out += ["            ])", "        }", "    }", "}"]
    return {"UnicodeProperties/Properties.generated.swift": "\n".join(properties_out) + "\n",
            "UnicodePropertyNames/PropertyNames.generated.swift": "\n".join(names_out) + "\n",
            "UnicodePropertySource/PropertySource.generated.swift": "\n".join(source_out) + "\n"}


def main():
    if sys.argv[1:] == ["swift"]:
        open(os.path.join(HERE, "..", "Sources", "DataKit", "RegistryProperties.swift"), "w").write(registry_swift())
        for path, text in module_swift().items():
            os.makedirs(os.path.dirname(os.path.join(HERE, "..", "Sources", path)), exist_ok=True)
            open(os.path.join(HERE, "..", "Sources", path), "w").write(text)
        open(os.path.join(HERE, "..", "Sources", "CData", "include", "PropertyValues.h"), "w").write(values_header())
        return
    if sys.argv[1:] == ["list"]:
        # The kinds keep their codes; a new kind takes the next code.
        codes = {row[1]: row[0] for row in property_list()} if os.path.exists(LIST) else {}
        print("# The kinds of Unicode properties (decision 132): code, kind, type, ICU4C's UProperty, long name, name in Swift.")
        print("# Made by `python3 -I -B DataBuild/kind_properties.py list` from work/icu-properties/properties.txt.")
        rows = []
        for kind, (type_, number, aliases, _) in read_export().items():
            parts = aliases.split("|")
            long_name = parts[1] if len(parts) > 1 else parts[0]
            if type_ == "binary" and not parts[0]:
                long_name = "posix_" + long_name   # alnum, blank, graph, print, xdigit: ICU4C's POSIX properties
            if kind not in codes:
                codes[kind] = max(list(codes.values()) + [FIRST_CODE - 1]) + 1
            rows.append((codes[kind], kind, type_, number, long_name, swift_name(long_name)))
        for row in sorted(rows):
            print("%d\t%s\t%s\t%d\t%s\t%s" % row)
    elif sys.argv[1:2] == ["sizes"]:
        export = read_export()
        total = 0
        for kind, (type_, _, _, payload) in export.items():
            size = len(value_bytes(type_, payload, kind))
            total += size
            print("%7d  %s" % (size, kind))
        print("%7d  in total" % total)


if __name__ == "__main__":
    main()

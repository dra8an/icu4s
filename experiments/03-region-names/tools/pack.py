"""The pack of experiment 03: its model, its bytes, and the cut.

A pack file holds one table for each kind of data. A table is self-contained: the
same bytes are a part of a pack file, or one C symbol in an app or a library.

Table of the kind "names/regions", format 1. All numbers are little-endian.

    offset  size  field
    0       4     magic "I4SK"
    4       2     format version (1)
    6       2     kind code (1 = names/regions)
    8       4     length of the table in bytes
    12      4     number of locales
    16      4     number of entries
    20      4     offset of the locale records
    24      4     offset of the region codes
    28      4     offset of the text references
    32      4     offset of the text pool
    36      4     length of the text pool
    40      8     reserved (0)

    locale records, sorted by the bytes of the locale identifier, 16 bytes each:
        4  text reference of the identifier (BCP 47, root is "und")
        2  index of the parent locale (0xFFFF for none)
        2  flags. Bit 0: a cut removed a part of the data that this locale had (see experiment 06)
        4  index of the first entry
        4  number of entries
    region codes: one 16 bit code for each entry, sorted inside each locale
        2 letters: (first - 'A') * 26 + (second - 'A')        "DE" -> 82
        3 digits:  676 + the number                           "001" -> 677
    text references: one 32 bit offset into the text pool for each entry
    text pool: each text is a 16 bit length and UTF-8 bytes. Equal texts are stored once.

A locale holds only the names that differ from the names of its parent. A lookup
tries the locale, then its parent, and so on.
"""
import struct

MAGIC_TABLE = b"I4SK"
MAGIC_PACK = b"I4SP"
KIND_CODES = {"names/regions": 1}
KIND_NAMES = {code: name for name, code in KIND_CODES.items()}
NO_PARENT = 0xFFFF
PARTIAL = 1   # a flag of a locale: a cut removed a part of the data that this locale had
HEADER = 48


def region_code(text):
    if len(text) == 2 and text.isalpha() and text.isupper():
        return (ord(text[0]) - 65) * 26 + (ord(text[1]) - 65)
    if len(text) == 3 and text.isdigit():
        return 676 + int(text)
    raise ValueError("not a region code: %r" % text)


def region_text(code):
    if code < 676:
        return chr(65 + code // 26) + chr(65 + code % 26)
    return "%03d" % (code - 676)


class Table:
    """One kind: for each locale, its parent and its own names."""

    def __init__(self, kind):
        self.kind = kind
        self.parents = {}   # locale -> parent locale or None
        self.names = {}     # locale -> {region code text: name}
        self.flags = {}     # locale -> flags, for the locales that have any

    def chain(self, locale):
        while locale is not None:
            yield locale
            locale = self.parents[locale]

    def lookup(self, locale, region):
        for step in self.chain(locale):
            if region in self.names[step]:
                return self.names[step][region], step
        return None, None

    def cut(self, locales):
        """A table with only these locales and the locales that their lookups can reach."""
        keep = set()
        for locale in locales:
            keep.update(self.chain(locale))
        result = Table(self.kind)
        for locale in sorted(keep):
            result.parents[locale] = self.parents[locale]
            result.names[locale] = dict(self.names[locale])
        return result

    def to_bytes(self):
        pool = bytearray()
        placed = {}

        def text_ref(text):
            if text not in placed:
                data = text.encode("utf-8")
                placed[text] = len(pool)
                pool.extend(struct.pack("<H", len(data)) + data)
            return placed[text]

        locales = sorted(self.parents, key=lambda value: value.encode("utf-8"))
        index = {locale: i for i, locale in enumerate(locales)}
        records = bytearray()
        codes = bytearray()
        refs = bytearray()
        count = 0
        # The texts of one locale are next to each other in the pool.
        for locale in locales:
            entries = sorted((region_code(region), name) for region, name in self.names[locale].items())
            parent = self.parents[locale]
            records.extend(struct.pack("<IHHII", text_ref(locale), NO_PARENT if parent is None else index[parent], self.flags.get(locale, 0), count, len(entries)))
            for code, name in entries:
                codes.extend(struct.pack("<H", code))
                refs.extend(struct.pack("<I", text_ref(name)))
            count += len(entries)
        if len(codes) % 4:
            codes.extend(b"\0\0")
        records_at = HEADER
        codes_at = records_at + len(records)
        refs_at = codes_at + len(codes)
        pool_at = refs_at + len(refs)
        total = pool_at + len(pool)
        header = MAGIC_TABLE + struct.pack("<HHIIIIIIII8x", 1, KIND_CODES[self.kind], total, len(locales), count,
                                           records_at, codes_at, refs_at, pool_at, len(pool))
        assert len(header) == HEADER
        return bytes(header + records + codes + refs + pool)

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_TABLE:
            raise ValueError("not a table")
        version, kind, total, locale_count, count, records_at, codes_at, refs_at, pool_at, pool_length = struct.unpack_from("<HHIIIIIIII", data, 4)
        if version != 1 or total != len(data):
            raise ValueError("bad version or length")

        def text(ref):
            (length,) = struct.unpack_from("<H", data, pool_at + ref)
            return data[pool_at + ref + 2:pool_at + ref + 2 + length].decode("utf-8")

        table = Table(KIND_NAMES[kind])
        records = [struct.unpack_from("<IHHII", data, records_at + 16 * i) for i in range(locale_count)]
        identifiers = [text(record[0]) for record in records]
        for identifier, (_, parent, flags, first, entries) in zip(identifiers, records):
            table.parents[identifier] = None if parent == NO_PARENT else identifiers[parent]
            if flags:
                table.flags[identifier] = flags
            table.names[identifier] = {
                region_text(struct.unpack_from("<H", data, codes_at + 2 * i)[0]): text(struct.unpack_from("<I", data, refs_at + 4 * i)[0])
                for i in range(first, first + entries)
            }
        return table

    def stats(self):
        data = self.to_bytes()
        return {"locales": len(self.parents), "entries": sum(len(v) for v in self.names.values()),
                "pool": struct.unpack_from("<I", data, 36)[0], "bytes": len(data)}


def write_pack(tables):
    """A pack file: magic, count, then for each table its length and its bytes."""
    out = bytearray(MAGIC_PACK + struct.pack("<I", len(tables)))
    for table in tables:
        data = table.to_bytes()
        out.extend(struct.pack("<I", len(data)) + data)
    return bytes(out)


def read_pack(data):
    if data[:4] != MAGIC_PACK:
        raise ValueError("not a pack")
    (count,) = struct.unpack_from("<I", data, 4)
    at = 8
    tables = []
    for _ in range(count):
        (length,) = struct.unpack_from("<I", data, at)
        tables.append(Table.from_bytes(data[at + 4:at + 4 + length]))
        at += 4 + length
    return tables

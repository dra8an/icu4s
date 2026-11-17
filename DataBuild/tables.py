"""The data set: one list of locales, shared by a table for each kind.

A data set is what one app, or one shared library, ships: the list of its locales and one
table for each kind. A pack file holds a data set. In an app, the list and each table are
one C symbol each.

Format 3. All numbers are little-endian.

The list of locales (symbol icu4s_locales_v1):

    offset  size  field
    0       4     magic "I4SL"
    4       2     format version (3)
    6       2     reserved (0)
    8       4     length of the list in bytes
    12      4     number of locales
    16      4     stamp: the CRC-32 of the records and the identifiers
    20      4     offset of the records
    24      4     offset of the identifiers
    28      4     length of the identifiers

    records, sorted by the bytes of the locale identifier, 4 bytes each:
        2  offset of the identifier (BCP 47, root is "und")
        2  index of the parent locale (0xFFFF for none)
    identifiers: each is a length of 8 bits and UTF-8 bytes

    A locale is in the list when a table has entries for it, or when it is a helper record: a
    locale with no entries in any table, kept so that a lookup of its identifier starts at the
    right parent, or can say that its data is complete.

A table (one symbol for each kind, for example icu4s_dates_names_v1):

    offset  size  field
    0       4     magic "I4SK"
    4       2     format version (3)
    6       2     kind code (1 = names/regions, 2 = dates/names)
    8       4     length of the table in bytes
    12      4     stamp of the list of locales that the table belongs to
    16      4     number of locales that have entries in this table
    20      4     number of entries
    24      4     offset of the locale indexes
    28      4     offset of the first entries
    32      4     offset of the keys
    36      4     offset of the text references
    40      4     offset of the text pool
    44      4     length of the text pool
    48      4     size of one key in bytes (2 or 4)
    52      4     offset of the section of the kind (0 when the kind has none)
    56      4     length of the section of the kind
    60      4     offset of the "not complete" bits (0 when the table has the full data)

    locale indexes: for each locale with entries, its index in the list (16 bits), sorted
    first entries: for each of those locales, the index of its first entry (32 bits),
        and one more number at the end: the number of entries
    keys: one key for each entry, sorted inside each locale
    text references: one 32 bit offset into the text pool for each entry
    text pool: each text is a 16 bit length and UTF-8 bytes. Equal texts are stored once.
    "not complete" bits: one bit for each locale of the list. The bit is set when a cut
        removed a part of the data that this locale has in this kind.

A locale holds only the entries that differ from what its parent gives for the same key.
A lookup tries the locale, then its parent, and so on. The parents are in the list.

What a kind adds: the meaning of a key, and its section.

names/regions: a key is 16 bits.
        2 letters: (first - 'A') * 26 + (second - 'A')        "DE" -> 82
        3 digits:  676 + the number                           "001" -> 677
    No section.

dates/names: a key is 32 bits: calendar (8 bits), set (8 bits), item (16 bits).
        calendar  the code of the calendar, see CALENDARS
        set       type * 8 + context * 4 + width
                  type: 0 months, 1 days, 2 quarters, 3 eras, 4 day periods
                  context: 0 format, 1 stand-alone
                  width: 0 wide, 1 abbreviated, 2 narrow, 3 short
        item      months: 0 to 12 for the months 1 to 13, 13 for the month 7 of a leap year (Hebrew)
                  days: 0 Sunday to 6 Saturday. quarters: 0 to 3. eras: the number of the era.
                  day periods: 0 am, 1 pm
    Section:
        4  the calendars that the table has in full: bit n is set for the calendar with the code n
        4  number of fallbacks
        fallbacks, sorted, 4 bytes each: 2 bytes "calendar * 256 + set" from, 2 bytes to
    A lookup of (calendar, set, item) in a locale tries the locale and its parents. When none has
    the key, and the set has a fallback, the lookup starts again at the same locale with the
    set of the fallback. This is the rule of CLDR for an alias.
"""
import struct
import zlib

MAGIC_LIST = b"I4SL"
MAGIC_TABLE = b"I4SK"
MAGIC_PACK = b"I4SP"
FORMAT = 3
LIST_HEADER = 32
HEADER = 64
NO_PARENT = 0xFFFF

KIND_CODES = {"names/regions": 1, "dates/names": 2}
KIND_NAMES = {code: name for name, code in KIND_CODES.items()}
KEY_SIZES = {"names/regions": 2, "dates/names": 4}

# The codes of the calendars. A code never changes. A new calendar gets the next number.
CALENDARS = {
    "gregorian": 1, "buddhist": 2, "chinese": 3, "coptic": 4, "dangi": 5, "ethiopic": 6,
    "ethiopic-amete-alem": 7, "generic": 8, "hebrew": 9, "indian": 10, "islamic": 11,
    "islamic-civil": 12, "islamic-rgsa": 13, "islamic-tbla": 14, "islamic-umalqura": 15,
    "iso8601": 16, "japanese": 17, "persian": 18, "roc": 19,
}
CALENDAR_NAMES = {code: name for name, code in CALENDARS.items()}
TYPES = ["months", "days", "quarters", "eras", "dayPeriods"]
CONTEXTS = ["format", "stand-alone"]
WIDTHS = ["wide", "abbreviated", "narrow", "short"]


# ---------------------------------------------------------------- the keys

def region_key(text):
    if len(text) == 2 and text.isalpha() and text.isupper():
        return (ord(text[0]) - 65) * 26 + (ord(text[1]) - 65)
    if len(text) == 3 and text.isdigit():
        return 676 + int(text)
    raise ValueError("not a region code: %r" % text)


def region_text(key):
    if key < 676:
        return chr(65 + key // 26) + chr(65 + key % 26)
    return "%03d" % (key - 676)


def set_id(kind, context, width):
    return TYPES.index(kind) * 8 + CONTEXTS.index(context) * 4 + WIDTHS.index(width)


def set_text(value):
    return "%s/%s/%s" % (TYPES[value // 8], CONTEXTS[value // 4 % 2], WIDTHS[value % 4])


def date_key(calendar, a_set, item):
    return CALENDARS[calendar] << 24 | a_set << 16 | item


def date_group(key):
    """The calendar and the set of a key, as one number: calendar * 256 + set."""
    return key >> 16


def group_text(group):
    return "%s %s" % (CALENDAR_NAMES[group >> 8], set_text(group & 255))


def pad(data):
    while len(data) % 4:
        data.append(0)
    return data


# ---------------------------------------------------------------- the list of locales

class LocaleList:
    """The locales of a data set: each with its parent."""

    def __init__(self, parents=None):
        self.parents = dict(parents or {})   # locale -> parent locale or None

    def chain(self, locale):
        while locale is not None:
            yield locale
            locale = self.parents[locale]

    def start(self, identifier):
        """The locale that a lookup of an identifier starts from, as the Swift component finds it."""
        while identifier not in self.parents:
            if "-" not in identifier:
                return "und"
            identifier = identifier.rsplit("-", 1)[0]
        return identifier

    def order(self):
        return sorted(self.parents, key=lambda value: value.encode("utf-8"))

    def to_bytes(self):
        locales = self.order()
        index = {locale: i for i, locale in enumerate(locales)}
        records, pool = bytearray(), bytearray()
        for locale in locales:
            parent = self.parents[locale]
            records.extend(struct.pack("<HH", len(pool), NO_PARENT if parent is None else index[parent]))
            data = locale.encode("utf-8")
            pool.extend(bytes([len(data)]) + data)
        pad(pool)
        stamp = zlib.crc32(bytes(records + pool))
        header = MAGIC_LIST + struct.pack("<HHIIIIII", FORMAT, 0, LIST_HEADER + len(records) + len(pool), len(locales), stamp,
                                          LIST_HEADER, LIST_HEADER + len(records), len(pool))
        assert len(header) == LIST_HEADER
        return bytes(header + records + pool)

    def stamp(self):
        return struct.unpack_from("<I", self.to_bytes(), 16)[0]

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_LIST:
            raise ValueError("not a list of locales")
        version, _, total, count, stamp, records_at, pool_at, pool_length = struct.unpack_from("<HHIIIIII", data, 4)
        if version != FORMAT or total != len(data) or stamp != zlib.crc32(data[records_at:]):
            raise ValueError("bad version, length or stamp")
        records = [struct.unpack_from("<HH", data, records_at + 4 * i) for i in range(count)]
        identifiers = [data[pool_at + at + 1:pool_at + at + 1 + data[pool_at + at]].decode("utf-8") for at, _ in records]
        return LocaleList({identifier: None if parent == NO_PARENT else identifiers[parent]
                           for identifier, (_, parent) in zip(identifiers, records)})


# ---------------------------------------------------------------- a table

class Table:
    """One kind: for each locale that has any, its own entries."""

    def __init__(self, kind):
        self.kind = kind
        self.entries = {}        # locale -> {key: text}, only for the locales that have entries
        self.partial = set()     # the locales of the list whose data in this kind is not complete
        self.calendars = set()   # dates/names: the calendars that the table has in full
        self.fallbacks = {}      # dates/names: group -> group

    def direct(self, locales, locale, key):
        """The text of a key in a locale or its parents, and the locale that has it."""
        for step in locales.chain(locale):
            if key in self.entries.get(step, ()):
                return self.entries[step][key], step
        return None, None

    def lookup(self, locales, locale, key):
        """The full lookup: for dates/names it follows the fallbacks of the sets."""
        for _ in range(8):
            text, source = self.direct(locales, locale, key)
            if text is not None or self.kind != "dates/names":
                return text, source
            target = self.fallbacks.get(date_group(key))
            if target is None:
                return None, None
            key = target << 16 | key & 0xFFFF
        raise ValueError("the fallbacks of %s do not end" % group_text(date_group(key)))

    def items(self, group):
        """dates/names: the items that a set has. Root has every item of every set, or a fallback to a set that has them."""
        for _ in range(8):
            found = sorted(key & 0xFFFF for key in self.entries.get("und", ()) if date_group(key) == group)
            if found or group not in self.fallbacks:
                return found
            group = self.fallbacks[group]
        return []

    def cut_calendars(self, asked):
        """dates/names: the table with these calendars, and the sets that their fallbacks reach."""
        asked = {CALENDARS[name] for name in asked} & self.calendars
        groups = {calendar << 8 | a_set for calendar in asked for a_set in range(40)}
        reached = set()
        for group in groups:
            while group is not None and group not in reached:
                reached.add(group)
                group = self.fallbacks.get(group)
        result = Table(self.kind)
        result.calendars = asked
        result.fallbacks = {group: target for group, target in self.fallbacks.items() if group in reached}
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items() if date_group(key) in reached}
            if left:
                result.entries[locale] = left
        return result

    def section(self):
        if self.kind != "dates/names":
            return b""
        mask = sum(1 << code for code in self.calendars)
        out = bytearray(struct.pack("<II", mask, len(self.fallbacks)))
        for group, target in sorted(self.fallbacks.items()):
            out.extend(struct.pack("<HH", group, target))
        return bytes(out)

    def to_bytes(self, locales):
        pool = bytearray()
        placed = {}

        def text_ref(text):
            if text not in placed:
                data = text.encode("utf-8")
                placed[text] = len(pool)
                pool.extend(struct.pack("<H", len(data)) + data)
            return placed[text]

        size = KEY_SIZES[self.kind]
        key_format = "<H" if size == 2 else "<I"
        order = locales.order()
        indexes, firsts, keys, refs = bytearray(), bytearray(), bytearray(), bytearray()
        count = with_entries = 0
        # The texts of one locale are next to each other in the pool.
        for index, locale in enumerate(order):
            entries = sorted(self.entries.get(locale, {}).items())
            if not entries:
                continue
            with_entries += 1
            indexes.extend(struct.pack("<H", index))
            firsts.extend(struct.pack("<I", count))
            for key, text in entries:
                keys.extend(struct.pack(key_format, key))
                refs.extend(struct.pack("<I", text_ref(text)))
            count += len(entries)
        if set(self.entries) - set(order):
            raise ValueError("the table has entries for locales that are not in the list: %s" % sorted(set(self.entries) - set(order))[:5])
        firsts.extend(struct.pack("<I", count))
        pad(indexes)
        pad(keys)
        bits = bytearray()
        if self.partial:
            bits = bytearray((len(order) + 7) // 8)
            for index, locale in enumerate(order):
                if locale in self.partial:
                    bits[index // 8] |= 1 << index % 8
            pad(bits)
        section = self.section()
        indexes_at = HEADER
        firsts_at = indexes_at + len(indexes)
        keys_at = firsts_at + len(firsts)
        refs_at = keys_at + len(keys)
        section_at = refs_at + len(refs)
        bits_at = section_at + len(section)
        pool_at = bits_at + len(bits)
        total = pool_at + len(pool)
        header = MAGIC_TABLE + struct.pack("<HHIIIIIIIIIIIIII", FORMAT, KIND_CODES[self.kind], total, locales.stamp(), with_entries, count,
                                           indexes_at, firsts_at, keys_at, refs_at, pool_at, len(pool), size,
                                           section_at if section else 0, len(section), bits_at if bits else 0)
        assert len(header) == HEADER
        return bytes(header + indexes + firsts + keys + refs + section + bits + pool)

    @staticmethod
    def from_bytes(data, locales):
        if data[:4] != MAGIC_TABLE:
            raise ValueError("not a table")
        (version, kind, total, stamp, with_entries, count, indexes_at, firsts_at, keys_at, refs_at, pool_at, pool_length, size,
         section_at, section_length, bits_at) = struct.unpack_from("<HHIIIIIIIIIIIIII", data, 4)
        if version != FORMAT or total != len(data):
            raise ValueError("bad version or length")
        if stamp != locales.stamp():
            raise ValueError("the table belongs to another list of locales")

        def text(ref):
            (length,) = struct.unpack_from("<H", data, pool_at + ref)
            return data[pool_at + ref + 2:pool_at + ref + 2 + length].decode("utf-8")

        table = Table(KIND_NAMES[kind])
        key_format = "<H" if size == 2 else "<I"
        order = locales.order()
        for i in range(with_entries):
            (index,) = struct.unpack_from("<H", data, indexes_at + 2 * i)
            first, end = struct.unpack_from("<II", data, firsts_at + 4 * i)
            table.entries[order[index]] = {
                struct.unpack_from(key_format, data, keys_at + size * e)[0]: text(struct.unpack_from("<I", data, refs_at + 4 * e)[0])
                for e in range(first, end)
            }
        if bits_at:
            table.partial = {locale for index, locale in enumerate(order) if data[bits_at + index // 8] >> index % 8 & 1}
        if section_at:
            mask, fallbacks = struct.unpack_from("<II", data, section_at)
            table.calendars = {code for code in range(32) if mask >> code & 1}
            for i in range(fallbacks):
                group, target = struct.unpack_from("<HH", data, section_at + 8 + 4 * i)
                table.fallbacks[group] = target
        return table

    def stats(self, locales):
        data = self.to_bytes(locales)
        return {"locales": len(self.entries), "entries": sum(len(v) for v in self.entries.values()),
                "pool": struct.unpack_from("<I", data, 44)[0], "bytes": len(data)}


# ---------------------------------------------------------------- the data set

class DataSet:
    """The list of locales and the tables that share it."""

    def __init__(self, locales, tables=None):
        self.locales = locales
        self.tables = dict(tables or {})   # kind -> Table

    def is_complete(self, kind, identifier):
        """What the Swift component reports for a locale identifier."""
        start = self.locales.start(identifier)
        return start == identifier and start not in self.tables[kind].partial

    def cut(self, requests, helpers=True):
        """The data set with only what the requests ask for.

        requests: kind -> {"locales": a list, or None for all; "calendars": a list, or None for all}

        The list of the result has the locales that a table keeps, and helper records. A helper
        record is a locale that no table keeps. It is in the list for one of 2 reasons:

        The right parent. es-AR has the parent es-419. With es-419 in the list and es-AR not, a
        lookup of es-AR by its identifier alone would start at es. The record sends it to es-419.

        Complete. de-DE has no entries of its own. With de in a table, the data of de-DE in that
        table is complete, and the record lets the lookup say so. A locale that has nothing but
        the entries of root gets no record: its lookup says "not complete, the data is from root".

        Each table then has one bit for each locale of the list: the data of the locale in this
        kind is not complete. A lookup of a locale that is not in the list is never complete.

        Returns the data set and the number of helper records.
        """
        full = self.locales
        by_key, kept = {}, {}
        for kind, request in requests.items():
            table = self.tables[kind]
            if request.get("calendars") is not None:
                table = table.cut_calendars(request["calendars"])
            by_key[kind] = table
            if request.get("locales") is None:
                kept[kind] = set(full.parents)
            else:
                kept[kind] = {"und"}
                for locale in request["locales"]:
                    kept[kind].update(full.chain(full.start(locale)))
        core = set().union(*kept.values()) if kept else {"und"}
        members = LocaleList({locale: full.parents[locale] for locale in core})

        def first_core(chain):
            return next(step for step in chain if step in core)

        count = 0
        for locale in sorted(full.parents, key=lambda value: (value.count("-"), value)):
            if locale in core or not helpers:
                continue
            chain = list(full.chain(locale))
            start = members.start(locale)
            wrong_start = first_core(full.chain(start)) != first_core(chain)
            complete = False
            for kind, table in by_key.items():
                named = [step for step in chain if step in table.entries and step != "und"]
                complete = complete or (named and all(step in kept[kind] for step in named))
            if wrong_start or complete:
                # The parent of a helper record: its first parent that the list has.
                members.parents[locale] = next(step for step in chain[1:] if step in members.parents)
                count += 1

        result = DataSet(members)
        for kind, table in by_key.items():
            smaller = Table(kind)
            smaller.calendars = set(table.calendars)
            smaller.fallbacks = dict(table.fallbacks)
            smaller.entries = {locale: dict(entries) for locale, entries in table.entries.items() if locale in kept[kind]}
            smaller.partial = {locale for locale in members.parents
                               if any(step in table.entries and step not in kept[kind] for step in full.chain(locale))}
            result.tables[kind] = smaller
        return result, count

    def to_bytes(self):
        """A pack file: magic, format, the list, then the tables, each with its length."""
        data = self.locales.to_bytes()
        out = bytearray(MAGIC_PACK + struct.pack("<II", FORMAT, len(data)) + data + struct.pack("<I", len(self.tables)))
        for table in sorted(self.tables.values(), key=lambda table: KIND_CODES[table.kind]):   # in the order of the kind codes
            data = table.to_bytes(self.locales)
            out.extend(struct.pack("<I", len(data)) + data)
        return bytes(out)

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_PACK or struct.unpack_from("<I", data, 4)[0] != FORMAT:
            raise ValueError("not a pack of format %d" % FORMAT)
        (length,) = struct.unpack_from("<I", data, 8)
        result = DataSet(LocaleList.from_bytes(data[12:12 + length]))
        at = 12 + length
        (count,) = struct.unpack_from("<I", data, at)
        at += 4
        for _ in range(count):
            (length,) = struct.unpack_from("<I", data, at)
            table = Table.from_bytes(data[at + 4:at + 4 + length], result.locales)
            result.tables[table.kind] = table
            at += 4 + length
        return result

    def through_bytes(self):
        """The data set as an app reads it."""
        return DataSet.from_bytes(self.to_bytes())


def read_pack(path):
    with open(path, "rb") as file:
        return DataSet.from_bytes(file.read())

"""The tables of experiment 07: one layout for every kind of text, and the cut on locales and on keys.

A pack file holds one table for each kind of data. A table is self-contained: the
same bytes are a part of a pack file, or one C symbol in an app or a library.

Table format 2. All numbers are little-endian. This part is the same for every kind.

    offset  size  field
    0       4     magic "I4SK"
    4       2     format version (2)
    6       2     kind code (1 = names/regions, 2 = dates/names)
    8       4     length of the table in bytes
    12      4     number of locales
    16      4     number of entries
    20      4     offset of the locale records
    24      4     offset of the keys
    28      4     offset of the text references
    32      4     offset of the text pool
    36      4     length of the text pool
    40      4     size of one key in bytes (2 or 4)
    44      4     offset of the section of the kind (0 when the kind has none)
    48      4     length of the section of the kind
    52      12    reserved (0)

    locale records, sorted by the bytes of the locale identifier, 16 bytes each:
        4  text reference of the identifier (BCP 47, root is "und")
        2  index of the parent locale (0xFFFF for none)
        2  flags. Bit 0: a cut removed a part of the data that this locale had
        4  index of the first entry
        4  number of entries
    keys: one key for each entry, sorted inside each locale
    text references: one 32 bit offset into the text pool for each entry
    text pool: each text is a 16 bit length and UTF-8 bytes. Equal texts are stored once.

A locale holds only the entries that differ from what its parent gives for the same key.
A lookup tries the locale, then its parent, and so on.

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

MAGIC_TABLE = b"I4SK"
MAGIC_PACK = b"I4SP"
FORMAT = 2
HEADER = 64
NO_PARENT = 0xFFFF
PARTIAL = 1   # a flag of a locale: a cut removed a part of the data that this locale had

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


# ---------------------------------------------------------------- the table

class Table:
    """One kind: for each locale, its parent and its own entries."""

    def __init__(self, kind):
        self.kind = kind
        self.parents = {}     # locale -> parent locale or None
        self.entries = {}     # locale -> {key: text}
        self.flags = {}       # locale -> flags, for the locales that have any
        self.calendars = set()   # dates/names: the calendars that the table has in full
        self.fallbacks = {}      # dates/names: group -> group

    def chain(self, locale):
        while locale is not None:
            yield locale
            locale = self.parents[locale]

    def direct(self, locale, key):
        """The text of a key in a locale or its parents, and the locale that has it."""
        for step in self.chain(locale):
            if key in self.entries[step]:
                return self.entries[step][key], step
        return None, None

    def lookup(self, locale, key):
        """The full lookup: for dates/names it follows the fallbacks of the sets."""
        for _ in range(8):
            text, source = self.direct(locale, key)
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
            found = sorted(key & 0xFFFF for key in self.entries["und"] if date_group(key) == group)
            if found or group not in self.fallbacks:
                return found
            group = self.fallbacks[group]
        return []

    def start(self, identifier):
        """The locale that a lookup of an identifier starts from, as the Swift component finds it."""
        while identifier not in self.parents:
            if "-" not in identifier:
                return "und"
            identifier = identifier.rsplit("-", 1)[0]
        return identifier

    def copy(self):
        result = Table(self.kind)
        result.parents = dict(self.parents)
        result.entries = {locale: dict(entries) for locale, entries in self.entries.items()}
        result.flags = dict(self.flags)
        result.calendars = set(self.calendars)
        result.fallbacks = dict(self.fallbacks)
        return result

    # ------------------------------------------------------------ the cut on keys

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
        result.parents = dict(self.parents)
        result.flags = dict(self.flags)
        result.calendars = asked
        result.fallbacks = {group: target for group, target in self.fallbacks.items() if group in reached}
        result.entries = {locale: {key: text for key, text in entries.items() if date_group(key) in reached}
                          for locale, entries in self.entries.items()}
        return result

    # ------------------------------------------------------------ the cut on locales

    def cut_locales(self, asked, helpers=True):
        """The table with these locales, the locales that their lookups reach, and 2 kinds of helper records.

        A helper record is a locale with no entries of its own, kept so that a lookup of its
        identifier behaves as with the full data, or says that it does not.

        Whole: every locale that gives it entries is in the cut. Example: de-DE has no names of
        its own and the parent de. With de in the cut, de-DE gives the same as with the full data.

        Redirect: a part of its data is cut, and a lookup would start at the wrong locale. Example:
        es-AR has the parent es-419. With es-419 in the cut and es-AR not, a lookup of es-AR by its
        identifier alone would start at es. The record sends it to es-419, and its flag says that
        the data is not complete.

        A locale that has nothing but the entries of root gets no record. In a table where root
        has entries (dates/names), that would be a record for each such locale of CLDR, in every cut.

        Returns the table, the number of whole records, and the number of redirects.
        """
        keep = {"und"}
        for locale in asked:
            keep.update(self.chain(self.start(locale)))
        smaller = Table(self.kind)
        smaller.calendars = set(self.calendars)
        smaller.fallbacks = dict(self.fallbacks)
        for locale in keep:
            smaller.parents[locale] = self.parents[locale]
            smaller.entries[locale] = dict(self.entries[locale])
            if locale in self.flags:
                smaller.flags[locale] = self.flags[locale]
        whole = redirects = 0
        for locale in sorted(self.parents, key=lambda value: (value.count("-"), value)):
            if locale in keep or not helpers:
                continue
            chain = list(self.chain(locale))
            first_kept = next(step for step in chain if step in keep)
            named = [step for step in chain if self.entries[step] and step != "und"]
            wrong_start = smaller.start(locale) != first_kept
            if not named and not wrong_start:
                # CLDR has only the entries of root for this locale, and a lookup by its identifier
                # ends at root: no record. The lookup then says "not complete, the data is from root".
                continue
            if all(step in keep for step in named):
                smaller.parents[locale], smaller.entries[locale] = first_kept, {}
                whole += 1
            elif wrong_start:
                smaller.parents[locale], smaller.entries[locale] = first_kept, {}
                smaller.flags[locale] = PARTIAL
                redirects += 1
        return smaller, whole, redirects

    # ------------------------------------------------------------ the bytes

    def section(self):
        if self.kind != "dates/names":
            return b""
        mask = sum(1 << code for code in self.calendars)
        out = bytearray(struct.pack("<II", mask, len(self.fallbacks)))
        for group, target in sorted(self.fallbacks.items()):
            out.extend(struct.pack("<HH", group, target))
        return bytes(out)

    def to_bytes(self):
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
        locales = sorted(self.parents, key=lambda value: value.encode("utf-8"))
        index = {locale: i for i, locale in enumerate(locales)}
        records = bytearray()
        keys = bytearray()
        refs = bytearray()
        count = 0
        # The texts of one locale are next to each other in the pool.
        for locale in locales:
            entries = sorted(self.entries[locale].items())
            parent = self.parents[locale]
            records.extend(struct.pack("<IHHII", text_ref(locale), NO_PARENT if parent is None else index[parent],
                                       self.flags.get(locale, 0), count, len(entries)))
            for key, text in entries:
                keys.extend(struct.pack(key_format, key))
                refs.extend(struct.pack("<I", text_ref(text)))
            count += len(entries)
        if len(keys) % 4:
            keys.extend(b"\0\0")
        section = self.section()
        records_at = HEADER
        keys_at = records_at + len(records)
        refs_at = keys_at + len(keys)
        section_at = refs_at + len(refs)
        pool_at = section_at + len(section)
        total = pool_at + len(pool)
        header = MAGIC_TABLE + struct.pack("<HHIIIIIIIIIII12x", FORMAT, KIND_CODES[self.kind], total, len(locales), count,
                                           records_at, keys_at, refs_at, pool_at, len(pool), size,
                                           section_at if section else 0, len(section))
        assert len(header) == HEADER
        return bytes(header + records + keys + refs + section + pool)

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_TABLE:
            raise ValueError("not a table")
        (version, kind, total, locale_count, count, records_at, keys_at, refs_at, pool_at, pool_length, size,
         section_at, section_length) = struct.unpack_from("<HHIIIIIIIIIII", data, 4)
        if version != FORMAT or total != len(data):
            raise ValueError("bad version or length")

        def text(ref):
            (length,) = struct.unpack_from("<H", data, pool_at + ref)
            return data[pool_at + ref + 2:pool_at + ref + 2 + length].decode("utf-8")

        table = Table(KIND_NAMES[kind])
        key_format = "<H" if size == 2 else "<I"
        records = [struct.unpack_from("<IHHII", data, records_at + 16 * i) for i in range(locale_count)]
        identifiers = [text(record[0]) for record in records]
        for identifier, (_, parent, flags, first, entries) in zip(identifiers, records):
            table.parents[identifier] = None if parent == NO_PARENT else identifiers[parent]
            if flags:
                table.flags[identifier] = flags
            table.entries[identifier] = {
                struct.unpack_from(key_format, data, keys_at + size * i)[0]: text(struct.unpack_from("<I", data, refs_at + 4 * i)[0])
                for i in range(first, first + entries)
            }
        if section_at:
            mask, fallbacks = struct.unpack_from("<II", data, section_at)
            table.calendars = {code for code in range(32) if mask >> code & 1}
            for i in range(fallbacks):
                group, target = struct.unpack_from("<HH", data, section_at + 8 + 4 * i)
                table.fallbacks[group] = target
        return table

    def stats(self):
        data = self.to_bytes()
        return {"locales": len(self.parents), "entries": sum(len(v) for v in self.entries.values()),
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

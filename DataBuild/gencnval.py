"""A port of ICU4C's gencnval (tools/gencnval/gencnval.c): ICU4C's list of converter names (data/mappings/convrtrs.txt)
to its alias table, the bytes of cnvalias.icu after the data header (format "CvAl" 3.0.1).

    python3 gencnval.py <convrtrs.txt> <out>

The table has, for each converter, its names in each standard (UTR22, IBM, WINDOWS, JAVA, IANA, MIME, ...), the
preferred name of each standard first, and a sorted list of all names with the converter that each name opens.
The library reads it as ICU4C's ucnv_io.cpp does.
"""
import functools
import struct
import sys

ALL_TAG, EMPTY_TAG = 1, 0
RESERVED_TAGS = 2
AMBIGUOUS_BIT, OPTION_BIT = 0x8000, 0x4000


def strip_for_compare(name):
    """ucnv_io_stripASCIIForCompare: letters in small letters and digits; no zero before another digit at the start
    of a number."""
    out, after_digit = bytearray(), False
    for index, c in enumerate(name):
        if 0x41 <= c <= 0x5A or 0x61 <= c <= 0x7A:
            out.append(c | 0x20)
            after_digit = False
        elif c == 0x30:
            if not after_digit and index + 1 < len(name) and 0x30 <= name[index + 1] <= 0x39:
                continue
            out.append(c)
        elif 0x31 <= c <= 0x39:
            out.append(c)
            after_digit = True
        else:
            after_digit = False
    return bytes(out)


def compare_names(a, b):
    """ucnv_compareNames."""
    a, b = strip_for_compare(a), strip_for_compare(b)
    return (a > b) - (a < b)


def is_space(c):
    return c in b" \t\n\v\f\r"


class Block:
    """A store of strings, each with a NUL and padded to 16 bits; a string is known by its offset / 2."""

    def __init__(self):
        self.store = bytearray()

    def add(self, s):
        index = len(self.store) // 2
        self.store += s + b"\0"
        if len(s) % 2 == 0:
            self.store += b"\0"
        return index

    def get(self, index):
        start = 2 * index
        return bytes(self.store[start:self.store.index(0, start)])


class AliasTable:
    def __init__(self):
        self.strings = Block()
        self.tag_block = Block()
        self.tags = []          # per tag: the index of its name, and per converter: a list of alias indexes or None
        self.converters = []    # the index of each converter's name
        self.known = []         # every alias as listed, by index
        self.standard_tags_used = False
        self.tag_number(b"")
        self.tag_number(b"ALL")
        self.strings.add(b"")

    def new_tag(self, index):
        self.tags.append({"tag": index, "lists": {}})

    def tag_number(self, tag):
        """getTagNumber."""
        if tag.endswith(b"*"):
            tag = tag[:-1]
        for number, entry in enumerate(self.tags):
            if self.tag_block.get(entry["tag"]).lower() == tag.lower():
                return number
        if self.standard_tags_used:
            raise ValueError("tag %r is not declared at the start of the alias table" % tag)
        self.new_tag(self.tag_block.add(tag))
        return len(self.tags) - 1

    def add_standards(self, line):
        """addOfficialTaggedStandards."""
        start = line.index(b"{") + 1
        end = line.index(b"}", start)
        for tag in line[start:end].replace(b"\t", b" ").split(b" "):
            if tag:
                self.new_tag(self.tag_block.add(tag))

    def add_converter(self, name_index):
        name = self.strings.get(name_index)
        for other in self.converters:
            if compare_names(name, self.strings.get(other)) == 0:
                raise ValueError("duplicate converter name %r" % name)
        self.converters.append(name_index)
        return len(self.converters) - 1

    def add_alias(self, alias, standard, converter, default):
        """addAlias: a list starts with a place for the default name (0: none)."""
        lists = self.tags[standard]["lists"]
        if converter not in lists:
            lists[converter] = [0]
        if default:
            if lists[converter][0] != 0:
                raise ValueError("two default names for one standard and converter")
            lists[converter][0] = alias
        else:
            lists[converter].append(alias)

    def parse_line(self, line):
        """parseLine."""
        if not line:
            return
        pos = 0
        while pos < len(line) and not is_space(line[pos]):
            pos += 1
        converter_name = self.strings.add(line[:pos])
        cnv = self.add_converter(converter_name)
        pos = 0
        while True:
            while pos < len(line) and is_space(line[pos]):
                pos += 1
            if pos >= len(line):
                break
            start = pos
            while pos < len(line) and line[pos] != 0x7B and not is_space(line[pos]):
                pos += 1
            if start == 0:
                alias = converter_name
                self.add_alias(alias, ALL_TAG, cnv, True)
            else:
                alias = self.strings.add(line[start:pos])
                self.add_alias(alias, ALL_TAG, cnv, False)
            self.known.append(alias)
            while pos < len(line) and is_space(line[pos]):
                pos += 1
            if pos < len(line) and line[pos] == 0x7B:
                pos += 1
                while True:
                    start = pos
                    while pos < len(line) and line[pos] != 0x7D and not is_space(line[pos]):
                        pos += 1
                    if start != pos:
                        self.add_alias(alias, self.tag_number(line[start:pos]), cnv, line[pos - 1] == 0x2A)
                    while pos < len(line) and is_space(line[pos]):
                        pos += 1
                    if not (pos < len(line) and line[pos] != 0x7D):
                        break
                if pos < len(line) and line[pos] == 0x7D:
                    pos += 1
                else:
                    raise ValueError("unterminated tag list")
            else:
                empty = self.tags[EMPTY_TAG]["lists"].get(cnv)
                self.add_alias(alias, EMPTY_TAG, cnv, empty is None)

    def parse_file(self, text):
        """parseFile, with chomp: a line that starts with white space continues the one before it."""
        def chomp(raw):
            for stop in (b"\r", b"\n", b"#"):
                if stop in raw:
                    raw = raw[:raw.index(stop)]
            last = 0
            for i, c in enumerate(raw):
                if not is_space(c):
                    last = i
            return raw[:last + 1] if last > 0 else raw

        def process(line):
            if is_space(line[0]):
                raise ValueError("an alias cannot start with a space")
            if line[0] == 0x7B:
                self.add_standards(line)
                self.standard_tags_used = True
            elif self.standard_tags_used:
                self.parse_line(line)
            else:
                raise ValueError("the alias table must start with the list of standards")

        line = b""
        for raw in text.split(b"\n"):
            last = chomp(raw + b"\n")
            if not line or (last and is_space(last[0])):
                line += last
            else:
                process(line)
                line = last
        if line:
            process(line)

    def resolve(self, alias):
        """resolveAliasToConverter: the first standard (in their order) and converter that list the alias."""
        for tag in list(range(RESERVED_TAGS, len(self.tags))) + [EMPTY_TAG]:
            lists = self.tags[tag]["lists"]
            for cnv in range(len(self.converters)):
                if alias in lists.get(cnv, []):
                    return tag, cnv
        raise ValueError("alias not found")

    def write(self):
        alias_offset = len(self.tag_block.store) // 2
        strings = self.strings

        def compare(a, b):
            result = compare_names(strings.get(a), strings.get(b))
            return result if result else len(strings.get(a)) - len(strings.get(b))
        known = sorted(self.known, key=functools.cmp_to_key(compare))

        # resolveAliases: one entry per name that compares equal, with the converter of the standard listed first.
        unique, to_converter = [], []
        last_name, old_tag, old_cnv = None, 0, 0
        for number, alias in enumerate(known):
            tag, cnv = self.resolve(alias)
            name = strings.get(alias)
            if number > 0 and compare_names(last_name, name) == 0:
                if (tag < old_tag and tag >= RESERVED_TAGS) or old_tag == 0:
                    old_tag = tag
                    to_converter[-1] = cnv
                    unique[-1] = alias + alias_offset
                if old_cnv != cnv:
                    to_converter[-1] |= AMBIGUOUS_BIT
            else:
                to_converter.append(cnv)
                old_cnv = cnv
                unique.append(alias + alias_offset)
                last_name = name
                old_tag = tag
            if number > 0 and b"," in strings.get(self.converters[cnv]):
                to_converter[-1] |= OPTION_BIT

        # The lists of names: per standard and converter, its count and its names (1-based offsets).
        count = len(self.converters)
        array = [0] * (len(self.tags) * count)
        lists = []
        for tag in range(len(self.tags)):
            for cnv in range(count):
                names = self.tags[tag]["lists"].get(cnv)
                if names:
                    lists.append(len(names))
                    array[tag * count + cnv] = len(lists)
                    lists += [name + alias_offset if name else 0 for name in names]

        tag_store, string_store = bytes(self.tag_block.store), bytes(strings.store)
        out = bytearray()
        sizes = [count, len(self.tags), len(unique), len(unique), len(self.tags) * count, len(lists) + 1, 2,
                 (len(tag_store) + len(string_store)) // 2, (len(tag_store) + len(string_store)) // 2]
        out += struct.pack("<10I", 9, *sizes)
        out += struct.pack("<%dH" % count, *[c + alias_offset for c in self.converters])
        out += struct.pack("<%dH" % len(self.tags), *([t["tag"] for t in self.tags[RESERVED_TAGS:]] + [self.tags[EMPTY_TAG]["tag"], self.tags[ALL_TAG]["tag"]]))
        out += struct.pack("<%dH" % len(unique), *unique)
        out += struct.pack("<%dH" % len(unique), *to_converter)
        out += struct.pack("<%dH" % (len(array)), *(array[2 * count:] + array[:2 * count]))
        out += struct.pack("<H", 0xDEAD)
        out += struct.pack("<%dH" % len(lists), *lists)
        out += struct.pack("<2H", 1, 1)
        out += tag_store + string_store
        out += normalized(tag_store) + normalized(string_store)
        return bytes(out)


def normalized(block):
    """createNormalizedAliasStrings: each string of the block stripped for comparison, in the same place."""
    out = bytearray(block)
    at = 0
    while at < len(block):
        length = block.index(0, at) - at
        if length > 0:
            stripped = strip_for_compare(block[at:at + length])
            out[at:at + len(stripped) + 1] = stripped + b"\0"
            if stripped:
                out[at + len(stripped):at + length + 1] = b"\0" * (length + 1 - len(stripped))
        at += length + 1
    return bytes(out)


def create_alias_table(path):
    table = AliasTable()
    table.parse_file(open(path, "rb").read())
    return table.write()


if __name__ == "__main__":
    open(sys.argv[2], "wb").write(create_alias_table(sys.argv[1]))

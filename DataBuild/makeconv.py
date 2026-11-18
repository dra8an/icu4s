"""The tables of a converter with a mapping table, from ICU4C's mapping files (data/mappings/*.ucm).

A port of ICU4C's makeconv (tools/makeconv/makeconv.cpp, genmbcs.cpp, gencnvex.c and tools/toolutil/ucm.cpp,
ucmstate.cpp), for the same bytes as the .cnv files that ICU4C builds: the static data of the converter
(UConverterStaticData, 100 bytes), the MBCS tables (state table, toUnicode fallbacks and code units, the 3 stages
of the fromUnicode trie) and the extension tables. Verification/converters_icu_data.py compares them with ICU4C's
.cnv files.

The function names and the order of the steps are those of ICU4C, so that the two can be read side by side.
makeconv is run by ICU4C's data build without --small, so the code for --small is left out.
"""
import os
import struct

# Converter types (UConverterType) and platforms.
UCNV_UNSUPPORTED, UCNV_SBCS, UCNV_DBCS, UCNV_MBCS, UCNV_EBCDIC_STATEFUL = -1, 0, 1, 2, 9
UCNV_IBM = 0
UCNV_HAS_SUPPLEMENTARY, UCNV_HAS_SURROGATES = 1, 2
UCNV_EXT_MAX_UCHARS, UCNV_EXT_MAX_BYTES = 19, 0x1f

# MBCS state table entries and actions (ucnvmbcs.h).
VALID_DIRECT_16, VALID_DIRECT_20, FALLBACK_DIRECT_16, FALLBACK_DIRECT_20, VALID_16, VALID_16_PAIR, UNASSIGNED, ILLEGAL, CHANGE_ONLY = range(9)
FLAG_DIRECT, FLAG_SURROGATES, FLAG_READY = 1, 2, 16
OUTPUT_1, OUTPUT_2, OUTPUT_3, OUTPUT_4, OUTPUT_3_EUC, OUTPUT_4_EUC, OUTPUT_2_SISO, OUTPUT_EXT_ONLY = 0, 1, 2, 3, 8, 9, 12, 14

# The fromUnicode trie (genmbcs.h).
STAGE_2_SHIFT, STAGE_2_BLOCK_SIZE, STAGE_2_BLOCK_SIZE_SHIFT, STAGE_2_BLOCK_MASK = 4, 0x40, 6, 0x3f
STAGE_1_SHIFT, STAGE_1_SIZE, STAGE_2_SIZE = 10, 0x440, 0xfbc0
STAGE_2_FIRST_ASSIGNED = STAGE_2_BLOCK_SIZE
STAGE_3_BLOCK_SIZE, STAGE_3_BLOCK_MASK, STAGE_3_GRANULARITY = 16, 0xf, 16
STAGE_3_SBCS_SIZE, STAGE_3_MBCS_SIZE = 0x10000, 0x10000 * 16
SBCS_UTF8_MAX, MBCS_UTF8_MAX, UTF8_STAGE_SHIFT = 0x1fff, 0xd7ff, 6
UTF8_STAGE_3_BLOCK_SIZE, UTF8_STAGE_3_BLOCK_MASK = 0x40, 0x3f
UTF8_STAGE_3_BLOCKS = UTF8_STAGE_3_BLOCK_SIZE // STAGE_3_BLOCK_SIZE
FROM_U_EXT_FLAG = 0x10
MOVE_TO_EXT, REMOVE_MAPPING = 1, 2
FLAGS_INITIAL, FLAGS_EXPLICIT, FLAGS_IMPLICIT, FLAGS_MIXED = 0, 1, 2, 3


class TableError(Exception):
    pass


def final(state, action, value):
    return 0x80000000 | (state << 24) | (action << 20) | value


def is_final(entry):
    return entry & 0x80000000 != 0


def set_state(entry, state):
    return (entry & 0x80ffffff) | (state << 24)


def final_state(entry):
    return (entry >> 24) & 0x7f


def final_action(entry):
    return (entry >> 20) & 0xf


def set_action(entry, action):
    return (entry & 0xff0fffff) | (action << 20)


def set_value(entry, value):
    return (entry & 0xfff00000) | value


def set_action_value(entry, action, value):
    return (entry & 0xff000000) | (action << 20) | value


def is_private_use(c):
    return 0 <= c - 0xe000 < 0x1900 or 0 <= c - 0xf0000 < 0x20000


# ucmstate.cpp ------------------------------------------------------------------------------------------------


class States:
    def __init__(self):
        self.table = []          # rows of 256 entries (unsigned 32 bits)
        self.flags = [FLAG_DIRECT]
        self.offset_sum = []
        self.conversion_type = UCNV_UNSUPPORTED
        self.output_type = -1
        self.min_char_length = self.max_char_length = 1
        self.count_to_u_code_units = 0

    @property
    def count(self):
        return len(self.table)

    def add_state(self, text):
        """ucm_addState: a row of the state table from its text ("0-3f:3, 40:2, 41-fe:1, ff:3")."""
        if len(self.table) == 128:
            raise TableError("too many states")
        flags = self.flags[len(self.table)] if len(self.table) < len(self.flags) else 0
        row = [final(0, ILLEGAL, 0xffff)] * 256
        s = text.strip()
        if s.startswith("initial"):
            flags = FLAG_DIRECT
            s = s[7:].strip()
            assert s.startswith(",")
            s = s[1:]
        elif flags == 0 and s.startswith("surrogates"):
            flags = FLAG_SURROGATES
            s = s[10:].strip()
            assert s.startswith(",")
            s = s[1:]
        elif s == "":
            self._set_row(row, flags)
            return
        for part in s.split(","):
            part = part.strip()
            # range [':' next] ['.' action]
            index = 0
            while index < len(part) and part[index] in "0123456789abcdefABCDEF":
                index += 1
            start = int(part[:index], 16)
            rest = part[index:].strip()
            end = start
            if rest.startswith("-"):
                rest = rest[1:].strip()
                index = 0
                while index < len(rest) and rest[index] in "0123456789abcdefABCDEF":
                    index += 1
                end = int(rest[:index], 16)
                rest = rest[index:].strip()
            if not rest.startswith(":") and not rest.startswith("."):
                entry = final(0, VALID_16, 0)
            else:
                entry = 0
                if rest.startswith(":"):
                    rest = rest[1:].strip()
                    index = 0
                    while index < len(rest) and rest[index] in "0123456789abcdefABCDEF":
                        index += 1
                    if index:
                        entry = set_state(entry, int(rest[:index], 16))
                        rest = rest[index:].strip()
                if rest.startswith("."):
                    entry |= 0x80000000
                    rest = rest[1:].strip()
                    if rest.startswith("u"):
                        entry = set_action_value(entry, UNASSIGNED, 0xfffe)
                    elif rest.startswith("p"):
                        entry = set_action(entry, VALID_16_PAIR if flags != FLAG_DIRECT else VALID_16)
                    elif rest.startswith("s"):
                        entry = set_action(entry, CHANGE_ONLY)
                    elif rest.startswith("i"):
                        entry = set_action_value(entry, ILLEGAL, 0xffff)
                    else:
                        entry = set_action(entry, VALID_16)
            if is_final(entry) and final_action(entry) == VALID_16:
                if flags == FLAG_DIRECT:
                    entry = set_action_value(entry, VALID_DIRECT_16, 0xfffe)
                elif flags == FLAG_SURROGATES:
                    entry = set_action_value(entry, VALID_16_PAIR, 0)
            for i in range(start, end + 1):
                row[i] = entry
        self._set_row(row, flags)

    def _set_row(self, row, flags):
        index = len(self.table)
        self.table.append(row)
        if index < len(self.flags):
            self.flags[index] = flags
        else:
            self.flags.append(flags)
        self.offset_sum.append(0)

    def sum_up(self):
        """sumUpStates: the offsets of the toUnicode code units."""
        all_ready = False
        count = self.count
        while not all_ready and count >= 0:
            all_ready = True
            for state in range(self.count - 1, -1, -1):
                if self.flags[state] & FLAG_READY:
                    continue
                all_ready = False
                row = self.table[state]
                total = 0
                for cell in range(256):
                    entry = row[cell]
                    if is_final(entry):
                        action = final_action(entry)
                        if action == VALID_16:
                            row[cell] = set_value(entry, total)
                            total += 1
                        elif action == VALID_16_PAIR:
                            row[cell] = set_value(entry, total)
                            total += 2
                for cell in range(256):
                    entry = row[cell]
                    if not is_final(entry):
                        next_state = entry >> 24
                        if self.flags[next_state] & FLAG_READY:
                            row[cell] = (entry & 0xff000000) | total
                            total += self.offset_sum[next_state]
                        else:
                            total = -1
                            break
                if total != -1:
                    self.offset_sum[state] = total
                    self.flags[state] |= FLAG_READY
            count -= 1
        if not all_ready:
            raise TableError("the state table has a loop of states with no end")
        total = self.offset_sum[0]
        for state in range(1, self.count):
            if self.flags[state] & 0xf == FLAG_DIRECT:
                before = total
                total += self.offset_sum[state]
                row = self.table[state]
                for cell in range(256):
                    if not is_final(row[cell]):
                        row[cell] += before
        self.count_to_u_code_units = (total + 1) & ~1
        return self.count_to_u_code_units

    def process(self, ignore_siso_check):
        """ucm_processStates."""
        if self.conversion_type == UCNV_UNSUPPORTED:
            raise TableError("no <uconv_class>")
        if self.count == 0:
            if self.conversion_type == UCNV_SBCS:
                assert self.max_char_length == 1
                self.conversion_type = UCNV_MBCS
                self.add_state("0-ff")
            elif self.conversion_type == UCNV_EBCDIC_STATEFUL:
                assert self.min_char_length == 1 and self.max_char_length == 2
                self.conversion_type = UCNV_MBCS
                for text in ("0-ff, e:1.s, f:0.s", "initial, 0-3f:4, e:1.s, f:0.s, 40:3, 41-fe:2, ff:4", "0-40:1.i, 41-fe:1., ff:1.i",
                             "0-ff:1.i, 40:1.", "0-ff:1.i"):
                    self.add_state(text)
            elif self.conversion_type == UCNV_DBCS:
                assert self.min_char_length == 2 and self.max_char_length == 2
                self.conversion_type = UCNV_MBCS
                for text in ("0-3f:3, 40:2, 41-fe:1, ff:3", "41-fe", "40", ""):
                    self.add_state(text)
            else:
                raise TableError("MBCS with no state table")
        if self.max_char_length < self.min_char_length:
            raise TableError("max < min char length")
        count = sum(1 for state in range(self.count) if self.flags[state] & 0xf != FLAG_DIRECT)
        if self.max_char_length > count + 1:
            raise TableError("max char length too large for the state table")
        for state in range(self.count - 1, -1, -1):
            for entry in self.table[state]:
                next_state = (entry >> 24) & 0x7f
                if next_state >= self.count:
                    raise TableError("a next state that is not there")
                if is_final(entry) and self.flags[next_state] & 0xf != FLAG_DIRECT:
                    raise TableError("a final entry to a state that is not an initial state")
                if not is_final(entry) and self.flags[next_state] & 0xf == FLAG_DIRECT:
                    raise TableError("a transition to an initial state")
        if self.count >= 2 and self.flags[1] & 0xf == FLAG_DIRECT:
            if self.max_char_length != 2 or self.count < 3:
                raise TableError("SI/SO table")
            if ignore_siso_check or (
                    self.table[0][0xe] == final(1, CHANGE_ONLY, 0) and self.table[0][0xf] == final(0, CHANGE_ONLY, 0)
                    and self.table[1][0xe] == final(1, CHANGE_ONLY, 0) and self.table[1][0xf] == final(0, CHANGE_ONLY, 0)):
                self.output_type = OUTPUT_2_SISO
            else:
                raise TableError("SI/SO in the wrong places")
            state = 2
        else:
            state = 1
        while state < self.count:
            if self.flags[state] & 0xf == FLAG_DIRECT:
                raise TableError("an unexpected initial state")
            state += 1
        self.sum_up()

    def count_chars(self, data):
        """ucm_countChars: the number of characters in bytes; -1 when they are not valid."""
        offset = count = state = 0
        if self.count == 0:
            return -1
        if len(data) == 2 and self.output_type == OUTPUT_2_SISO:
            state = 1
        for byte in data:
            entry = self.table[state][byte]
            if not is_final(entry):
                state = entry >> 24
                offset += entry & 0xffffff
            else:
                action = final_action(entry)
                if action in (ILLEGAL, CHANGE_ONLY) or action > CHANGE_ONLY:
                    return -1
                count += 1
                state = final_state(entry)
                offset = 0
        if offset != 0:
            return -1
        if count > 1 and self.output_type == OUTPUT_2_SISO and len(data) != 2 * count:
            return -1
        return count


def find_fallback(fallbacks, offset):
    for index, fallback in enumerate(fallbacks):
        if fallback[0] == offset:
            return index
    return -1


def compact_to_unicode_2(states, data):
    """compactToUnicode2: lead bytes whose trail bytes are all unassigned go to a new state of their own."""
    units, fallbacks = data.unicode_code_units, data.to_u_fallbacks
    lead_state = 1 if states.output_type == OUTPUT_2_SISO else 0
    count = [0] * 256
    for entry in states.table[lead_state]:
        if not is_final(entry):
            count[entry >> 24] += 1
    trail_state = 0
    for i in range(1, states.count):
        if count[i] > count[trail_state]:
            trail_state = i
    count = [0] * 256
    savings = 0
    for i in range(256):
        entry = states.table[lead_state][i]
        if not is_final(entry) and entry >> 24 == trail_state:
            offset = entry & 0xffffff
            j = 0
            while j < 256:
                entry = states.table[trail_state][j]
                action = final_action(entry)
                if action == VALID_16:
                    at = offset + (entry & 0xffff)
                    if units[at] == 0xfffe and find_fallback(fallbacks, at) < 0:
                        count[i] += 1
                    else:
                        j = 999
                        break
                elif action == VALID_16_PAIR:
                    at = offset + (entry & 0xffff)
                    if units[at] == 0xfffe:
                        count[i] += 2
                    else:
                        j = 999
                        break
                j += 1
            if j == 256:
                savings += count[i]
            else:
                count[i] = 0
    savings = savings * 2 - 1024
    if savings <= 0 or states.count >= 128:
        return
    old_table = [list(row) for row in states.table]
    new_state = states.count
    states.table.append([0] * 256)
    states.offset_sum.append(0)
    if new_state < len(states.flags):
        states.flags[new_state] = 0
    else:
        states.flags.append(0)
    for i in range(256):
        entry = states.table[trail_state][i]
        if final_action(entry) in (VALID_16, VALID_16_PAIR) and is_final(entry):
            states.table[new_state][i] = set_action_value(entry, UNASSIGNED, 0xfffe)
        else:
            states.table[new_state][i] = entry
    for i in range(256):
        if count[i] > 0:
            states.table[lead_state][i] = set_state(states.table[lead_state][i], new_state)
    for i in range(states.count):
        states.flags[i] &= ~FLAG_READY
    total = states.sum_up()
    old_units = units
    if total == 0:
        data.unicode_code_units = []
        return
    new_units = [0xfffe] * total
    for lead in range(states.count):
        if states.flags[lead] & 0xf != FLAG_DIRECT:
            continue
        for i in range(256):
            entry = states.table[lead][i]
            if is_final(entry):
                continue
            trail = entry >> 24
            if trail == new_state:
                continue
            trail_offset = entry & 0xffffff
            old_trail_offset = old_table[lead][i] & 0xffffff
            for j in range(256):
                entry = states.table[trail][j]
                if not is_final(entry):
                    continue
                action = final_action(entry)
                if action == VALID_16:
                    offset = trail_offset + (entry & 0xffff)
                    old_offset = old_trail_offset + (old_table[trail][j] & 0xffff)
                    unit = new_units[offset] = old_units[old_offset]
                    if unit == 0xfffe:
                        fallback = find_fallback(fallbacks, old_offset)
                        if fallback >= 0:
                            fallbacks[fallback][0] = 0x80000000 | offset
                elif action == VALID_16_PAIR:
                    offset = trail_offset + (entry & 0xffff)
                    old_offset = old_trail_offset + (old_table[trail][j] & 0xffff)
                    new_units[offset] = old_units[old_offset]
                    new_units[offset + 1] = old_units[old_offset + 1]
    for fallback in fallbacks:
        fallback[0] &= 0x7fffffff
    data.unicode_code_units = new_units


def optimize_states(states, data):
    """ucm_optimizeStates."""
    for row in states.table:
        for cell in range(256):
            entry = row[cell]
            if set_state(entry, 0) == final(0, VALID_DIRECT_16, 0xfffe):
                row[cell] = set_action(entry, UNASSIGNED)
    if states.max_char_length == 2:
        compact_to_unicode_2(states, data)
    data.to_u_fallbacks.sort(key=lambda fallback: fallback[0])


# ucm.cpp -----------------------------------------------------------------------------------------------------


class Mapping:
    __slots__ = ("u", "b", "f", "move", "units")

    def __init__(self, u, b, f):
        self.u, self.b, self.f, self.move, self.units = u, b, f, 0, None


def unicode_key(m):
    return m.u


def compare_unicode(l, r):
    if l.u < r.u:
        return -1
    return 1 if l.u > r.u else 0


def compare_bytes(l, r, lexical):
    if lexical:
        return -1 if l.b < r.b else 1 if l.b > r.b else 0
    if len(l.b) != len(r.b):
        return len(l.b) - len(r.b)
    return -1 if l.b < r.b else 1 if l.b > r.b else 0


class Table:
    def __init__(self):
        self.mappings = []
        self.unicode_mask = 0
        self.flags_type = FLAGS_INITIAL
        self.sorted = False
        self.reverse = []

    def add(self, m):
        """ucm_addMapping."""
        for c in m.u:
            if c >= 0x10000:
                self.unicode_mask |= UCNV_HAS_SUPPLEMENTARY
            elif 0xd800 <= c <= 0xdfff:
                self.unicode_mask |= UCNV_HAS_SURROGATES
        self.flags_type |= FLAGS_IMPLICIT if m.f < 0 else FLAGS_EXPLICIT
        self.mappings.append(Mapping(m.u, m.b, m.f))
        self.sorted = False

    def sort(self):
        """ucm_sortTable: by Unicode first (the mappings), by bytes first (the reverse map)."""
        if self.sorted:
            return
        self.mappings.sort(key=lambda m: (m.u, len(m.b), m.b, m.f))
        mappings = self.mappings
        self.reverse = sorted(range(len(mappings)), key=lambda i: (mappings[i].b, mappings[i].u, mappings[i].f))
        self.sorted = True

    def move_mappings(self, ext):
        """ucm_moveMappings: as ICU4C, the last mapping takes the place of one that leaves."""
        mappings = self.mappings
        index, limit = 0, len(mappings)
        while index < limit:
            m = mappings[index]
            if m.move:
                flag, m.move = m.move, 0
                if ext is not None and flag & MOVE_TO_EXT:
                    ext.add(m)
                if index < limit - 1:
                    mappings[index] = mappings[limit - 1]
                limit -= 1
                del mappings[limit]
                self.sorted = False
            else:
                index += 1


def check_base_ext_unicode(base, ext, move_to_ext, intersect_base):
    result = 0
    b = e = 0
    bm, em = base.mappings, ext.mappings
    while True:
        while b < len(bm) and not (0 <= bm[b].f <= 2 or bm[b].f == 4):
            b += 1
        if b == len(bm):
            return result
        while e < len(em) and not (0 <= em[e].f <= 2 or em[e].f == 4):
            e += 1
        if e == len(em):
            return result
        mb, me = bm[b], em[e]
        cmp = compare_unicode(mb, me)
        if cmp < 0:
            if intersect_base and (intersect_base != 2 or len(mb.b) > 1):
                mb.move |= MOVE_TO_EXT
                result |= 1
            elif len(mb.u) < len(me.u) and me.u[:len(mb.u)] == mb.u:
                if move_to_ext:
                    mb.move |= MOVE_TO_EXT
                    result |= 1
                else:
                    result |= 2
            b += 1
        elif cmp == 0:
            if mb.f == me.f and mb.b == me.b:
                me.move |= REMOVE_MAPPING
                result |= 1
            elif intersect_base:
                mb.move |= MOVE_TO_EXT
                result |= 1
            else:
                result |= 2
            b += 1
        else:
            e += 1


def check_base_ext_bytes(states, base, ext, move_to_ext, intersect_base):
    result = 0
    b = e = 0
    is_siso = states.output_type == OUTPUT_2_SISO
    while True:
        while True:
            if b == len(base.reverse):
                return result
            mb = base.mappings[base.reverse[b]]
            if intersect_base == 2 and len(mb.b) == 1:
                b += 1
                continue
            if mb.f in (0, 3):
                break
            b += 1
        while True:
            if e == len(ext.reverse):
                return result
            me = ext.mappings[ext.reverse[e]]
            if me.f in (0, 3):
                break
            e += 1
        cmp = compare_bytes(mb, me, True)
        if cmp < 0:
            if intersect_base:
                mb.move |= MOVE_TO_EXT
                result |= 1
            elif len(mb.b) < len(me.b) and (not is_siso or len(mb.b) > 1) and me.b[:len(mb.b)] == mb.b:
                if move_to_ext:
                    mb.move |= MOVE_TO_EXT
                    result |= 1
                else:
                    result |= 2
            b += 1
        elif cmp == 0:
            if mb.f == me.f and mb.u == me.u:
                me.move |= REMOVE_MAPPING
                result |= 1
            elif intersect_base:
                mb.move |= MOVE_TO_EXT
                result |= 1
            else:
                result |= 2
            b += 1
        else:
            e += 1


def check_base_ext(states, base, ext, move_target, intersect_base):
    """ucm_checkBaseExt."""
    if base.flags_type & FLAGS_IMPLICIT or ext.flags_type & FLAGS_IMPLICIT:
        return False
    base.sort()
    ext.sort()
    result = (check_base_ext_unicode(base, ext, move_target is not None, intersect_base)
              | check_base_ext_bytes(states, base, ext, move_target is not None, intersect_base))
    if result & 2:
        return False
    if result & 1:
        ext.move_mappings(None)
        base.move_mappings(move_target)
        base.sort()
        ext.sort()
        if move_target is not None:
            move_target.sort()
    return True


def parse_bytes(text):
    """ucm_parseBytes: "\\x81\\x40" and the rest of the text. None: not valid."""
    data = bytearray()
    s = text
    while True:
        if data and s.startswith("+"):
            s = s[1:]
        if not s.startswith("\\"):
            break
        if s[1:2] != "x" or len(s) < 4 or not all(ch in "0123456789abcdefABCDEF" for ch in s[2:4]):
            return None, s
        if len(data) == UCNV_EXT_MAX_BYTES:
            return None, s
        data.append(int(s[2:4], 16))
        s = s[4:]
    return bytes(data), s


def parse_mapping_line(line):
    """ucm_parseMappingLine: a Mapping, or None for a line that is not valid."""
    s = line
    code_points = []
    while True:
        if code_points and s.startswith("+"):
            s = s[1:]
        if not s.startswith("<"):
            break
        if s[1:2] != "U":
            return None
        end = 2
        while end < len(s) and s[end] in "0123456789abcdefABCDEF":
            end += 1
        if end == 2 or s[end:end + 1] != ">":
            return None
        cp = int(s[2:end], 16)
        if cp > 0x10ffff or 0xd800 <= cp <= 0xdfff or len(code_points) == UCNV_EXT_MAX_UCHARS:
            return None
        code_points.append(cp)
        s = s[end + 1:]
    if not code_points:
        return None
    if len(code_points) > 1 and sum(2 if c > 0xffff else 1 for c in code_points) > UCNV_EXT_MAX_UCHARS:
        return None
    s = s.lstrip(" \t")
    data, s = parse_bytes(s)
    if not data:
        return None
    f = -1
    bar = s.find("|")
    if bar >= 0:
        f = ord(s[bar + 1]) - ord("0") if bar + 1 < len(s) else -ord("0")
        if not 0 <= f <= 4:
            return None
    return Mapping(tuple(code_points), data, f)


class UCMFile:
    def __init__(self):
        self.base = Table()
        self.ext = Table()
        self.states = States()
        self.base_name = ""

    def mapping_type(self, base_states, m):
        """ucm_mappingType: 0 for the base table, 1 for the extension table, -1 for an error."""
        count = base_states.count_chars(m.b)
        if count < 1:
            return -1
        if (len(m.u) == 1 and count == 1 and m.f <= 3 and (base_states.max_char_length == 1 or not (
                (m.f == 2 and len(m.b) == 1) or (m.f == 1 and m.b[0] == 0) or (m.f <= 1 and len(m.b) > 1 and m.b[0] == 0)))):
            return 0
        return 1

    def add_mapping_auto(self, for_base, base_states, m):
        """ucm_addMappingAuto."""
        if m.f == 2 and len(m.u) > 1:
            return False
        if base_states is not None:
            kind = self.mapping_type(base_states, m)
            if kind < 0:
                return False
        else:
            kind = 1
        (self.base if for_base and kind == 0 else self.ext).add(m)
        return True

    def read_table(self, lines, index, for_base, base_states):
        """ucm_readTable: the mapping lines up to "END CHARMAP"; the index of the next line."""
        ok = True
        while True:
            if index == len(lines):
                raise TableError("no END CHARMAP")
            line = lines[index].rstrip("\r\n")
            index += 1
            if line == "" or line.startswith("#"):
                continue
            if line == "END CHARMAP":
                break
            stripped = line.lstrip(" \t")
            if stripped == "" or line.startswith("#"):
                continue
            m = parse_mapping_line(line)
            ok &= m is not None and self.add_mapping_auto(for_base, base_states, m)
        if not ok:
            raise TableError("a mapping line that is not valid")
        return index


# makeconv.cpp ------------------------------------------------------------------------------------------------


class StaticData:
    """UConverterStaticData."""

    def __init__(self):
        self.name = ""
        self.codepage = 0
        self.platform = UCNV_IBM
        self.conversion_type = UCNV_UNSUPPORTED
        self.min_bytes = self.max_bytes = 0
        self.sub_char = b""
        self.has_to_u_fallback = self.has_from_u_fallback = False
        self.unicode_mask = 0
        self.sub_char1 = 0
        self.file_name = None

    def pack(self):
        # As makeconv: the name of the file takes the place of the name of the header with strcpy, so the bytes of
        # a longer header name stay after its NUL.
        name = bytearray(self.name.encode("ascii") + b"\0" * (60 - len(self.name)))
        if self.file_name is not None:
            given = self.file_name.encode("ascii") + b"\0"
            name[0:len(given)] = given
        name = bytes(name)
        return (struct.pack("<I", 100) + name
                + struct.pack("<ibbbb", self.codepage, self.platform, self.conversion_type, self.min_bytes, self.max_bytes)
                + self.sub_char + b"\0" * (4 - len(self.sub_char))
                + struct.pack("<bBBBB", len(self.sub_char), self.has_to_u_fallback, self.has_from_u_fallback, self.unicode_mask, self.sub_char1)
                + b"\0" * 19)


PROTOTYPES = {
    UCNV_SBCS: ("SBCS", 1, 1, b"\x1a"),
    UCNV_DBCS: ("DBCS", 2, 2, b""),
    UCNV_MBCS: ("MBCS", 1, 1, b"\x1a"),
    UCNV_EBCDIC_STATEFUL: ("EBCDICStateful", 1, 1, b""),
}
CLASSES = {"SBCS": UCNV_SBCS, "DBCS": UCNV_DBCS, "MBCS": UCNV_MBCS, "EBCDIC_STATEFUL": UCNV_EBCDIC_STATEFUL}


def header_line(ucm, line):
    """ucm_parseHeaderLine: (handled, key, value)."""
    states = ucm.states
    end = len(line)
    for index, ch in enumerate(line):
        if ch in "#\r\n":
            end = index
            break
    line = line[:end].rstrip(" \t")
    s = line.lstrip(" \t")
    if s == "":
        return True, None, None
    if s.startswith("CHARMAP"):
        return False, None, None
    if not s.startswith("<") or ">" not in s:
        raise TableError("no header field <key>: %r" % line)
    key, value = s[1:s.index(">")], s[s.index(">") + 1:].lstrip(" \t")
    if value.startswith('"'):
        value = value[1:]
        if value.endswith('"'):
            value = value[:-1]
    if key == "uconv_class":
        if value not in CLASSES:
            raise TableError("unknown <uconv_class> %s" % value)
        states.conversion_type = CLASSES[value]
        return True, key, value
    if key == "mb_cur_max":
        if len(value) != 1 or value not in "1234":
            raise TableError("illegal <mb_cur_max>")
        states.max_char_length = int(value)
        states.output_type = states.max_char_length - 1
        return True, key, value
    if key == "mb_cur_min":
        if len(value) != 1 or value not in "1234":
            raise TableError("illegal <mb_cur_min>")
        states.min_char_length = int(value)
        return True, key, value
    if key == "icu:state":
        if states.conversion_type in (UCNV_SBCS, UCNV_DBCS, UCNV_EBCDIC_STATEFUL):
            states.conversion_type = UCNV_MBCS
        elif states.conversion_type != UCNV_MBCS:
            raise TableError("<icu:state> for a table that is not MBCS")
        states.add_state(value)
        return True, key, value
    if key == "icu:base":
        ucm.base_name = value
        return True, key, value
    return False, key, value


def read_header(ucm, static, lines):
    """readHeader of makeconv: the index of the line after CHARMAP."""
    index = 0
    while index < len(lines):
        line = lines[index]
        index += 1
        handled, key, value = header_line(ucm, line)
        if handled:
            continue
        if line.rstrip("\r\n") == "CHARMAP":
            break
        if key == "code_set_name":
            if value:
                static.name = value
                if value[:3].lower() == "ibm":
                    rest = value[3:]
                    if rest.startswith("-"):
                        rest = rest[1:]
                    digits = ""
                    for ch in rest:
                        if not ch.isdigit():
                            break
                        digits += ch
                    static.platform, static.codepage = UCNV_IBM, int(digits or "0")
                else:
                    static.platform, static.codepage = -1, 0
        elif key == "subchar":
            data, rest = parse_bytes(value)
            if not data or not 1 <= len(data) <= 4 or rest:
                raise TableError("illegal <subchar>")
            static.sub_char = data
        elif key == "subchar1":
            data, rest = parse_bytes(value)
            if data is None or len(data) != 1 or rest:
                raise TableError("illegal <subchar1>")
            static.sub_char1 = data[0]
    states = ucm.states
    static.max_bytes = states.max_char_length
    static.min_bytes = states.min_char_length
    static.conversion_type = states.conversion_type
    if static.conversion_type == UCNV_UNSUPPORTED:
        raise TableError("no <uconv_class>")
    if ucm.base_name == "":
        name, min_bytes, max_bytes, sub_char = PROTOTYPES[static.conversion_type]
        if static.name == "":
            static.name = name
        if static.min_bytes == 0:
            static.min_bytes = min_bytes
        if static.max_bytes == 0:
            static.max_bytes = max_bytes
        if not static.sub_char:
            static.sub_char = sub_char
    if states.output_type < 0:
        states.output_type = states.max_char_length - 1
    if static.sub_char1 != 0 and (static.min_bytes > 1 or static.conversion_type not in (UCNV_MBCS, UCNV_EBCDIC_STATEFUL)):
        raise TableError("<subchar1> is not allowed here")
    return index


def read_file(path):
    """readFile of makeconv: (ucm, static data, is base)."""
    ucm, static = UCMFile(), StaticData()
    lines = open(path, encoding="latin-1").read().split("\n")
    index = read_header(ucm, static, lines)
    if ucm.base_name == "":
        is_base, base_states = True, ucm.states
        ucm.states.process(True)
    else:
        is_base, base_states = False, None
    index = ucm.read_table(lines, index, is_base, base_states)
    while index < len(lines):
        line = lines[index].rstrip("\r\n \t")
        index += 1
        if line.startswith("#") or line.strip() == "":
            continue
        if line == "CHARMAP":
            ucm.read_table(lines, index, False, base_states)
        break
    if ucm.base.flags_type == FLAGS_MIXED or ucm.ext.flags_type == FLAGS_MIXED:
        raise TableError("mixed explicit and implicit precision")
    return ucm, static, is_base


# genmbcs.cpp -------------------------------------------------------------------------------------------------


class MBCSData:
    def __init__(self, ucm):
        self.ucm = ucm
        self.to_u_fallbacks = []
        self.unicode_code_units = []
        self.stage1 = [0] * STAGE_1_SIZE
        self.stage2_single = [0] * STAGE_2_SIZE
        self.stage2 = [0] * STAGE_2_SIZE
        self.from_u_bytes = bytearray()
        self.stage2_top = self.stage3_top = 0
        self.stage_utf8 = [0] * (0x10000 >> UTF8_STAGE_SHIFT)
        self.utf8_max = 0
        self.utf8_friendly = False

    def is_valid(self, data):
        return self.ucm.states.count_chars(data) == 1

    def start_mappings(self):
        """MBCSStartMappings."""
        total = self.ucm.states.count_to_u_code_units
        self.unicode_code_units = [0xfffe] * total
        max_length = self.ucm.states.max_char_length
        self.from_u_bytes = bytearray(0x20000 if max_length == 1 else 0x100000 * max_length)
        stage2_null = stage2_alloc = STAGE_2_BLOCK_SIZE
        stage3_null, stage3_alloc = UTF8_STAGE_3_BLOCK_SIZE, 128
        total = stage2_null
        for i in range(stage2_alloc >> STAGE_2_BLOCK_SIZE_SHIFT):
            self.stage1[i] = total
            total += STAGE_2_BLOCK_SIZE
        self.stage2_top = stage2_null + stage2_alloc
        if max_length == 1:
            total = stage3_null
            for i in range(stage3_alloc // STAGE_3_BLOCK_SIZE):
                self.stage2_single[self.stage1[0] + i] = total
                total += STAGE_3_BLOCK_SIZE
        else:
            total = stage3_null // STAGE_3_GRANULARITY
            for i in range(stage3_alloc // STAGE_3_BLOCK_SIZE):
                self.stage2[self.stage1[0] + i] = total
                total += STAGE_3_BLOCK_SIZE // STAGE_3_GRANULARITY
        total = stage3_null
        for i in range(stage3_alloc // UTF8_STAGE_3_BLOCK_SIZE):
            self.stage_utf8[i] = total
            total += UTF8_STAGE_3_BLOCK_SIZE
        self.stage3_top = (stage3_null + stage3_alloc) * max_length

    def set_fallback(self, offset, c):
        index = find_fallback(self.to_u_fallbacks, offset)
        if index >= 0:
            self.to_u_fallbacks[index][1] = c
        else:
            if len(self.to_u_fallbacks) >= 8192:
                return False
            self.to_u_fallbacks.append([offset, c])
        return True

    def remove_fallback(self, offset):
        index = find_fallback(self.to_u_fallbacks, offset)
        if index < 0:
            return -1
        old = self.to_u_fallbacks[index][1]
        self.to_u_fallbacks[index] = self.to_u_fallbacks[-1]
        self.to_u_fallbacks.pop()
        return old

    def add_to_unicode(self, data, c, flag):
        """MBCSAddToUnicode."""
        states = self.ucm.states
        offset = 0
        state = 1 if len(data) == 2 and states.output_type == OUTPUT_2_SISO else 0
        i = 0
        units = self.unicode_code_units
        while True:
            byte = data[i]
            entry = states.table[state][byte]
            i += 1
            if not is_final(entry):
                if i == len(data):
                    raise TableError("a byte sequence that is not complete: U+%04x" % c)
                state = entry >> 24
                offset += entry & 0xffffff
                continue
            if i < len(data):
                raise TableError("extra bytes: U+%04x" % c)
            action = final_action(entry)
            if action in (ILLEGAL, CHANGE_ONLY, UNASSIGNED):
                raise TableError("a byte sequence that is illegal or unassigned: U+%04x" % c)
            if action in (FALLBACK_DIRECT_16, VALID_DIRECT_16, FALLBACK_DIRECT_20, VALID_DIRECT_20):
                if set_state(entry, 0) != final(0, VALID_DIRECT_16, 0xfffe):
                    if flag >= 0:
                        raise TableError("duplicate codepage byte sequence: U+%04x" % c)
                entry = set_action(entry, VALID_DIRECT_16 + (2 if flag == 3 else 0) + (1 if c >= 0x10000 else 0))
                entry = set_value(entry, c if c <= 0xffff else c - 0x10000)
                states.table[state][byte] = entry
            elif action == VALID_16:
                offset += entry & 0xffff
                old = units[offset]
                if old != 0xfffe or self.remove_fallback(offset) != -1:
                    if flag >= 0:
                        raise TableError("duplicate codepage byte sequence: U+%04x" % c)
                if c >= 0x10000:
                    raise TableError("a code point above U+ffff in a 16-bit state: U+%04x" % c)
                if flag > 0:
                    if units[offset] == 0xfffe:
                        return self.set_fallback(offset, c)
                else:
                    units[offset] = c
            elif action == VALID_16_PAIR:
                offset += entry & 0xffff
                old = units[offset]
                if old < 0xfffe and flag >= 0:
                    raise TableError("duplicate codepage byte sequence: U+%04x" % c)
                if flag > 0:
                    if old <= 0xdbff or old == 0xe000:
                        pass
                    elif c <= 0xffff:
                        units[offset], units[offset + 1] = 0xe001, c
                    else:
                        units[offset], units[offset + 1] = 0xdbc0 + (c >> 10), 0xdc00 + (c & 0x3ff)
                else:
                    if c < 0xd800:
                        units[offset] = c
                    elif c <= 0xffff:
                        units[offset], units[offset + 1] = 0xe000, c
                    else:
                        units[offset], units[offset + 1] = 0xd7c0 + (c >> 10), 0xdc00 + (c & 0x3ff)
            else:
                raise TableError("reserved action")
            return True

    def single_add_from_unicode(self, data, c, flag):
        """MBCSSingleAddFromUnicode: stage 3 has 16-bit results."""
        if flag == 2:
            return True
        b = data[0]
        index = c >> STAGE_1_SHIFT
        if self.utf8_friendly and c <= SBCS_UTF8_MAX:
            next_offset = (c >> STAGE_2_SHIFT) & STAGE_2_BLOCK_MASK & ~(UTF8_STAGE_3_BLOCKS - 1)
        else:
            next_offset = (c >> STAGE_2_SHIFT) & STAGE_2_BLOCK_MASK
        if self.stage1[index] == 0:
            new_block = self.stage2_top
            if self.utf8_friendly:
                least = new_block - next_offset
                while least < new_block and self.stage2_single[new_block - 1] == 0:
                    new_block -= 1
            new_top = new_block + STAGE_2_BLOCK_SIZE
            if new_top > STAGE_2_SIZE:
                raise TableError("too many stage 2 entries")
            self.stage1[index] = new_block
            self.stage2_top = new_top
        index = self.stage1[index] + next_offset
        if self.utf8_friendly and c <= SBCS_UTF8_MAX:
            block_size, next_offset = UTF8_STAGE_3_BLOCK_SIZE, c & UTF8_STAGE_3_BLOCK_MASK
        else:
            block_size, next_offset = STAGE_3_BLOCK_SIZE, c & STAGE_3_BLOCK_MASK
        stage3 = self.from_u_bytes
        if self.stage2_single[index] == 0:
            new_block = self.stage3_top
            if self.utf8_friendly:
                least = new_block - next_offset
                while least < new_block and stage3[2 * (new_block - 1)] | stage3[2 * (new_block - 1) + 1] == 0:
                    new_block -= 1
            new_top = new_block + block_size
            if new_top > STAGE_3_SBCS_SIZE:
                raise TableError("too many code points")
            i = index
            while new_block < new_top:
                self.stage2_single[i] = new_block
                i += 1
                new_block += STAGE_3_BLOCK_SIZE
            self.stage3_top = new_top
        at = 2 * (self.stage2_single[index] + next_offset)
        old = stage3[at] | stage3[at + 1] << 8
        if flag <= 0:
            value = 0xf00 | b
        elif is_private_use(c):
            value = 0xc00 | b
        else:
            value = 0x800 | b
        stage3[at], stage3[at + 1] = value & 0xff, value >> 8
        if old >= 0x100 and flag >= 0:
            raise TableError("duplicate Unicode code point U+%04x" % c)
        return True

    def ok_for_base_from_unicode(self, data, c, flag):
        """MBCSOkForBaseFromUnicode."""
        if (flag == 2 and len(data) == 1) or (flag == 1 and data[0] == 0) or (flag <= 1 and len(data) > 1 and data[0] == 0):
            return False
        if self.utf8_friendly and flag <= 1 and c <= self.utf8_max and (data[0] == 0 or flag == 1):
            return False
        return True

    def add_from_unicode(self, data, c, flag):
        """MBCSAddFromUnicode: stage 3 has 2, 3 or 4 bytes for each result."""
        states = self.ucm.states
        max_length = states.max_char_length
        if flag == 1 and len(data) == 1 and data[0] == 0:
            raise TableError("a |1 fallback to 0x00")
        stage3 = self.from_u_bytes
        index = c >> STAGE_1_SHIFT
        if self.utf8_friendly and c <= self.utf8_max:
            next_offset = (c >> STAGE_2_SHIFT) & STAGE_2_BLOCK_MASK & ~(UTF8_STAGE_3_BLOCKS - 1)
        else:
            next_offset = (c >> STAGE_2_SHIFT) & STAGE_2_BLOCK_MASK
        if self.stage1[index] == 0:
            new_block = self.stage2_top
            if self.utf8_friendly:
                least = new_block - next_offset
                while least < new_block and self.stage2[new_block - 1] == 0:
                    new_block -= 1
            new_top = new_block + STAGE_2_BLOCK_SIZE
            if new_top > STAGE_2_SIZE:
                raise TableError("too many stage 2 entries")
            i = index
            while new_block < new_top:
                self.stage1[i] = new_block
                i += 1
                new_block += STAGE_2_BLOCK_SIZE
            self.stage2_top = new_top
        index = self.stage1[index] + next_offset
        if self.utf8_friendly and c <= self.utf8_max:
            block_size, next_offset = UTF8_STAGE_3_BLOCK_SIZE * max_length, c & UTF8_STAGE_3_BLOCK_MASK
        else:
            block_size, next_offset = STAGE_3_BLOCK_SIZE * max_length, c & STAGE_3_BLOCK_MASK
        if self.stage2[index] == 0:
            new_block = self.stage3_top
            if self.utf8_friendly and next_offset >= STAGE_3_GRANULARITY:
                max_overlap = (next_offset & ~(STAGE_3_GRANULARITY - 1)) * max_length
                overlap = 0
                while overlap < max_overlap and stage3[new_block - overlap - 1] == 0:
                    overlap += 1
                overlap = (overlap // STAGE_3_GRANULARITY) // max_length
                overlap = (overlap * STAGE_3_GRANULARITY) * max_length
                new_block -= overlap
            new_top = new_block + block_size
            if new_top > STAGE_3_MBCS_SIZE * max_length:
                raise TableError("too many code points")
            i = index
            while new_block < new_top:
                self.stage2[i] = (new_block // STAGE_3_GRANULARITY) // max_length
                i += 1
                new_block += STAGE_3_BLOCK_SIZE * max_length
            self.stage3_top = new_top
        stage3_index = STAGE_3_GRANULARITY * (self.stage2[index] & 0xffff)
        if self.utf8_friendly and c <= self.utf8_max:
            if stage3_index > 0xffff:
                self.utf8_max = 0xfeff
            else:
                self.stage_utf8[c >> UTF8_STAGE_SHIFT] = stage3_index
        b = 0
        for byte in data:
            b = (b << 8) | byte
        at = (stage3_index + next_offset) * max_length
        if max_length == 2:
            old = stage3[at] | stage3[at + 1] << 8
            stage3[at:at + 2] = struct.pack("<H", b & 0xffff)
        elif max_length == 3:
            old = stage3[at] << 16 | stage3[at + 1] << 8 | stage3[at + 2]
            stage3[at:at + 3] = bytes(((b >> 16) & 0xff, (b >> 8) & 0xff, b & 0xff))
        else:
            old = struct.unpack("<I", stage3[at:at + 4])[0]
            stage3[at:at + 4] = struct.pack("<I", b)
        flag_index = index + (next_offset >> STAGE_2_SHIFT)
        if (self.stage2[flag_index] & (1 << (16 + (c & 0xf))) != 0 or old != 0) and flag >= 0:
            raise TableError("duplicate Unicode code point U+%04x" % c)
        if flag <= 0:
            self.stage2[flag_index] |= 1 << (16 + (c & 0xf))
        return True

    def add_table(self, table, static):
        """MBCSAddTable."""
        static.unicode_mask = table.unicode_mask
        if static.unicode_mask == 3:
            raise TableError("both supplementary and surrogate code points")
        static.conversion_type = UCNV_MBCS
        max_length = self.ucm.states.max_char_length
        self.utf8_friendly = table.flags_type & FLAGS_EXPLICIT != 0
        self.utf8_max = MBCS_UTF8_MAX if self.utf8_friendly else 0
        self.start_mappings()
        static.has_from_u_fallback = static.has_to_u_fallback = False
        for m in table.mappings:
            c, f = m.u[0], m.f
            if f in (-1, 0):
                self.add_to_unicode(m.b, c, f)
                if max_length == 1:
                    self.single_add_from_unicode(m.b, c, f)
                elif self.ok_for_base_from_unicode(m.b, c, f):
                    self.add_from_unicode(m.b, c, f)
                else:
                    m.f |= FROM_U_EXT_FLAG
                    m.move = MOVE_TO_EXT
            elif f == 1:
                if max_length == 1:
                    static.has_from_u_fallback = True
                    self.single_add_from_unicode(m.b, c, f)
                elif self.ok_for_base_from_unicode(m.b, c, f):
                    static.has_from_u_fallback = True
                    self.add_from_unicode(m.b, c, f)
                else:
                    m.f |= FROM_U_EXT_FLAG
                    m.move = MOVE_TO_EXT
            elif f == 2:
                if max_length > 1 and len(m.b) == 1:
                    m.f |= FROM_U_EXT_FLAG
                    m.move = MOVE_TO_EXT
            elif f == 3:
                static.has_to_u_fallback = True
                self.add_to_unicode(m.b, c, f)
            elif f == 4:
                m.f |= FROM_U_EXT_FLAG
                m.move = MOVE_TO_EXT
        self.postprocess()
        return True

    def transform_euc(self):
        """transformEUC: 3- and 4-byte results that are EUC become 2 or 3 bytes."""
        old_length = self.ucm.states.max_char_length
        if old_length < 3:
            return False
        old_top = self.stage3_top
        data = self.from_u_bytes
        first = 3 if old_length == 4 else 0     # the high byte of a little-endian 32-bit value
        for i in range(0, old_top, old_length):
            if data[i + first] not in (0, 0x8e, 0x8f):
                return False
        self.ucm.states.output_type = OUTPUT_3_EUC + old_length - 3
        self.stage3_top = (old_top * (old_length - 1)) // old_length
        out = bytearray()
        if old_length == 3:
            for i in range(0, old_top, 3):
                b0, b1, b2 = data[i], data[i + 1], data[i + 2]
                if b0 == 0:
                    value = (b1 << 8) | b2
                elif b0 == 0x8e:
                    value = ((b1 & 0x7f) << 8) | b2
                else:
                    value = (b1 << 8) | (b2 & 0x7f)
                out += struct.pack("<H", value)
        else:
            for i in range(0, old_top, 4):
                value = struct.unpack("<I", data[i:i + 4])[0]
                if value <= 0xffffff:
                    out += bytes(((value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff))
                elif value <= 0x8effffff:
                    out += bytes(((value >> 16) & 0x7f, (value >> 8) & 0xff, value & 0xff))
                else:
                    out += bytes(((value >> 16) & 0xff, (value >> 8) & 0x7f, value & 0xff))
        data[0:len(out)] = out
        return True

    def single_compact_stage2(self):
        """singleCompactStage2."""
        stage2 = self.stage2_single
        block_map = [0] * (STAGE_2_SIZE >> STAGE_2_BLOCK_SIZE_SHIFT)
        start = new_start = STAGE_2_FIRST_ASSIGNED
        while start < self.stage2_top:
            prev_end = new_start - 1
            i = 0
            while i < STAGE_2_BLOCK_SIZE and stage2[start + i] == 0 and stage2[prev_end - i] == 0:
                i += 1
            if i > 0:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = new_start - i
                start += i
                for _ in range(STAGE_2_BLOCK_SIZE - i):
                    stage2[new_start] = stage2[start]
                    new_start += 1
                    start += 1
            elif new_start < start:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = new_start
                for _ in range(STAGE_2_BLOCK_SIZE):
                    stage2[new_start] = stage2[start]
                    new_start += 1
                    start += 1
            else:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = start
                new_start += STAGE_2_BLOCK_SIZE
                start = new_start
        self.stage2_top = new_start
        for i in range(STAGE_1_SIZE):
            self.stage1[i] = block_map[self.stage1[i] >> STAGE_2_BLOCK_SIZE_SHIFT]

    def single_compact_stage3(self):
        """singleCompactStage3."""
        data = self.from_u_bytes
        stage3 = [data[2 * i] | data[2 * i + 1] << 8 for i in range(self.stage3_top)]
        block_map = [0] * 0x1000
        start = new_start = 16
        while start < self.stage3_top:
            prev_end = new_start - 1
            i = 0
            while i < 16 and stage3[start + i] == 0 and stage3[prev_end - i] == 0:
                i += 1
            if i > 0:
                block_map[start >> 4] = new_start - i
                start += i
                for _ in range(16 - i):
                    stage3[new_start] = stage3[start]
                    new_start += 1
                    start += 1
            elif new_start < start:
                block_map[start >> 4] = new_start
                for _ in range(16):
                    stage3[new_start] = stage3[start]
                    new_start += 1
                    start += 1
            else:
                block_map[start >> 4] = start
                new_start += 16
                start = new_start
        self.stage3_top = new_start
        data[0:2 * len(stage3)] = struct.pack("<%dH" % len(stage3), *stage3)
        for i in range(self.stage2_top):
            self.stage2_single[i] = block_map[self.stage2_single[i] >> 4]

    def compact_stage2(self):
        """compactStage2."""
        stage2 = self.stage2
        block_map = [0] * (STAGE_2_SIZE >> STAGE_2_BLOCK_SIZE_SHIFT)
        start = new_start = STAGE_2_FIRST_ASSIGNED
        while start < self.stage2_top:
            prev_end = new_start - 1
            i = 0
            while i < STAGE_2_BLOCK_SIZE and stage2[start + i] == 0 and stage2[prev_end - i] == 0:
                i += 1
            if i > 0:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = new_start - i
                start += i
                for _ in range(STAGE_2_BLOCK_SIZE - i):
                    stage2[new_start] = stage2[start]
                    new_start += 1
                    start += 1
            elif new_start < start:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = new_start
                for _ in range(STAGE_2_BLOCK_SIZE):
                    stage2[new_start] = stage2[start]
                    new_start += 1
                    start += 1
            else:
                block_map[start >> STAGE_2_BLOCK_SIZE_SHIFT] = start
                new_start += STAGE_2_BLOCK_SIZE
                start = new_start
        self.stage2_top = new_start
        for i in range(STAGE_1_SIZE):
            self.stage1[i] = block_map[self.stage1[i] >> STAGE_2_BLOCK_SIZE_SHIFT]

    def postprocess(self):
        """MBCSPostprocess."""
        states = self.ucm.states
        optimize_states(states, self)
        self.transform_euc()
        if not self.utf8_friendly:
            if states.max_char_length == 1:
                self.single_compact_stage3()
                self.single_compact_stage2()
            else:
                self.compact_stage2()

    def write(self, static, with_extension, extension_offset_callback=None):
        """MBCSWrite: the bytes of the MBCS part; with_extension: the extension follows (its offset goes into the flags)."""
        states = self.ucm.states
        stage2_length = self.stage2_top
        stage2_start = 0
        stage1_top = STAGE_1_SIZE if static.unicode_mask & UCNV_HAS_SUPPLEMENTARY else 0x40
        version2 = 0
        stage_utf8_length = 0
        stage1 = list(self.stage1)
        if states.max_char_length == 1:
            for i in range(stage1_top):
                stage1[i] = (stage1[i] + stage1_top) & 0xffff
            stage2_length = (stage2_length * 2 + 1) & ~1
            stage3_top = self.stage3_top * 2
            if self.utf8_friendly:
                version2 = SBCS_UTF8_MAX >> 8
        else:
            for i in range(stage1_top):
                stage1[i] = (stage1[i] + stage1_top // 2) & 0xffff
            stage2_length *= 4
            stage3_top = self.stage3_top
            if self.utf8_friendly:
                stage_utf8_length = (self.utf8_max + 1) >> UTF8_STAGE_SHIFT
                version2 = (self.utf8_max >> 8) & 0xff
        stage3_top = (stage3_top + 3) & ~3
        header_length = 8
        count_states = states.count
        offset_to_u = header_length * 4 + count_states * 1024 + len(self.to_u_fallbacks) * 8
        offset_from_u_table = offset_to_u + states.count_to_u_code_units * 2
        offset_from_u_bytes = offset_from_u_table + stage1_top * 2 + stage2_length
        top = offset_from_u_bytes + stage_utf8_length * 2 + stage3_top
        flags = states.output_type & 0xff
        if with_extension:
            if top > 0xffffff:
                raise TableError("offset to the extension table too large")
            flags |= top << 8
        out = bytearray(bytes((4, 4, version2, 0)))
        out += struct.pack("<7I", count_states, len(self.to_u_fallbacks), offset_to_u, offset_from_u_table, offset_from_u_bytes, flags, stage3_top)
        for row in states.table:
            out += struct.pack("<256I", *row)
        for offset, code_point in self.to_u_fallbacks:
            out += struct.pack("<II", offset, code_point)
        units = self.unicode_code_units
        out += struct.pack("<%dH" % states.count_to_u_code_units, *(units + [0] * (states.count_to_u_code_units - len(units))))
        out += struct.pack("<%dH" % stage1_top, *stage1[:stage1_top])
        if states.max_char_length == 1:
            values = self.stage2_single[stage2_start:stage2_start + stage2_length // 2]
            out += struct.pack("<%dH" % len(values), *values)
        else:
            values = self.stage2[stage2_start:stage2_start + stage2_length // 4]
            out += struct.pack("<%dI" % len(values), *values)
        out += bytes(self.from_u_bytes[:stage3_top])
        if stage_utf8_length:
            out += struct.pack("<%dH" % stage_utf8_length, *self.stage_utf8[:stage_utf8_length])
        assert len(out) == top, (len(out), top)
        return bytes(out)


# gencnvex.c --------------------------------------------------------------------------------------------------

TO_U_BYTE_SHIFT, TO_U_VALUE_MASK, TO_U_MIN_CODE_POINT, TO_U_ROUNDTRIP_FLAG = 24, 0xffffff, 0x1f0000, 1 << 23
TO_U_LENGTH_SHIFT, TO_U_LENGTH_OFFSET = 18, 12
EXT_STAGE_2_LEFT_SHIFT, EXT_STAGE_3_GRANULARITY = 2, 4
FROM_U_LENGTH_SHIFT, FROM_U_ROUNDTRIP_FLAG, FROM_U_GOOD_ONE_WAY_FLAG, FROM_U_SUBCHAR1 = 24, 1 << 31, 0x40000000, 0x80000001


def utf16(code_points):
    units = []
    for c in code_points:
        if c > 0xffff:
            units += [0xd7c0 + (c >> 10), 0xdc00 | (c & 0x3ff)]
        else:
            units.append(c)
    return units


class CnvExtData:
    def __init__(self, ucm):
        self.ucm = ucm
        self.to_u_table = []
        self.to_u_uchars = []
        self.from_u_uchars = []
        self.from_u_values = []
        self.from_u_bytes = bytearray()
        self.stage1 = [0] * STAGE_1_SIZE
        self.stage2 = [0] * STAGE_2_SIZE
        self.stage3 = [0] * (0x10000 << EXT_STAGE_2_LEFT_SHIFT)
        self.stage3b = [0] * 0x10000
        self.stage1_top = self.stage2_top = self.stage3_top = self.stage3b_top = 0
        self.stage3_sub1_block = 0
        self.max_in_bytes = self.max_out_bytes = self.max_bytes_per_uchar = 0
        self.max_in_uchars = self.max_out_uchars = self.max_uchars_per_byte = 0

    # to Unicode

    def reduce_to_u_mappings(self, table):
        """reduceToUMappings: only roundtrips and toUnicode fallbacks, in byte order."""
        mappings, order = table.mappings, table.reverse
        kept = [index for index in order if mappings[index].f in (0, 3)]
        table.reverse = kept + order[len(kept):]
        return len(kept)

    def to_unicode_value(self, m):
        """getToUnicodeValue."""
        if len(m.u) == 1:
            length = 2 if m.u[0] > 0xffff else 1
            value = TO_U_MIN_CODE_POINT + m.u[0]
        else:
            units = utf16(m.u)
            length = len(units)
            value = ((length + TO_U_LENGTH_OFFSET) << TO_U_LENGTH_SHIFT) | len(self.to_u_uchars)
            self.to_u_uchars += units
        if m.f == 0:
            value |= TO_U_ROUNDTRIP_FLAG
        self.max_in_bytes = max(self.max_in_bytes, len(m.b))
        self.max_out_uchars = max(self.max_out_uchars, length)
        self.max_uchars_per_byte = max(self.max_uchars_per_byte, (length + (len(m.b) - 1)) // len(m.b))
        return value

    def generate_to_u_table(self, table, start, limit, unit_index, default_value):
        """generateToUTable: one section, and the sections below it."""
        mappings, order = table.mappings, table.reverse
        low = mappings[order[start]].b[unit_index]
        unique, prev, high = 1, low, low
        for i in range(start + 1, limit):
            high = mappings[order[i]].b[unit_index]
            if high != prev:
                prev = high
                unique += 1
        count = high - low + 1
        if not (count < 0x100 and (unit_index == 0 or unique >= (3 * count) // 4)):
            count = unique
        if count >= 0x100:
            raise TableError("toUnicode extension table section overflow")
        base = len(self.to_u_table)
        self.to_u_table += [0] * (1 + count)
        self.to_u_table[base] = (count << TO_U_BYTE_SHIFT) | default_value
        section = base + 1
        prev, j = low - 1, 0
        for i in range(start, limit):
            high = mappings[order[i]].b[unit_index]
            if high != prev:
                if count > unique:
                    prev += 1
                    while prev < high:
                        self.to_u_table[section + j] = (prev << TO_U_BYTE_SHIFT) | i
                        j += 1
                        prev += 1
                else:
                    prev = high
                self.to_u_table[section + j] = (high << TO_U_BYTE_SHIFT) | i
                j += 1
        sub_limit = self.to_u_table[section] & TO_U_VALUE_MASK
        for j in range(count):
            sub_start = sub_limit
            sub_limit = (self.to_u_table[section + j + 1] & TO_U_VALUE_MASK) if j + 1 < count else limit
            self.to_u_table[section + j] &= ~TO_U_VALUE_MASK & 0xffffffff
            if sub_start == sub_limit:
                continue
            default_value = 0
            m = mappings[order[sub_start]]
            if len(m.b) == unit_index + 1:
                sub_start += 1
                if sub_start < sub_limit and len(mappings[order[sub_start]].b) == unit_index + 1:
                    raise TableError("multiple mappings from the same bytes")
                default_value = self.to_unicode_value(m)
            if sub_start == sub_limit:
                self.to_u_table[section + j] |= default_value
            else:
                self.to_u_table[section + j] |= len(self.to_u_table)
                self.generate_to_u_table(table, sub_start, sub_limit, unit_index + 1, default_value)

    # from Unicode

    def prepare_from_u_mappings(self, table):
        """prepareFromUMappings: the mappings for fromUnicode, in Unicode order; all code points but the first in
        UTF-16, as `units` (the first code point counts as 2 units, so the UTF-16 units start at index 2)."""
        order = []
        for index, m in enumerate(table.mappings):
            if m.f >= 0:
                m.f &= 0x0f
            if m.f in (0, 1, 4) or (m.f == 2 and len(m.b) == 1):
                order.append(index)
        table.reverse = order + table.reverse[len(order):]
        for index in order:
            m = table.mappings[index]
            m.units = [m.u[0] & 0xffff, m.u[0] >> 16] + utf16(m.u[1:]) if len(m.u) > 1 else None
        return len(order)

    @staticmethod
    def unit_length(m):
        return 1 if m.units is None else len(m.units)

    def from_u_bytes_value(self, m):
        """getFromUBytesValue."""
        if m.f == 2:
            return FROM_U_SUBCHAR1
        data = m.b
        if len(data) <= 3:
            value = 0
            for byte in data:
                value = (value << 8) | byte
        else:
            value = len(self.from_u_bytes)
            self.from_u_bytes += data
        value |= len(data) << FROM_U_LENGTH_SHIFT
        if m.f == 0:
            value |= FROM_U_ROUNDTRIP_FLAG
        elif m.f == 4:
            value |= FROM_U_GOOD_ONE_WAY_FLAG
        first = 2 if m.u[0] > 0xffff else 1
        length = first if m.units is None else first + len(m.units) - 2
        self.max_in_uchars = max(self.max_in_uchars, length)
        self.max_out_bytes = max(self.max_out_bytes, len(data))
        self.max_bytes_per_uchar = max(self.max_bytes_per_uchar, (len(data) + (length - 1)) // length)
        return value

    def generate_from_u_table(self, table, start, limit, unit_index, default_value):
        """generateFromUTable: one section for binary search, and the sections below it."""
        mappings, order = table.mappings, table.reverse
        low = mappings[order[start]].units[unit_index]
        unique, prev = 1, low
        for i in range(start + 1, limit):
            high = mappings[order[i]].units[unit_index]
            if high != prev:
                prev = high
                unique += 1
        count = unique
        base = len(self.from_u_uchars)
        self.from_u_uchars += [0] * (1 + count)
        self.from_u_values += [0] * (1 + count)
        self.from_u_uchars[base] = count
        self.from_u_values[base] = default_value
        section = base + 1
        prev, j = low - 1, 0
        for i in range(start, limit):
            high = mappings[order[i]].units[unit_index]
            if high != prev:
                prev = high
                self.from_u_uchars[section + j] = high
                self.from_u_values[section + j] = i
                j += 1
        sub_limit = self.from_u_values[section]
        for j in range(count):
            sub_start = sub_limit
            sub_limit = self.from_u_values[section + j + 1] if j + 1 < count else limit
            default_value = 0
            m = mappings[order[sub_start]]
            if self.unit_length(m) == unit_index + 1:
                sub_start += 1
                if sub_start < sub_limit and self.unit_length(mappings[order[sub_start]]) == unit_index + 1:
                    raise TableError("multiple mappings from the same code points")
                default_value = self.from_u_bytes_value(m)
            if sub_start == sub_limit:
                self.from_u_values[section + j] = default_value
            else:
                self.from_u_values[section + j] = len(self.from_u_values)
                self.generate_from_u_table(table, sub_start, sub_limit, unit_index + 1, default_value)

    def add_from_u_trie_entry(self, c, value):
        """addFromUTrieEntry: code points come in rising order; the trie is built compacted."""
        if value == 0:
            return
        i1 = c >> 10
        if i1 >= self.stage1_top:
            self.stage1_top = i1 + 1
        next_offset = (c >> 4) & 0x3f
        if self.stage1[i1] == 0:
            new_block = self.stage2_top
            least = new_block - next_offset
            while least < new_block and self.stage2[new_block - 1] == 0:
                new_block -= 1
            self.stage1[i1] = new_block
            self.stage2_top = new_block + STAGE_2_BLOCK_SIZE
            if self.stage2_top > len(self.stage2):
                raise TableError("too many stage 2 entries")
        i2 = self.stage1[i1] + next_offset
        next_offset = c & 0xf
        if self.stage2[i2] == 0:
            new_block = self.stage3_top
            least = new_block - next_offset
            while least < new_block and self.stage3[new_block - 1] == 0:
                new_block -= 1
            new_block = (new_block + (EXT_STAGE_3_GRANULARITY - 1)) & ~(EXT_STAGE_3_GRANULARITY - 1)
            self.stage2[i2] = new_block >> EXT_STAGE_2_LEFT_SHIFT
            self.stage3_top = new_block + STAGE_3_BLOCK_SIZE
            if self.stage3_top > len(self.stage3):
                raise TableError("too many stage 3 entries")
        i3 = (self.stage2[i2] << EXT_STAGE_2_LEFT_SHIFT) + next_offset
        if value == FROM_U_SUBCHAR1:
            self.stage3[i3] = 1
            if next_offset == STAGE_3_BLOCK_SIZE - 1:
                least = i3 - next_offset
                while least < i3 and self.stage3[least] == 1:
                    least += 1
                if least == i3:
                    if self.stage3_sub1_block != 0:
                        self.stage2[i2] = self.stage3_sub1_block
                        self.stage3_top -= STAGE_3_BLOCK_SIZE
                        for k in range(self.stage3_top, self.stage3_top + STAGE_3_BLOCK_SIZE):
                            self.stage3[k] = 0
                    else:
                        self.stage3_sub1_block = self.stage2[i2]
        else:
            i3b = self.stage3b_top
            self.stage3b_top += 1
            if i3b >= len(self.stage3b):
                raise TableError("too many stage 3b entries")
            self.stage3[i3] = i3b
            self.stage3b[i3b] = value

    def generate_from_u_trie(self, table, count):
        """generateFromUTrie."""
        if count == 0:
            return
        mappings, order = table.mappings, table.reverse
        next_c = mappings[order[0]].u[0]
        sub_limit = 0
        while sub_limit < count:
            sub_start = sub_limit
            c = next_c
            while next_c == c:
                sub_limit += 1
                if sub_limit >= count:
                    break
                next_c = mappings[order[sub_limit]].u[0]
            value = 0
            m = mappings[order[sub_start]]
            if len(m.u) == 1:
                sub_start += 1
                if sub_start < sub_limit and len(mappings[order[sub_start]].u) == 1:
                    raise TableError("multiple mappings from the same code point")
                value = self.from_u_bytes_value(m)
            if sub_start == sub_limit:
                self.add_from_u_trie_entry(c, value)
            else:
                self.add_from_u_trie_entry(c, len(self.from_u_values))
                self.generate_from_u_table(table, sub_start, sub_limit, 2, value)

    def add_table(self, table, static):
        """CnvExtAddTable: makeToUTable, then makeFromUTable."""
        if table.unicode_mask & UCNV_HAS_SURROGATES:
            raise TableError("mappings for surrogate code points")
        static.conversion_type = UCNV_MBCS
        count = self.reduce_to_u_mappings(table)
        self.generate_to_u_table(table, 0, count, 0, 0)
        count = self.prepare_from_u_mappings(table)
        self.stage2_top = STAGE_2_FIRST_ASSIGNED
        self.stage3_top = STAGE_3_BLOCK_SIZE
        self.stage3b[1] = FROM_U_SUBCHAR1
        self.stage3b_top = 2
        self.from_u_uchars.append(0)
        self.from_u_values.append(0)
        self.generate_from_u_trie(table, count)
        for i in range(self.stage1_top):
            self.stage1[i] = (self.stage1[i] + self.stage1_top) & 0xffff

    def write(self, with_base):
        """CnvExtWrite: the header of an extension-only table if there is no base table, then the extension data."""
        out = bytearray()
        if not with_base:
            name = self.ucm.base_name.encode("ascii") + b"\0"
            while len(name) & 3:
                name += b"\0"
            header_size = 8 * 4 + len(name)
            out += bytes((4, 2, 0, 0)) + struct.pack("<7I", 0, 0, 0, 0, 0, (header_size << 8) | OUTPUT_EXT_ONLY, 0) + name
        indexes = [0] * 32
        top = 0
        indexes[0] = 32
        top += 32 * 4
        indexes[1] = top
        indexes[2] = len(self.to_u_table)
        top += len(self.to_u_table) * 4
        indexes[3] = top
        indexes[4] = len(self.to_u_uchars)
        top += len(self.to_u_uchars) * 2
        indexes[5] = top
        top += len(self.from_u_uchars) * 2
        if top & 3:
            self.from_u_uchars.append(0)
            self.from_u_values.append(0)
            top += 2
        indexes[7] = len(self.from_u_uchars)
        indexes[6] = top
        top += len(self.from_u_values) * 4
        indexes[8] = top
        top += len(self.from_u_bytes)
        if top & 1:
            self.from_u_bytes.append(0)
            top += 1
        indexes[9] = len(self.from_u_bytes)
        indexes[10] = top
        indexes[11] = self.stage1_top
        indexes[12] = self.stage1_top + self.stage2_top
        top += indexes[12] * 2
        indexes[13] = top
        top += self.stage3_top * 2
        if top & 3:
            self.stage3[self.stage3_top] = 0
            self.stage3_top += 1
            top += 2
        indexes[14] = self.stage3_top
        indexes[15] = top
        indexes[16] = self.stage3b_top
        top += self.stage3b_top * 4
        indexes[31] = top
        indexes[17] = (self.max_in_bytes << 16) | (self.max_out_bytes << 8) | self.max_bytes_per_uchar
        indexes[18] = (self.max_in_uchars << 16) | (self.max_out_uchars << 8) | self.max_uchars_per_byte
        indexes[19] = self.ucm.ext.unicode_mask
        out += struct.pack("<32I", *indexes)
        out += struct.pack("<%dI" % len(self.to_u_table), *self.to_u_table)
        out += struct.pack("<%dH" % len(self.to_u_uchars), *self.to_u_uchars)
        out += struct.pack("<%dH" % len(self.from_u_uchars), *self.from_u_uchars)
        out += struct.pack("<%dI" % len(self.from_u_values), *self.from_u_values)
        out += bytes(self.from_u_bytes)
        out += struct.pack("<%dH" % self.stage1_top, *self.stage1[:self.stage1_top])
        out += struct.pack("<%dH" % self.stage2_top, *self.stage2[:self.stage2_top])
        out += struct.pack("<%dH" % self.stage3_top, *self.stage3[:self.stage3_top])
        out += struct.pack("<%dI" % self.stage3b_top, *self.stage3b[:self.stage3b_top])
        return bytes(out)


# createConverter of makeconv ------------------------------------------------------------------------------------


def create_converter(path):
    """The bytes of the .cnv file of a mapping file, after ICU4C's data header: the static data, the MBCS tables,
    the extension tables. Returns (bytes, static data, the ucm file)."""
    ucm, static, is_base = read_file(path)
    static.file_name = os.path.basename(path).rsplit(".", 1)[0]
    states = ucm.states
    if is_base:
        # A normal .cnv file with a base table and an optional extension table.
        mbcs = MBCSData(ucm)
        if not mbcs.is_valid(static.sub_char):
            raise TableError("the substitution character is not valid")
        if static.sub_char1 and not mbcs.is_valid(bytes((static.sub_char1,))):
            raise TableError("<subchar1> is not valid")
        if ucm.ext.mappings and not check_base_ext(states, ucm.base, ucm.ext, ucm.ext, 0):
            raise TableError("the base and the extension table do not fit together")
        if ucm.base.flags_type & FLAGS_EXPLICIT:
            ucm.base.sort()
        mbcs.add_table(ucm.base, static)
        # Mappings that fit into the base toUnicode table but not into its fromUnicode table move.
        ucm.base.move_mappings(ucm.ext)
        ucm.ext.sort()
        extension = None
        if ucm.ext.mappings:
            extension = CnvExtData(ucm)
            extension.add_table(ucm.ext, static)
        data = static.pack() + mbcs.write(static, extension is not None)
        if extension is not None:
            data += extension.write(True)
        return data, static, ucm
    # An extension-only table: <icu:base> names the file of the base table.
    base_ucm, base_static, base_is_base = read_file(os.path.join(os.path.dirname(path), ucm.base_name + ".ucm"))
    if not base_is_base:
        raise TableError("the base table of an extension-only table is not a base table")
    extension = CnvExtData(ucm)
    base_states = base_ucm.states
    if states.conversion_type == UCNV_DBCS:
        states.min_char_length = static.min_bytes = 2
    elif states.min_char_length == 0:
        states.min_char_length = static.min_bytes = base_states.min_char_length
    if states.max_char_length < states.min_char_length:
        states.max_char_length = static.max_bytes = base_states.max_char_length
    if not static.sub_char:
        static.sub_char = base_static.sub_char
    flags = 0
    for m in base_ucm.base.mappings:
        if m.f == 1:
            flags |= 1
        elif m.f == 3:
            flags |= 2
        if flags == 3:
            break
    static.has_from_u_fallback = bool(flags & 1)
    static.has_to_u_fallback = bool(flags & 2)
    if base_states.count_chars(static.sub_char) != 1:
        raise TableError("the substitution character is not valid")
    if static.sub_char1 and base_states.count_chars(bytes((static.sub_char1,))) != 1:
        raise TableError("<subchar1> is not valid")
    if any(base_states.count_chars(m.b) < 1 for m in ucm.ext.mappings):
        raise TableError("an extension mapping that is not valid in the base table")
    if not check_base_ext(base_states, base_ucm.base, ucm.ext, ucm.ext, 0):
        raise TableError("the base and the extension table do not fit together")
    if states.max_char_length > 1:
        # As makeconv: the mappings that MBCSAddTable would move, with a "pessimistic" UTF-8-friendly table.
        dummy = MBCSData(base_ucm)
        dummy.utf8_friendly, dummy.utf8_max = True, MBCS_UTF8_MAX
        moved = 0
        for m in base_ucm.base.mappings:
            if not dummy.ok_for_base_from_unicode(m.b, m.u[0], m.f):
                m.f |= FROM_U_EXT_FLAG
                m.move = MOVE_TO_EXT
                moved += 1
        if moved:
            base_ucm.base.move_mappings(ucm.ext)
            ucm.ext.sort()
    extension.add_table(ucm.ext, static)
    return static.pack() + extension.write(False), static, ucm


def icu_cnv_payload(path):
    """The bytes of an ICU4C .cnv file after its data header."""
    data = open(path, "rb").read()
    header_size = struct.unpack("<H", data[0:2])[0]
    return data[header_size:]


if __name__ == "__main__":
    import sys
    payload, _, _ = create_converter(sys.argv[1])
    print(len(payload))

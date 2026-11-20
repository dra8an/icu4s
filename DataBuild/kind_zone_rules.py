"""The kind zones/rules: for each time zone, its offsets from UTC through time.

The input is zoneinfo64.txt of the ICU source (DataBuild/input): the tz database, compiled by the
tool tz2icu of ICU. CLDR has no rules of time zones.

A zone is a table with transitions, or an alias of another zone. The value of a zone in the
table of this kind is binary, little-endian:

    1   version (1)
    1   number of types (t)
    2   number of transitions before 1901, 64 bits each (a)
    2   number of transitions of 32 bits (b)
    2   number of transitions after 2038, 64 bits each (c)
    1   1 when the zone has a final rule
    3   reserved (0)
    t   types: the offset from UTC in seconds (32 bits), the daylight saving in seconds (32 bits)
    a   transitions: seconds from 1970, 64 bits
    b   transitions: seconds from 1970, 32 bits
    c   transitions: seconds from 1970, 64 bits
    a + b + c   the type after each transition, 8 bits each. Before the first transition: type 0.
    padding to a multiple of 4
    with a final rule: the offset from UTC of the rule (32 bits), the first year of the rule (32 bits),
        and 11 numbers of 32 bits, the rule as ICU has it: start month (0 is January), start day, start
        day of the week, start time in seconds, start time mode, the same 5 for the end, and the
        daylight saving in seconds.

Keys: 32 bits. Set 0 (bits 16 to 23): the item is the index of a zone identifier in the strings of
the section, the value is the zone. Set 1: the item is the index of an alias, the value is the
index of its zone as text. All entries are in root.
"""
import calendar
import os
import re
import struct
import sys

import tables

HERE = os.path.dirname(os.path.abspath(__file__))


def parse(path):
    """The zones (identifier -> fields, or the number of the zone that it is an alias of), the rules, the version."""
    text = open(path, encoding="utf-8").read()
    version = re.search(r'TZVersion \{ "([^"]+)" \}', text).group(1)
    names = re.findall(r'"([^"]+)"', re.sub(r"//[^\n]*", "", text[text.index(" Names {"):text.index(" Rules {")]))
    zones_text = text[text.index(" Zones:array {"):text.index(" Names {")]
    entries = re.findall(r"/\* (\S+) \*/ :(int \{ (\d+) \}|table \{(.*?)\n  \})", zones_text, re.S)
    if [entry[0] for entry in entries] != names:
        sys.exit("zoneinfo64.txt: the zones and the names do not agree")
    zones = {}
    for name, _, alias, body in entries:
        if alias:
            zones[name] = int(alias)
            continue
        fields = {}
        for key, numbers in re.findall(r"(\w+):intvector \{ ([^}]*) \}", body):
            fields[key] = [int(number) for number in numbers.split(",")]
        fields["typeMap"] = bytes.fromhex(re.search(r'typeMap:bin \{ "([0-9A-Fa-f]*)" \}', body).group(1)) if "typeMap" in body else b""
        rule = re.search(r'finalRule \{ "([^"]+)" \}', body)
        if rule:
            fields["finalRule"] = rule.group(1)
            fields["finalRaw"] = int(re.search(r"finalRaw:int \{ (-?\d+) \}", body).group(1))
            fields["finalYear"] = int(re.search(r"finalYear:int \{ (-?\d+) \}", body).group(1))
        zones[name] = fields
    rules = {name: [int(number) for number in numbers.split(",")]
             for name, numbers in re.findall(r"(\w+):intvector \{\s*([^}]*?)\s*\}", text[text.index(" Rules {"):text.index(" Regions:array")])}
    regions = re.findall(r'"([^"]+)"', re.sub(r"//[^\n]*", "", text[text.index(" Regions:array"):]))
    if len(regions) != len(names):
        sys.exit("zoneinfo64.txt: the regions and the names do not agree")
    return names, zones, rules, version, dict(zip(names, regions))


def pairs(numbers):
    """64 bit numbers from pairs of 32 bit numbers: the high part, the low part."""
    return [(numbers[i] << 32) | (numbers[i + 1] & 0xFFFFFFFF) for i in range(0, len(numbers), 2)]


def record(fields, rules):
    before, middle, after = pairs(fields.get("transPre32", [])), fields.get("trans", []), pairs(fields.get("transPost32", []))
    offsets = fields["typeOffsets"]
    type_map = fields["typeMap"]
    if len(type_map) != len(before) + len(middle) + len(after):
        sys.exit("a zone with %d transitions and %d types of transitions" % (len(before) + len(middle) + len(after), len(type_map)))
    out = bytearray(struct.pack("<BBHHHB3x", 1, len(offsets) // 2, len(before), len(middle), len(after), 1 if "finalRule" in fields else 0))
    out.extend(struct.pack("<%di" % len(offsets), *offsets))
    out.extend(struct.pack("<%dq" % len(before), *before))
    out.extend(struct.pack("<%di" % len(middle), *middle))
    out.extend(struct.pack("<%dq" % len(after), *after))
    out.extend(type_map)
    tables.pad(out)
    if "finalRule" in fields:
        rule = rules[fields["finalRule"]]
        if len(rule) != 11:
            sys.exit("the rule %s does not have 11 numbers" % fields["finalRule"])
        out.extend(struct.pack("<ii11i", fields["finalRaw"], fields["finalYear"], *rule))
    return bytes(out)


def recent_record(data, year):
    """The record of a zone with only its rules from 1 January of `year` (UTC) on (decision 115): the transitions before
    that instant are gone, and the type that is in force at it becomes type 0 (the type before the first transition). The
    header marks the record: byte 9 is 1, bytes 10 and 11 the year. A zone with no transition before the instant keeps
    its record as it is. The Swift data tool (Table.recentZoneRecord in DataKit) does the same, byte for byte."""
    count, before, middle, after, final = data[1], *struct.unpack_from("<HHH", data, 2), data[8]
    offsets = list(struct.unpack_from("<%di" % (2 * count), data, 12))
    at = 12 + 8 * count
    times = []
    for group, (n, size, code) in enumerate(((before, 8, "q"), (middle, 4, "i"), (after, 8, "q"))):
        for i in range(n):
            times.append((struct.unpack_from("<" + code, data, at + size * i)[0], group))
        at += size * n
    type_map = list(data[at:at + len(times)])
    at += len(times)
    at += (-at) % 4
    final_rule = data[at:at + 52] if final else b""
    since = calendar.timegm((year, 1, 1, 0, 0, 0))
    first = next((i for i, (time, _) in enumerate(times) if time >= since), len(times))
    if first == 0:
        return bytes(data)
    in_force = type_map[first - 1]
    order = [in_force]
    for t in type_map[first:]:
        if t not in order:
            order.append(t)
    kept = times[first:]
    groups = [[time for time, group in kept if group == g] for g in range(3)]
    out = bytearray(struct.pack("<BBHHHBBH", 1, len(order), len(groups[0]), len(groups[1]), len(groups[2]), final, 1, year))
    for t in order:
        out.extend(struct.pack("<ii", offsets[2 * t], offsets[2 * t + 1]))
    out.extend(struct.pack("<%dq" % len(groups[0]), *groups[0]))
    out.extend(struct.pack("<%di" % len(groups[1]), *groups[1]))
    out.extend(struct.pack("<%dq" % len(groups[2]), *groups[2]))
    out.extend(bytes(order.index(t) for t in type_map[first:]))
    tables.pad(out)
    out.extend(final_rule)
    return bytes(out)


class ZoneRules:
    kind = "zones/rules"

    def __init__(self, path=os.path.join(HERE, "input", "zoneinfo64.txt")):
        self.names, self.zones, self.rules, self.version, self.regions = parse(path)

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.strings = sorted(self.names, key=lambda name: name.encode("utf-8"))
        index = {name: i for i, name in enumerate(table.strings)}
        entries = {}
        for name, zone in self.zones.items():
            if isinstance(zone, int):
                target = self.names[zone]
                if isinstance(self.zones[target], int):
                    sys.exit("the alias %s of an alias" % name)
                entries[1 << 16 | index[name]] = str(index[target]).encode("ascii")
            else:
                entries[index[name]] = record(zone, self.rules)
        table.entries = {"und": entries}
        zones = sum(1 for zone in self.zones.values() if not isinstance(zone, int))
        print("zones/rules: tz %s, %d zones, %d aliases, %d rules" % (self.version, zones, len(self.zones) - zones, len(self.rules)))
        return table

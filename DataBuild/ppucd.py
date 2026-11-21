"""The preparsed Unicode data of ICU (ppucd.txt in source/data/unidata of ICU4C): the properties of each code point,
as ICU4C 80 has them (Unicode 18.0). Read as ICU's own reader does (tools/toolutil/ppucd.cpp):

  defaults;0000..10FFFF;...    the values of every code point
  block;start..end;...         a block: the defaults, then these values
  cp;start[..end];...          code points: the values of their block (or the defaults outside a block), then these
  unassigned;start..end;...    unassigned code points: the defaults (with the block's name), then these

A field is name=value, a binary property that is true (Alpha), or one that is false (-Alpha).

    ranges(path, "sc")  ->  [(start, end, value)], every code point once, adjacent equal values joined
"""

PATH_PARTS = ("experiments", "02-icu4c-manifest", "work", "src", "icu4c", "source", "data", "unidata", "ppucd.txt")


def _fields(parts):
    values = {}
    for field in parts:
        if not field:
            continue
        if "=" in field:
            name, value = field.split("=", 1)
            values[name] = value
        elif field.startswith("-"):
            values[field[1:]] = False
        else:
            values[field] = True
    return values


def _range(text):
    if ".." in text:
        start, end = text.split("..")
        return int(start, 16), int(end, 16)
    return int(text, 16), int(text, 16)


def segments(path):
    """The code points in ranges with all their values: [(start, end, values)], sorted, covering 0..10FFFF."""
    defaults, blocks, lines = None, [], []
    for line in open(path, encoding="utf-8"):
        parts = line.rstrip("\n").split(";")
        kind = parts[0]
        if kind == "defaults":
            defaults = _fields(parts[2:])
        elif kind == "block":
            start, end = _range(parts[1])
            values = dict(defaults)
            values.update(_fields(parts[2:]))
            blocks.append((start, end, values))
        elif kind in ("cp", "unassigned"):
            start, end = _range(parts[1])
            block = blocks[-1] if blocks and blocks[-1][0] <= start and end <= blocks[-1][1] else None
            if block is None:
                values = dict(defaults)
            elif kind == "cp":
                values = dict(block[2])
            else:
                values = dict(defaults)
                values["blk"] = block[2].get("blk")
            values.update(_fields(parts[2:]))
            lines.append((start, end, values))
    # The base: the defaults, with the blocks over them; then the code point lines over that.
    base, at = [], 0
    for start, end, values in blocks:
        if at < start:
            base.append((at, start - 1, defaults))
        base.append((start, end, values))
        at = end + 1
    if at <= 0x10FFFF:
        base.append((at, 0x10FFFF, defaults))
    result, index = [], 0
    for start, end, values in base:
        at = start
        while index < len(lines) and lines[index][0] <= end:
            line_start, line_end, line_values = lines[index]
            if at < line_start:
                result.append((at, line_start - 1, values))
            result.append((line_start, line_end, line_values))
            at = line_end + 1
            index += 1
        if at <= end:
            result.append((at, end, values))
    return result


def ranges(path, name):
    """The value of one property for every code point: [(start, end, value)], adjacent equal values joined."""
    result = []
    for start, end, values in segments(path):
        value = values.get(name)
        if result and result[-1][2] == value and result[-1][1] + 1 == start:
            result[-1] = (result[-1][0], end, value)
        else:
            result.append((start, end, value))
    return result

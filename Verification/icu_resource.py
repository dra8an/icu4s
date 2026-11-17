"""Reads a resource bundle source file of ICU4C (icu4c/source/data/*/*.txt)."""


def parse(text):
    """A resource bundle source of ICU as nested dictionaries; a text for a string; a list for an array."""
    position = 0

    def skip():
        nonlocal position
        while position < len(text):
            if text[position].isspace() or text[position] == ",":
                position += 1
            elif text.startswith("//", position):
                position = text.index("\n", position)
            elif text.startswith("/*", position):
                position = text.index("*/", position) + 2
            else:
                break

    def string():
        nonlocal position
        out = []
        position += 1
        while text[position] != '"':
            if text[position] == "\\":
                following = text[position + 1]
                if following == "u":
                    out.append(chr(int(text[position + 2:position + 6], 16)))
                    position += 6
                elif following == "U":
                    out.append(chr(int(text[position + 2:position + 10], 16)))
                    position += 10
                else:
                    out.append(following)
                    position += 2
            else:
                out.append(text[position])
                position += 1
        position += 1
        return "".join(out)

    def block():
        """After "{": a string (or strings to join), or a table. A key can be in quotes."""
        nonlocal position
        skip()
        table, strings = {}, []
        while text[position] != "}":
            if text[position] == '"':
                value = string()
                skip()
                if text[position] == "{":
                    position += 1
                    table[value] = block()
                    skip()
                else:
                    strings.append(value)
                continue
            start = position
            while text[position] not in "{}" and not text[position].isspace():
                position += 1
            name = text[start:position]
            skip()
            if text[position] != "{":
                table[name] = None      # a bare value, as a number in an array
                continue
            position += 1
            if name:
                table[name] = block()
            else:
                table.setdefault("", []).append(block())    # a table with no name: an item of an array
            skip()
        position += 1
        return "".join(strings) if strings and not table else table

    skip()
    start = position
    while text[position] != "{":
        position += 1
    name = text[start:position].strip()
    position += 1
    return name, block()

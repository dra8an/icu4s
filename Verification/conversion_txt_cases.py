"""Takes the cases of ICU4C's data-driven conversion test (test/testdata/conversion.txt, which
test/intltest/convtest.cpp runs) into a file with one case on each line, for their port to Swift
(Tests/LibraryTests/ICU4CConversionTests.swift).

    python3 conversion_txt_cases.py <icu4c/source> > Tests/Golden/conversion-txt.tsv

A line, with tabs between its parts:
    toUnicode    charset  converter  bytes  unicode  offsets  flush  fallbacks  errorCode  callback  invalid bytes
    fromUnicode  charset  converter  unicode  bytes  offsets  flush  fallbacks  errorCode  callback  invalid unicode
    getUnicodeSet  charset  converter  map  mapnot  which
Bytes are hex; Unicode texts and the callback are UTF-16 code units in hex (4 digits each); offsets have commas.
"charset" is the name in the file; "converter" is ICU4C's name of the converter that the name stands for, by
ICU4C's list of names (data/mappings/convrtrs.txt), with the options of the name.
"""
import os
import re
import sys


def unescape(text):
    """A string of a resource bundle source file, as ICU4C's genrb reads it (u_unescape)."""
    out, index = [], 0
    while index < len(text):
        character = text[index]
        if character != "\\":
            out.append(character)
            index += 1
            continue
        following = text[index + 1]
        if following == "u":
            out.append(chr(int(text[index + 2:index + 6], 16)))
            index += 6
        elif following == "U":
            out.append(chr(int(text[index + 2:index + 10], 16)))
            index += 10
        elif following == "x":
            digits = re.match(r"[0-9a-fA-F]{1,2}", text[index + 2:index + 4]).group(0)
            out.append(chr(int(digits, 16)))
            index += 2 + len(digits)
        else:
            out.append({"n": "\n", "r": "\r", "t": "\t", "a": "\a", "b": "\b", "f": "\f", "v": "\v", "e": "\x1b"}.get(following, following))
            index += 2
    return "".join(out)


def tokens(text):
    """The parts of a table of cases: "{", "}", a string, (kind, text) for :bin, :intvector and :int."""
    pattern = re.compile(r'\s+|//[^\n]*|/\*.*?\*/|(,)|(\{)|(\})|"((?:[^"\\]|\\.)*)"|:(bin|intvector|int)\s*\{([^}]*)\}', re.S)
    index, out = 0, []
    while index < len(text):
        match = pattern.match(text, index)
        if not match:
            raise ValueError("cannot read at %r" % text[index:index + 40])
        index = match.end()
        if match.group(1):
            out.append(",")
        elif match.group(2):
            out.append("{")
        elif match.group(3):
            out.append("}")
        elif match.group(4) is not None:
            out.append(("string", match.group(4)))
        elif match.group(5):
            out.append((match.group(5), re.sub(r"//[^\n]*", "", match.group(6))))
    return out


def cases(text):
    """The cases of one section: each a list of values."""
    start = text.index("Cases {") + len("Cases {")
    depth, index = 1, start
    while depth:
        if text[index] == '"':
            index = re.compile(r'"(?:[^"\\]|\\.)*"').match(text, index).end()
            continue
        if text.startswith("//", index):
            index = text.index("\n", index)
            continue
        if text.startswith("/*", index):
            index = text.index("*/", index) + 2
            continue
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        index += 1
    result, row, after_string = [], None, False
    for token in tokens(text[start:index - 1]):
        if token == ",":
            after_string = False
        elif token == "{":
            row, after_string = [], False
        elif token == "}":
            result.append(row)
            after_string = False
        elif token[0] == "string":
            # Strings side by side are one string.
            if after_string:
                row[-1] += unescape(token[1])
            else:
                row.append(unescape(token[1]))
            after_string = True
        elif token[0] == "bin":
            row.append(bytes.fromhex(token[1].replace('"', "").strip()))
        elif token[0] == "intvector":
            row.append([int(number) for number in token[1].replace(",", " ").split()])
        else:
            row.append(int(token[1]))
    return result


def stripped(name):
    """A name as ICU4C compares names: letters and digits only, in small letters, with no zeros before a number."""
    out, after_digit = [], False
    for index, character in enumerate(name.lower()):
        if not character.isalnum():
            after_digit = False
            continue
        if character == "0" and not after_digit and index + 1 < len(name) and name[index + 1].isdigit():
            continue
        after_digit = character.isdigit()
        out.append(character)
    return "".join(out)


def aliases(path):
    """Each name of convrtrs.txt, stripped, and the name of its converter (the first name of its line). A name of
    more than one converter is the name of the converter where it has a default tag ("WINDOWS*"), as in ICU4C;
    else of the first one."""
    names, defaults, first = {}, {}, None
    for line in open(path, encoding="utf-8"):
        line = line.split("#")[0].rstrip()
        if not line.strip() or line.strip().startswith("{"):
            continue
        continued = line[0].isspace()
        for index, (name, tags) in enumerate(re.findall(r"([^\s{}]+)(?:\s*\{([^}]*)\})?", line)):
            if index == 0 and not continued:
                first = name
            names.setdefault(stripped(name), first)
            if "*" in tags:
                defaults.setdefault(stripped(name), first)
    names.update(defaults)
    return names


def units(text):
    data = text.encode("utf-16-be", "surrogatepass")
    return data.hex()


def main():
    source = sys.argv[1]
    text = open(os.path.join(source, "test/testdata/conversion.txt"), encoding="utf-8").read()
    names = aliases(os.path.join(source, "data/mappings/convrtrs.txt"))

    def converter(charset):
        name = charset.lstrip("+")
        if name.startswith("*"):
            return name     # a converter of ICU4C's test data
        base, comma, options = name.partition(",")
        found = names.get(stripped(base), base)
        return found + comma + options

    out = []
    sections = {name: text.index("\n    %s {" % name) for name in ("toUnicode", "fromUnicode", "getUnicodeSet")}
    for row in cases(text[sections["toUnicode"]:sections["fromUnicode"]]):
        charset, data, unicode, offsets, flush, fallbacks, error, callback, invalid = row
        out.append("\t".join(["toUnicode", charset, converter(charset), data.hex(), units(unicode), ",".join(map(str, offsets)), str(flush), str(fallbacks),
                              error, units(callback), invalid.hex() if isinstance(invalid, bytes) else units(invalid)]))
    for row in cases(text[sections["fromUnicode"]:sections["getUnicodeSet"]]):
        charset, unicode, data, offsets, flush, fallbacks, error, callback, invalid = row
        out.append("\t".join(["fromUnicode", charset, converter(charset), units(unicode), data.hex(), ",".join(map(str, offsets)), str(flush), str(fallbacks),
                              error, units(callback), units(invalid) if isinstance(invalid, str) else invalid.hex()]))
    for row in cases(text[sections["getUnicodeSet"]:]):
        charset, included, excluded, which = row
        out.append("\t".join(["getUnicodeSet", charset, converter(charset), units(included), units(excluded), str(which)]))
    print("\n".join(out))


main()

# Random cases for the comparison of the converters with a mapping table with ICU4C: for each mapping file (.ucm), texts
# of 1 to 10 characters from the converter's own repertoire (its mappings and fallbacks, and some characters that it
# does not have) and byte sequences of 1 to 10 of its own byte sequences (some with a random byte in between), each
# with a random callback and a random size of the pieces. The lines are those of Verification/converter_cases.py.
# Seeded.
# Usage: python3 -I -B Verification/converter_monkey_cases.py <folder of .ucm files> <cases per direction> > cases.txt
import os, random, re, sys

TO_CALLBACKS = ["?", ".", "0", "&", "&C", "&D", "&X", "?i", "0i"]
FROM_CALLBACKS = ["?", ".", "0", "&", "&C", "&D", "&X", "&J", "&U", "&S", "?i", "0i"]
LINE = re.compile(r"^((?:<U[0-9A-Fa-f]{4,6}>)+)\s+((?:\\x[0-9A-Fa-f]{2})+)\s*\|([0-4])")

def units(code_points):
    out = []
    for c in code_points:
        if c > 0xFFFF:
            c -= 0x10000
            out += [0xD800 + (c >> 10), 0xDC00 + (c & 0x3FF)]
        else:
            out.append(c)
    return "".join("%04x" % u for u in out)

def main():
    folder, count = sys.argv[1], int(sys.argv[2])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    out = []
    for name in sorted(f[:-4] for f in os.listdir(folder) if f.endswith(".ucm")):
        to_unicode, from_unicode = [], []
        for line in open(os.path.join(folder, name + ".ucm"), encoding="latin-1"):
            m = LINE.match(line)
            if not m: continue
            code_points = [int(x, 16) for x in re.findall(r"<U([0-9A-Fa-f]+)>", m.group(1))]
            data = bytes(int(x, 16) for x in re.findall(r"\\x([0-9A-Fa-f]{2})", m.group(2)))
            kind = int(m.group(3))
            if kind in (0, 1): from_unicode.append(code_points)
            if kind in (0, 3): to_unicode.append(data)
        if not to_unicode or not from_unicode: continue
        for _ in range(count):
            text = []
            for _ in range(rng.randint(1, 10)):
                text += rng.choice(from_unicode) if rng.random() < 0.9 else [rng.choice([0x20AC, 0x4E00, 0x1F600, 0xE000, 0x3042, 0xFFFD, 0x10FFFF, 0x41])]
            callback = rng.choice(FROM_CALLBACKS)
            step = rng.randint(0, 3) if callback in ("?", ".", "&") else 0
            out.append("\t".join([name, "from", callback, str(step), units(text)]))
            data = b""
            for _ in range(rng.randint(1, 10)):
                data += rng.choice(to_unicode) if rng.random() < 0.9 else bytes([rng.randrange(256)])
            callback = rng.choice(TO_CALLBACKS)
            step = rng.randint(0, 3) if callback in ("?", ".", "&") else 0
            out.append("\t".join([name, "to", callback, str(step), data.hex()]))
    print("\n".join(out))

main()

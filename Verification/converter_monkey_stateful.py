# Random texts for the comparison of the converters with states (ISO-2022, HZ, LMBCS, ISCII, x11 compound text) with
# ICU4C: 1 to 12 characters from the repertoires these converters switch between (Japanese JIS X 0208 and 0212 via the
# Shift-JIS and JIS X 0212 tables, Korean KS C 5601, Chinese GB 2312 and CNS 11643, Latin, Greek, Cyrillic, Indic
# scripts of ISCII, half-width katakana), and ASCII with line ends and escape-like bytes between. For "from" cases; the
# "to" cases come from ICU4C's bytes for them (Verification/converter_cases.py --back). Seeded.
# Usage: python3 -I -B Verification/converter_monkey_stateful.py <folder of .ucm files> <count> <converter>... > cases.txt
import os, random, re, sys

FROM_CALLBACKS = ["?", ".", "0", "&", "&C", "&D", "&X", "&J", "&U", "&S", "?i", "0i"]
TABLES = ["ibm-943_P15A-2003", "jisx-212", "ibm-949_P110-1999", "ibm-5478_P100-1995", "cns-11643-1992"]
LINE = re.compile(r"^<U([0-9A-Fa-f]{4,6})>\s+\\x[0-9A-Fa-f]{2}\\x[0-9A-Fa-f]{2}")

def main():
    folder, count, converters = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    pools = []
    for table in TABLES:
        found = [int(m.group(1), 16) for m in map(LINE.match, open(os.path.join(folder, table + ".ucm"), encoding="latin-1")) if m]
        pools.append([c for c in found if c > 0x7F])
    ranges = [(0x20, 0x7E), (0xA0, 0xFF), (0x391, 0x3C9), (0x410, 0x44F), (0x901, 0x970), (0x981, 0x9FA), (0xA01, 0xA74), (0xA81, 0xAEF),
              (0xB01, 0xB71), (0xB82, 0xBFA), (0xC01, 0xC6F), (0xC82, 0xCEF), (0xD02, 0xD6F), (0xFF61, 0xFF9F)]
    out = []
    for converter in converters:
        for _ in range(count):
            text = []
            for _ in range(rng.randint(1, 12)):
                r = rng.random()
                if r < 0.4: text.append(rng.choice(rng.choice(pools)))
                elif r < 0.75: low, high = rng.choice(ranges); text.append(rng.randint(low, high))
                else: text.append(rng.choice([0x0A, 0x0D, 0x20, 0x41, 0x7E, 0x1B, 0x0E, 0x0F, 0x24, 0x28, 0x7B, 0x7D, 0x200D, 0x200C, 0x964]))
            callback = rng.choice(FROM_CALLBACKS)
            step = rng.randint(0, 3) if callback in ("?", ".", "&") else 0
            out.append("\t".join([converter, "from", callback, str(step), "".join("%04x" % c for c in text)]))
            # The same text with the callback and pieces that the way back reads (converter_cases.py --back).
            out.append("\t".join([converter, "from", "?", "0", "".join("%04x" % c for c in text)]))
    print("\n".join(dict.fromkeys(out)))

main()

# Mutated inputs for the comparison of charset detection with ICU4C: the inputs of Verification/charset_inputs.py (read
# from a file), cut at random places, with random bytes changed, inserted or removed, two of them joined (encodings
# that mix), and HTML tags put in. One input on each line, as hexadecimal bytes. Seeded.
# Usage: python3 -I -B Verification/charset_monkey_inputs.py <inputs file> <count> > Verification/charset-monkey-inputs.txt
import os
import random, sys

def main():
    inputs = [bytes(int(h, 16) for h in line.split()) for line in open(sys.argv[1]) if line.strip()]
    count = int(sys.argv[2])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    out = []
    for _ in range(count):
        data = bytearray(rng.choice(inputs))
        for _ in range(rng.randint(1, 3)):
            r = rng.random()
            if r < 0.25 and len(data) > 4:
                a = rng.randrange(len(data)); b = rng.randrange(a, len(data) + 1); data = data[a:b]       # a cut
            elif r < 0.45 and data:
                for _ in range(rng.randint(1, 4)): data[rng.randrange(len(data))] = rng.randrange(256)    # bytes changed
            elif r < 0.6:
                at = rng.randrange(len(data) + 1); data[at:at] = bytes(rng.randrange(256) for _ in range(rng.randint(1, 5)))
            elif r < 0.8:
                data += rng.choice(inputs)[: rng.randint(0, 80)]                                         # another encoding after it
            else:
                at = rng.randrange(len(data) + 1); data[at:at] = rng.choice([b"<p>", b"<a href='x'>", b"</div>", b"<!-- c -->", b"<"])
        out.append(" ".join("%02x" % b for b in data[:4000]))
    print("\n".join(line for line in out if line))

main()

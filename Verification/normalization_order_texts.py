# Writes Verification/normalization-order-texts.txt: texts with combining marks in and out of canonical order, for the
# comparison of FCD and FCC with ICU4C (decision 171): bases (letters, precomposed letters, Hangul, Tibetan and
# Tulu-Tigalari vowels, a musical symbol) with one or two marks of many classes, and runs of 3 marks.
import itertools

bases = [0x61, 0xE0, 0x1E09, 0x1EC7, 0x01D6, 0x0344, 0x0F73, 0x0F77, 0xAC00, 0xAC01, 0x1100, 0x0B47, 0x0DD9, 0x1D15E, 0x2ADC,
         0x00C5, 0x212B, 0x05D0, 0x0915, 0x113C2]
marks = [0x300, 0x301, 0x316, 0x323, 0x327, 0x328, 0x344, 0x345, 0x308, 0x303, 0x5B0, 0x5B9, 0x93C, 0xF71, 0xF72, 0xF74, 0x1161,
         0x11A8, 0x0B3E, 0x0B56, 0x0DCF, 0x0DCA, 0x1D165, 0x1D16E, 0x113C2, 0x113B8, 0x3099]
lines = set()
for b in bases:
    for m1 in marks:
        lines.add((b, m1))
        for m2 in marks:
            lines.add((b, m1, m2))
for m1, m2, m3 in itertools.product([0x300, 0x316, 0x345, 0x327, 0xF71], [0x301, 0x323, 0xF72, 0x308], [0x303, 0x328, 0x5B0]):
    lines.add((0x61, m1, m2, m3))
    lines.add((0xE0, m1, m2, m3))
    lines.add((m1, m2, m3))
with open("Verification/normalization-order-texts.txt", "w") as f:
    f.write("# Texts with combining marks in and out of canonical order, for FCD and FCC (decision 171): "
            "Verification/normalization_order_texts.py\n")
    for line in sorted(lines):
        f.write(" ".join("%X" % c for c in line) + "\n")

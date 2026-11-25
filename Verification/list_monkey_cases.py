# Random lists for the comparison of list formatting with ICU4C: 0 to 7 items from words that the rules of some
# languages look at (Spanish "y"/"e" before i- and hi- but not hie-, "o"/"u" before o-, ho- and numbers read with o:
# 8, 11, 11 000; Hebrew "ו" before a non-Hebrew item; Italian, Catalan), and plain words, numbers, empty items, braces,
# quotes and spaces. One list on each line, items separated by "|"; "(none)" is no items. Seeded.
# Usage: python3 -I -B Verification/list_monkey_cases.py <count> > Verification/list-monkey-cases.txt
import os
import random, sys

WORDS = ["a", "b", "casa", "iglesia", "Iglesia", "IGLESIA", "hijo", "Hijo", "hielo", "hierba", "hiato", "hi", "h", "i", "y", "Y", "ya",
         "yo", "isla", "ira", "o", "otro", "Ola", "ola", "ojo", "hora", "Hora", "horno", "u", "uno", "8", "80", "800", "8000", "11",
         "110", "11 casas", "11.000", "11-12", "1100", "18", "0", "1", "-8", "8.5", "א", "ב", "ג", "ְ", "ו", "שלום", "A", "Z", "1",
         "日本", "東京", "🙂", "Ünïcödé", "ﺍ", "عربي", "", " ", "{0}", "{1}", "'b'", "''", "a b", "e", "und", "and", "ή", "και", "і"]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        n = rng.choice([0, 1, 2, 2, 2, 3, 3, 4, 5, 7])
        case = "(none)" if n == 0 else "|".join(rng.choice(WORDS) for _ in range(n))
        if case not in seen:
            seen.add(case)
            print(case)

main()

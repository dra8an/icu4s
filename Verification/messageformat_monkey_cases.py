# Random cases for the comparison of MessageFormat with ICU4C, in the form of Verification/messageformat-cases.txt: a
# pattern, then its arguments, separated by tabs. The patterns come from a small grammar: text with apostrophes ('' and
# quoted braces, # and |), simple, number, date and time arguments, plural (with offset, =N cases and #), selectordinal,
# select and choice, nested two levels deep; a few are malformed (an unclosed brace, a stray one, an unknown type), to
# compare the errors. Arguments: 0 a double, 1 a text, 2 a date, 3 an integer. Seeded.
# Usage: python3 -I -B Verification/messageformat_monkey_cases.py <count> > Verification/messageformat-monkey-cases.txt
import os
import random, sys

TEXTS = ["Hello", " ", "a", "b c", "x-y", "''", "'{'", "'}'", "'#'", "'{0}'", "it''s", "don't", "'|'", "#", ",", ":", "=", "€", "ü", "日本", "—", "'abc'"]

def text(rng):
    return "".join(rng.choice(TEXTS) for _ in range(rng.randint(0, 3)))

def simple(rng):
    return rng.choice(["{0}", "{1}", "{2}", "{3}", "{0,number}", "{3,number,integer}", "{0,number,percent}", "{0,number,currency}",
                       "{0,number,#,##0.00}", "{3,number,0000}", "{0,number,::compact-short}", "{0,number,::percent .00}",
                       "{2,date}", "{2,date,short}", "{2,date,long}", "{2,time,short}", "{2,date,yMMMd}", "{2,date,::yMMMd}"])

def message(rng, depth):
    out = text(rng)
    for _ in range(rng.randint(1, 3)):
        r = rng.random()
        if depth < 2 and r < 0.25:
            arg = rng.choice(["0", "3"])
            cases = []
            if rng.random() < 0.4: cases.append("=0{%s}" % message(rng, depth + 1))
            if rng.random() < 0.3: cases.append("=1{%s}" % message(rng, depth + 1))
            for k in ["zero", "one", "two", "few", "many"]:
                if rng.random() < 0.35: cases.append("%s{%s #%s}" % (k, message(rng, depth + 1), text(rng)))
            cases.append("other{%s # %s}" % (message(rng, depth + 1), text(rng)))
            kind = rng.choice(["plural", "plural", "selectordinal"])
            offset = "offset:%d " % rng.randint(1, 2) if kind == "plural" and rng.random() < 0.3 else ""
            out += "{%s,%s,%s%s}" % (arg, kind, offset, " ".join(cases))
        elif depth < 2 and r < 0.4:
            cases = ["%s{%s}" % (k, message(rng, depth + 1)) for k in rng.sample(["a", "b", "c", "x_y", "Hello"], rng.randint(0, 3))]
            out += "{1,select,%s other{%s}}" % (" ".join(cases), message(rng, depth + 1))
        elif depth < 2 and r < 0.48:
            out += "{0,choice,0#%s|1#%s|1<%s}" % (text(rng).replace("|", ""), text(rng).replace("|", ""), text(rng).replace("|", ""))
        else:
            out += simple(rng)
        out += text(rng)
    return out

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    print("# Verification/messageformat_monkey_cases.py %d: random patterns and arguments (form of messageformat-cases.txt)" % count)
    numbers = ["0", "1", "2", "3", "5", "11", "21", "100", "1.5", "0.25", "-1", "-0.5", "1234.567", "1000000"]
    for _ in range(count):
        pattern = message(rng, 0)
        r = rng.random()
        if r < 0.03: pattern += "{0"
        elif r < 0.05: pattern = "}" + pattern
        elif r < 0.07: pattern += "{0,bogus}"
        args = ["d:" + rng.choice(numbers), "s:" + rng.choice(["a", "b", "c", "x_y", "Hello", "zzz", ""]), "t:%d" % rng.randint(-2000000000, 2000000000), "i:" + rng.choice(["0", "1", "2", "3", "5", "11", "21", "100", "-1"])]
        print(pattern.replace("\t", " ") + "\t" + "\t".join(args))

main()
